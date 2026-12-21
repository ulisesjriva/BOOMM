import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/paciente/controladores/gestor_favoritos.dart';
import 'package:boom/modulos/paciente/controladores/gestor_resultado_orientacion.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/servicios/gestor_ubicacion_sesion_paciente.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_push.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';

/// Estados posibles al resolver la sesion inicial o activa del usuario.
enum EstadoResolucionSesion {
  sinSesion,
  autenticado,
  cuentaInactiva,
  errorConexion,
}

/// Resultado tipado de comprobar la sesion y el perfil del usuario actual.
class ResultadoResolucionSesion {
  final EstadoResolucionSesion estado;
  final PerfilUsuario? perfil;
  final String? mensaje;

  const ResultadoResolucionSesion({
    required this.estado,
    this.perfil,
    this.mensaje,
  });

  const ResultadoResolucionSesion.sinSesion({this.mensaje})
    : estado = EstadoResolucionSesion.sinSesion,
      perfil = null;

  const ResultadoResolucionSesion.autenticado(PerfilUsuario this.perfil)
    : estado = EstadoResolucionSesion.autenticado,
      mensaje = null;

  const ResultadoResolucionSesion.cuentaInactiva({
    this.perfil,
    this.mensaje =
        'Tu cuenta está inactiva. Contacta al administrador de PsicoBloom.',
  }) : estado = EstadoResolucionSesion.cuentaInactiva;

  const ResultadoResolucionSesion.errorConexion({
    this.mensaje = 'No se pudo comprobar tu sesión por un problema de conexión. Revisa Internet e inténtalo de nuevo.',
  }) : estado = EstadoResolucionSesion.errorConexion,
       perfil = null;
}

/// Servicio encargado de recuperar la sesion persistente, consultar el rol
/// y estado de la cuenta mediante `perfil_del_usuario_actual` y cerrar sesion.
class ServicioSesion {
  const ServicioSesion();

  /// Canal ligero en memoria para mantener sincronizados los cambios del perfil
  /// del paciente (nombre, apellido y fotografia) entre Perfil e Inicio.
  static final ValueNotifier<PerfilUsuario?> perfilPacienteSincronizado =
      ValueNotifier<PerfilUsuario?>(null);

  static void notificarPerfilPacienteActualizado(PerfilUsuario perfil) {
    perfilPacienteSincronizado.value = perfil;
  }

  static void limpiarPerfilPacienteSincronizado() {
    perfilPacienteSincronizado.value = null;
  }

  static Future<ResultadoResolucionSesion>? _resolucionEnCurso;

  /// Comprueba si existe una sesion persistente y obtiene el perfil desde el backend.
  /// Renueva la sesion si el access token expiro (acotado a 1 intento y sin
  /// llamadas simultaneas) y conserva la sesion ante fallos temporales de red.
  Future<ResultadoResolucionSesion> resolverSesionActual() {
    final enCurso = _resolucionEnCurso;
    if (enCurso != null) return enCurso;

    final futuro = _resolverSesionActualInterno().whenComplete(() {
      _resolucionEnCurso = null;
    });
    _resolucionEnCurso = futuro;
    return futuro;
  }

  Future<ResultadoResolucionSesion> _resolverSesionActualInterno() async {
    if (!ConfiguracionSupabase.estaConfigurado) {
      ControladorTemaPsicobloom.instancia.restablecerAClasicoAlCerrarSesion();
      return const ResultadoResolucionSesion.sinSesion();
    }

    final cliente = Supabase.instance.client;
    var sesion = cliente.auth.currentSession;
    if (sesion == null) {
      ControladorTemaPsicobloom.instancia.restablecerAClasicoAlCerrarSesion();
      return const ResultadoResolucionSesion.sinSesion();
    }

    var intentoRefresco = false;
    try {
      if (sesion.isExpired) {
        intentoRefresco = true;
        final respuestaRefresco = await cliente.auth.refreshSession();
        sesion = respuestaRefresco.session ?? cliente.auth.currentSession;
        if (sesion == null) {
          await cerrarSesionLocalSilencioso(cliente);
          return ResultadoResolucionSesion.sinSesion(
            mensaje: TraduccionesPsicobloom.tr(
              'Tu sesión expiró. Vuelve a iniciar sesión para continuar.',
              'Your session expired. Log in again to continue.',
            ),
          );
        }
      }

      UserResponse respuestaUsuario;
      try {
        respuestaUsuario = await cliente.auth.getUser();
      } on AuthException catch (error) {
        if (!intentoRefresco && _esTokenAccesoExpirado(error)) {
          intentoRefresco = true;
          final respuestaRefresco = await cliente.auth.refreshSession();
          if (respuestaRefresco.session == null &&
              cliente.auth.currentSession == null) {
            await cerrarSesionLocalSilencioso(cliente);
            return ResultadoResolucionSesion.sinSesion(
              mensaje: TraduccionesPsicobloom.tr(
                'Tu sesión expiró. Vuelve a iniciar sesión para continuar.',
                'Your session expired. Log in again to continue.',
              ),
            );
          }
          respuestaUsuario = await cliente.auth.getUser();
        } else {
          rethrow;
        }
      }

      final usuario = respuestaUsuario.user;
      if (usuario == null || usuario.emailConfirmedAt == null) {
        await cerrarSesionLocalSilencioso(cliente);
        return const ResultadoResolucionSesion.sinSesion();
      }

      final datos = await cliente.rpc('perfil_del_usuario_actual');
      if (datos is! List || datos.length != 1 || datos.first is! Map) {
        await cerrarSesionLocalSilencioso(cliente);
        return ResultadoResolucionSesion.sinSesion(
          mensaje: TraduccionesPsicobloom.tr(
            'No se encontró un perfil válido para la sesión actual.',
            'No valid profile was found for the current session.',
          ),
        );
      }

      var perfilBase = PerfilUsuario.desdeMapa(
        Map<String, dynamic>.from(datos.first as Map),
      );

      // Si el usuario es un paciente activo, consulta su fotografia personalizada
      // almacenada en Supabase cuando la migracion 24 esta aplicada.
      if (perfilBase.rol == 'paciente' && perfilBase.cuentaActiva) {
        try {
          final datosPaciente = await cliente.rpc(
            'obtener_perfil_paciente_propio',
          );
          if (datosPaciente is List &&
              datosPaciente.length == 1 &&
              datosPaciente.first is Map) {
            perfilBase = PerfilUsuario.desdeMapa(
              Map<String, dynamic>.from(datosPaciente.first as Map),
            );
          }
        } catch (_) {
          // Mantiene compatibilidad si la RPC dedicada aun no esta desplegada.
        }
      }

      final fotoSesion = extraerFotoDesdeMetadatos(usuario.userMetadata);
      final perfil =
          !perfilBase.tieneFotoPersonalizada &&
              (perfilBase.fotoUrl == null ||
                  perfilBase.fotoUrl!.trim().isEmpty) &&
              fotoSesion != null
          ? perfilBase.copiarCon(
              fotoUrl: fotoSesion,
              tieneFotoPersonalizada: false,
            )
          : perfilBase;
      if (perfil.id != usuario.id) {
        await cerrarSesionLocalSilencioso(cliente);
        return ResultadoResolucionSesion.sinSesion(
          mensaje: TraduccionesPsicobloom.tr(
            'El perfil recibido no coincide con la sesión autenticada.',
            'The profile received does not match the authenticated session.',
          ),
        );
      }

      if (!perfil.cuentaActiva) {
        await cerrarSesionLocalSilencioso(cliente);
        return ResultadoResolucionSesion.cuentaInactiva(perfil: perfil);
      }

      if (perfil.rol == 'paciente') {
        notificarPerfilPacienteActualizado(perfil);
      }

      await ControladorTemaPsicobloom.instancia.cargarParaUsuario(perfil.id);

      return ResultadoResolucionSesion.autenticado(perfil);
    } on AuthException catch (error) {
      if (esSesionDefinitivamenteInvalida(error)) {
        await cerrarSesionLocalSilencioso(cliente);
        return ResultadoResolucionSesion.sinSesion(
          mensaje: TraduccionesPsicobloom.tr(
            'Tu sesión expiró. Vuelve a iniciar sesión para continuar.',
            'Your session expired. Log in again to continue.',
          ),
        );
      }
      return const ResultadoResolucionSesion.errorConexion();
    } on PostgrestException catch (_) {
      return ResultadoResolucionSesion.errorConexion(
        mensaje: TraduccionesPsicobloom.tr(
          'No se pudo consultar el perfil en el servidor. Comprueba tu conexión e inténtalo nuevamente.',
          'Could not check your profile on the server. Check your connection and try again.',
        ),
      );
    } on FormatException catch (error) {
      return ResultadoResolucionSesion.errorConexion(mensaje: error.message);
    } catch (_) {
      return const ResultadoResolucionSesion.errorConexion();
    }
  }

  /// Extrae una URL de foto valida desde los metadatos de sesion (ej. Google OAuth).
  static String? extraerFotoDesdeMetadatos(Map<String, dynamic>? metadatos) {
    if (metadatos == null) return null;
    for (final clave in const ['foto_url', 'avatar_url', 'picture']) {
      final valor = metadatos[clave];
      if (valor is String && valor.trim().isNotEmpty) {
        return valor.trim();
      }
    }
    return null;
  }

  /// Obtiene la foto disponible en la sesion activa (por ejemplo, avatar de Google)
  /// sin realizar llamadas de red ni requerir cambios en el esquema de base de datos.
  String? obtenerFotoUsuarioActual() {
    if (!ConfiguracionSupabase.estaConfigurado) {
      return null;
    }
    try {
      final usuario = Supabase.instance.client.auth.currentUser;
      return extraerFotoDesdeMetadatos(usuario?.userMetadata);
    } catch (_) {
      return null;
    }
  }

  /// Cierra la sesion del usuario, restablece el tema Clasico y limpia estado privado.
  Future<void> cerrarSesion() async {
    ControladorTemaPsicobloom.instancia.restablecerAClasicoAlCerrarSesion();
    GestorFavoritos.instancia.limpiar();
    GestorResultadoOrientacion.instancia.limpiar();
    GestorUbicacionSesionPaciente.instancia.reiniciarSesion();
    limpiarPerfilPacienteSincronizado();
    if (!ConfiguracionSupabase.estaConfigurado) {
      return;
    }
    final cliente = Supabase.instance.client;
    try {
      await ServicioNotificacionesPush.instancia
          .desvincularTokenAlCerrarSesion();
    } catch (_) {}
    try {
      await cliente.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      // Incluso si falla la red, intentamos limpiar la sesion local.
    } finally {
      ControladorTemaPsicobloom.instancia.restablecerAClasicoAlCerrarSesion();
    }
  }

  static Future<void> cerrarSesionLocalSilencioso(
    SupabaseClient cliente,
  ) async {
    ControladorTemaPsicobloom.instancia.restablecerAClasicoAlCerrarSesion();
    GestorFavoritos.instancia.limpiar();
    GestorResultadoOrientacion.instancia.limpiar();
    GestorUbicacionSesionPaciente.instancia.reiniciarSesion();
    limpiarPerfilPacienteSincronizado();
    try {
      await ServicioNotificacionesPush.instancia
          .desvincularTokenAlCerrarSesion();
    } catch (_) {}
    try {
      await cliente.auth.signOut(scope: SignOutScope.local);
    } catch (_) {}
  }

  static bool _esTokenAccesoExpirado(AuthException error) {
    final codigo = error.statusCode;
    final mensaje = error.message.toLowerCase();
    return codigo == '401' ||
        mensaje.contains('jwt') ||
        mensaje.contains('expired');
  }

  /// Determina si el error de Auth invalida definitivamente el refresh/sesion
  /// (revocacion, refresh token invalido o usuario inexistente), evitando
  /// borrar la sesion ante errores de permisos (403 generico), rate limit (429),
  /// red o errores del servidor (5xx).
  @visibleForTesting
  static bool esSesionDefinitivamenteInvalida(AuthException error) {
    final status = (error.statusCode ?? '').trim();
    final codigo = (error.code ?? '').trim().toLowerCase();
    final mensaje = error.message.toLowerCase();

    if (status == '429' ||
        status == '408' ||
        status.startsWith('5') ||
        codigo == 'over_request_rate_limit') {
      return false;
    }

    const codigosInvalidos = <String>{
      'refresh_token_not_found',
      'refresh_token_already_used',
      'session_not_found',
      'session_expired',
      'user_not_found',
      'user_banned',
      'bad_jwt',
      'invalid_grant',
    };
    if (codigosInvalidos.contains(codigo)) {
      return true;
    }

    return mensaje.contains('invalid refresh token') ||
        mensaje.contains('refresh token not found') ||
        mensaje.contains('refresh_token_not_found') ||
        mensaje.contains('refresh_token_already_used') ||
        mensaje.contains('invalid_grant') ||
        mensaje.contains('session_not_found') ||
        mensaje.contains(
          'session from session_id claim in jwt does not exist',
        ) ||
        mensaje.contains('user from sub claim in jwt does not exist') ||
        mensaje.contains('user_not_found');
  }
}
