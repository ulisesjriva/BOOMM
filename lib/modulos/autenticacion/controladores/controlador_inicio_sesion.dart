import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_inicio_sesion.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';

/// Coordina el acceso sin almacenar credenciales ni depender de la navegacion.
class ControladorInicioSesion extends ChangeNotifier {
  ControladorInicioSesion({
    this.servicio = const ServicioInicioSesion(),
    this.servicioSesion = const ServicioSesion(),
    Stream<AuthState>? flujoEstadoAuth,
    bool Function()? haySesionActiva,
    User? Function()? obtenerUsuarioActual,
  }) : _flujoEstadoAuthInyectado = flujoEstadoAuth,
       _haySesionActivaInyectado = haySesionActiva,
       _obtenerUsuarioActualInyectado = obtenerUsuarioActual;

  static ControladorInicioSesion? _controladorGoogleActivo;
  static int _autenticacionesCorreoActivas = 0;

  /// Indica si existe una pantalla esperando o verificando el retorno de
  /// Google OAuth en este momento.
  static bool get tieneProcesoGoogleActivo {
    final activo = _controladorGoogleActivo;
    if (activo == null || activo._cerrado) return false;
    return activo._esperaGoogle ||
        activo._verificandoSesionGoogle ||
        activo._resolviendoGoogle ||
        activo._navegacionGooglePendiente;
  }

  /// Indica si hay un inicio de sesion en curso (correo o Google OAuth) para
  /// evitar redirecciones duplicadas desde el nivel raiz de la aplicacion.
  static bool get tieneProcesoAutenticacionActivo =>
      _autenticacionesCorreoActivas > 0 || tieneProcesoGoogleActivo;

  /// Activa el estado de carga apenas llega el enlace de retorno OAuth para
  /// evitar mostrar un formulario inactivo mientras el SDK intercambia el codigo.
  static void notificarRetornoOAuthRecibido() {
    final activo = _controladorGoogleActivo;
    if (activo == null || activo._cerrado || !activo._esperaGoogle) return;
    if (activo._verificandoSesionGoogle || activo._resolviendoGoogle) return;
    activo._verificandoSesionGoogle = true;
    activo._mensajeError = null;
    activo._errorGooglePendiente = null;
    activo.notifyListeners();
  }

  /// Comunica un error o cancelacion recibido directamente en el callback OAuth.
  static void notificarErrorCallbackOAuth(String mensaje) {
    final activo = _controladorGoogleActivo;
    if (activo == null || activo._cerrado || !activo._esperaGoogle) return;
    activo._finalizarGoogleConError(mensaje);
  }

  /// Comprueba si el usuario autenticado dispone de identidad Google, incluso
  /// cuando su cuenta fue creada originalmente con correo y contrasena y
  /// Supabase vinculo posteriormente el proveedor Google.
  static bool usuarioTieneProveedorGoogle(User? usuario) {
    if (usuario == null) return false;
    final proveedorPrincipal = usuario.appMetadata['provider']
        ?.toString()
        .trim()
        .toLowerCase();
    if (proveedorPrincipal == 'google') {
      return true;
    }
    final proveedores = usuario.appMetadata['providers'];
    if (proveedores is Iterable) {
      for (final proveedor in proveedores) {
        if (proveedor?.toString().trim().toLowerCase() == 'google') {
          return true;
        }
      }
    }
    final identidades = usuario.identities;
    if (identidades != null) {
      for (final identidad in identidades) {
        if (identidad.provider.trim().toLowerCase() == 'google') {
          return true;
        }
      }
    }
    return false;
  }

  final ServicioInicioSesion servicio;
  final ServicioSesion servicioSesion;
  final Stream<AuthState>? _flujoEstadoAuthInyectado;
  final bool Function()? _haySesionActivaInyectado;
  final User? Function()? _obtenerUsuarioActualInyectado;

  bool _estaCargandoCorreo = false;
  bool _lanzandoGoogle = false;
  bool _verificandoSesionGoogle = false;
  bool _resolviendoGoogle = false;
  bool _navegacionGooglePendiente = false;
  bool _contabilizadoCorreo = false;
  bool _cerrado = false;
  String? _mensajeError;
  String? _errorGooglePendiente;
  StreamSubscription<AuthState>? _escuchaGoogle;
  ResultadoResolucionSesion? _resultadoGoogle;
  bool _esperaGoogle = false;

  bool get estaCargando =>
      _estaCargandoCorreo ||
      _lanzandoGoogle ||
      _verificandoSesionGoogle ||
      _resolviendoGoogle ||
      _navegacionGooglePendiente;

  bool get verificandoSesionGoogle =>
      _verificandoSesionGoogle ||
      _resolviendoGoogle ||
      _navegacionGooglePendiente;

  String? get mensajeError => _mensajeError;
  ResultadoResolucionSesion? get resultadoGoogle => _resultadoGoogle;
  PerfilUsuario? get perfilGoogle => _resultadoGoogle?.perfil;

  /// Devuelve y consume el ultimo error asincrono ocurrido durante el retorno
  /// de Google OAuth para mostrarlo una sola vez en la interfaz.
  String? tomarErrorGoogle() {
    final error = _errorGooglePendiente;
    _errorGooglePendiente = null;
    return error;
  }

  Future<PerfilUsuario?> iniciarSesion({
    required String correo,
    required String clave,
  }) async {
    if (_cerrado || estaCargando) return null;
    _limpiarEsperaGoogleSinNotificar();
    _estaCargandoCorreo = true;
    _contabilizadoCorreo = true;
    _autenticacionesCorreoActivas++;
    _mensajeError = null;
    _errorGooglePendiente = null;
    notifyListeners();
    try {
      final perfil = await servicio.iniciarSesionPaciente(
        correo: correo.trim(),
        clave: clave,
      );
      if (_cerrado) return null;
      if (perfil.cuentaActiva) {
        unawaited(
          ControladorTemaPsicobloom.instancia.cargarParaUsuario(perfil.id),
        );
      } else {
        ControladorTemaPsicobloom.instancia.restablecerAClasicoAlCerrarSesion();
      }
      return perfil;
    } catch (error) {
      debugPrint('[PsicoBloom] Error en iniciarSesion: $error');
      if (!_cerrado) {
        _mensajeError = ServicioInicioSesion.explicarError(error);
      }
      return null;
    } finally {
      if (_contabilizadoCorreo) {
        _contabilizadoCorreo = false;
        if (_autenticacionesCorreoActivas > 0) {
          _autenticacionesCorreoActivas--;
        }
      }
      _estaCargandoCorreo = false;
      if (!_cerrado) {
        notifyListeners();
      }
    }
  }

  /// Abre el flujo OAuth; el SDK de Supabase procesa el enlace de retorno.
  Future<bool> iniciarConGoogle() async {
    if (_cerrado || estaCargando) return false;
    _lanzandoGoogle = true;
    _verificandoSesionGoogle = false;
    _resolviendoGoogle = false;
    _navegacionGooglePendiente = false;
    _mensajeError = null;
    _errorGooglePendiente = null;
    _resultadoGoogle = null;
    _esperaGoogle = true;
    // Evita que una pantalla inferior en la pila siga escuchando un intento anterior.
    if (_controladorGoogleActivo != null &&
        !identical(_controladorGoogleActivo, this)) {
      _controladorGoogleActivo!.cancelarEsperaGoogle();
    }
    _controladorGoogleActivo = this;
    notifyListeners();
    try {
      final flujo = _obtenerFlujoEstadoAuth();
      _escuchaGoogle ??= flujo.listen(
        _manejarCambioEstadoAuth,
        onError: _manejarErrorEstadoAuth,
      );
      await servicio.iniciarConGoogle();
      if (_cerrado) return false;
      // Si la sesion Google ya quedo lista durante el retorno inmediato,
      // inicia su verificacion sin esperar otro evento.
      if (_esperaGoogle && !_resolviendoGoogle && _tieneSesionGoogleActiva()) {
        unawaited(_resolverPerfilGoogle());
      }
      return true;
    } catch (error) {
      _limpiarEsperaGoogleSinNotificar();
      if (!_cerrado) {
        _mensajeError = ServicioInicioSesion.explicarError(error);
      }
      return false;
    } finally {
      _lanzandoGoogle = false;
      if (!_cerrado) {
        notifyListeners();
      }
    }
  }

  /// Cancela la espera activa de retorno OAuth (por ejemplo al cambiar a otra
  /// pantalla de acceso o iniciar sesion con correo y contrasena).
  void cancelarEsperaGoogle() {
    final requiereNotificar = _verificandoSesionGoogle;
    _limpiarEsperaGoogleSinNotificar();
    if (requiereNotificar && !_cerrado) {
      notifyListeners();
    }
  }

  /// Comprueba si ya existe una sesion Google activa al volver desde el
  /// navegador externo en Android, evitando depender exclusivamente de un
  /// evento que pudo emitirse durante la transicion de ciclo de vida.
  void verificarSesionAlReanudar() {
    if (_cerrado ||
        !_esperaGoogle ||
        _resolviendoGoogle ||
        _navegacionGooglePendiente ||
        !identical(_controladorGoogleActivo, this)) {
      return;
    }
    if (_tieneSesionGoogleActiva()) {
      unawaited(_resolverPerfilGoogle());
    }
  }

  Stream<AuthState> _obtenerFlujoEstadoAuth() {
    if (_flujoEstadoAuthInyectado != null) {
      return _flujoEstadoAuthInyectado;
    }
    if (!ConfiguracionSupabase.estaConfigurado) {
      throw ErrorInicioSesion(
        TraduccionesPsicobloom.tr(
          'El servicio de acceso no está disponible en este momento. Inténtalo más tarde.',
          'The sign-in service is unavailable right now. Please try again later.',
        ),
      );
    }
    return Supabase.instance.client.auth.onAuthStateChange;
  }

  bool _tieneSesionGoogleActiva() {
    var sesionActiva = false;
    User? usuario;
    if (_haySesionActivaInyectado != null ||
        _obtenerUsuarioActualInyectado != null) {
      sesionActiva = _haySesionActivaInyectado?.call() ?? false;
      usuario = _obtenerUsuarioActualInyectado?.call();
    } else if (ConfiguracionSupabase.estaConfigurado) {
      try {
        final auth = Supabase.instance.client.auth;
        sesionActiva = auth.currentSession != null;
        usuario = auth.currentUser;
      } catch (_) {
        sesionActiva = false;
        usuario = null;
      }
    }
    return sesionActiva && usuarioTieneProveedorGoogle(usuario);
  }

  void _manejarCambioEstadoAuth(AuthState estado) {
    if (_cerrado ||
        !_esperaGoogle ||
        _resolviendoGoogle ||
        !identical(_controladorGoogleActivo, this)) {
      return;
    }
    if (estado.event != AuthChangeEvent.signedIn) {
      return;
    }
    if (usuarioTieneProveedorGoogle(estado.session?.user)) {
      unawaited(_resolverPerfilGoogle());
    } else {
      cancelarEsperaGoogle();
    }
  }

  void _manejarErrorEstadoAuth(Object error, StackTrace pila) {
    if (_cerrado ||
        !_esperaGoogle ||
        !identical(_controladorGoogleActivo, this)) {
      return;
    }
    debugPrint('[PsicoBloom] Error en retorno Google OAuth: $error');
    _finalizarGoogleConError(ServicioInicioSesion.explicarError(error));
  }

  Future<void> _resolverPerfilGoogle() async {
    if (_cerrado || !_esperaGoogle || _resolviendoGoogle) return;
    _resolviendoGoogle = true;
    _verificandoSesionGoogle = true;
    _mensajeError = null;
    _errorGooglePendiente = null;
    notifyListeners();
    try {
      final resultado = await servicioSesion.resolverSesionActual();
      if (_cerrado || !_esperaGoogle) return;
      if ((resultado.estado == EstadoResolucionSesion.autenticado &&
              resultado.perfil != null) ||
          resultado.estado == EstadoResolucionSesion.cuentaInactiva) {
        _resultadoGoogle = resultado;
        _navegacionGooglePendiente = true;
        _esperaGoogle = false;
        _verificandoSesionGoogle = false;
        _resolviendoGoogle = false;
        if (identical(_controladorGoogleActivo, this)) {
          _controladorGoogleActivo = null;
        }
        notifyListeners();
        return;
      }
      _finalizarGoogleConError(
        resultado.mensaje ??
            TraduccionesPsicobloom.tr(
              'No se pudo cargar el perfil de tu cuenta. Inténtalo nuevamente.',
              'Could not load your account profile. Please try again.',
            ),
      );
    } catch (error) {
      if (_cerrado || !_esperaGoogle) return;
      _finalizarGoogleConError(ServicioInicioSesion.explicarError(error));
    }
  }

  void _finalizarGoogleConError(String mensaje) {
    _limpiarEsperaGoogleSinNotificar();
    _resolviendoGoogle = false;
    _navegacionGooglePendiente = false;
    _mensajeError = mensaje;
    _errorGooglePendiente = mensaje;
    if (!_cerrado) {
      notifyListeners();
    }
  }

  void _limpiarEsperaGoogleSinNotificar() {
    _esperaGoogle = false;
    _verificandoSesionGoogle = false;
    if (identical(_controladorGoogleActivo, this)) {
      _controladorGoogleActivo = null;
    }
  }

  @override
  void dispose() {
    _cerrado = true;
    _limpiarEsperaGoogleSinNotificar();
    if (_contabilizadoCorreo) {
      _contabilizadoCorreo = false;
      if (_autenticacionesCorreoActivas > 0) {
        _autenticacionesCorreoActivas--;
      }
    }
    unawaited(_escuchaGoogle?.cancel());
    super.dispose();
  }
}
