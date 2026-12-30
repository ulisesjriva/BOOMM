import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/nucleo/componentes/notificacion_flotante_bloom.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';

/// Manejador requerido en nivel superior para mensajes recibidos con la app en
/// segundo plano o terminada en Android/iOS.
@pragma('vm:entry-point')
Future<void> manejarMensajeSegundoPlanoFcm(RemoteMessage mensaje) async {
  try {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
    }
  } catch (_) {
    // No propagar excepciones dentro del isolate secundario de Android.
  }
}

/// Coordina Firebase Cloud Messaging (FCM) en el cliente Flutter:
/// - Inicializa Firebase solo en Android/iOS nativo sin afectar Web ni pruebas.
/// - Muestra avisos flotantes cuando llega una notificacion en primer plano.
/// - Captura aperturas desde segundo plano o estado cerrado (deep linking).
/// - Registra el token al iniciar sesion y lo desvincula al cerrar sesion.
class ServicioNotificacionesPush {
  ServicioNotificacionesPush({
    ServicioNotificacionesSistema? servicioSistema,
    this._lectorToken,
    this._solicitantePermiso,
    this._verificadorPlataformaMovil,
  }) : _servicioSistema =
           servicioSistema ?? const ServicioNotificacionesSistema();

  static final ServicioNotificacionesPush instancia =
      ServicioNotificacionesPush();

  /// Notificador global para sincronizar bandejas y contadores al recibir
  /// eventos FCM en primer plano o al abrir una notificacion.
  static final ValueNotifier<int> versionEventosFcm = ValueNotifier<int>(0);

  /// Incrementa la version de eventos FCM para que las pantallas escuchantes
  /// refresquen su bandeja y contador real desde Supabase.
  void notificarEventoFcmRecibido([Map<String, dynamic>? datos]) {
    versionEventosFcm.value++;
  }

  final ServicioNotificacionesSistema _servicioSistema;
  final Future<String?> Function()? _lectorToken;
  final Future<bool> Function()? _solicitantePermiso;
  final bool Function()? _verificadorPlataformaMovil;

  bool _firebaseInicializado = false;
  bool _escuchasRegistradas = false;
  String? _ultimoTokenRegistrado;
  DestinoNotificacionPush? _destinoPendienteInicio;
  void Function(DestinoNotificacionPush destino)? _alAbrirDestino;

  StreamSubscription<RemoteMessage>? _subscripcionPrimerPlano;
  StreamSubscription<RemoteMessage>? _subscripcionApertura;
  StreamSubscription<String>? _subscripcionRenovacionToken;

  bool get esPlataformaMovilNativa =>
      _verificadorPlataformaMovil?.call() ??
      (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS));

  /// Inicializa Firebase y registra el manejador de segundo plano antes de `runApp`.
  Future<void> inicializarFirebaseSiCorresponde() async {
    if (!esPlataformaMovilNativa) {
      return;
    }
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _firebaseInicializado = Firebase.apps.isNotEmpty;
      if (_firebaseInicializado) {
        FirebaseMessaging.onBackgroundMessage(manejarMensajeSegundoPlanoFcm);
      }
    } catch (error) {
      _firebaseInicializado = false;
      debugPrint('[PsicoBloom][FCM] Inicialización omitida: $error');
    }
  }

  /// Configura escuchas de primer plano, apertura de mensajes y token inicial.
  Future<void> inicializarEnArranque({
    GlobalKey<NavigatorState>? navegador,
    GlobalKey<ScaffoldMessengerState>? mensajero,
    void Function(DestinoNotificacionPush destino)? alAbrirDestino,
  }) async {
    _alAbrirDestino = alAbrirDestino;
    if (!esPlataformaMovilNativa) {
      return;
    }

    if (!_firebaseInicializado) {
      await inicializarFirebaseSiCorresponde();
    }
    if (!_firebaseInicializado || _escuchasRegistradas) {
      return;
    }

    _escuchasRegistradas = true;
    try {
      final mensajeria = FirebaseMessaging.instance;

      final mensajeInicial = await mensajeria.getInitialMessage();
      if (mensajeInicial != null) {
        final destino = _extraerDestinoDeMensaje(mensajeInicial);
        if (destino != null) {
          _destinoPendienteInicio = destino;
        }
      }

      _subscripcionPrimerPlano = FirebaseMessaging.onMessage.listen((mensaje) {
        notificarEventoFcmRecibido(Map<String, dynamic>.from(mensaje.data));
        final contexto = navegador?.currentContext;
        if (contexto == null || !contexto.mounted) {
          return;
        }
        final titulo = (mensaje.notification?.title ?? '').trim();
        final cuerpo = (mensaje.notification?.body ?? '').trim();
        final texto = [titulo, cuerpo].where((t) => t.isNotEmpty).join(': ');
        if (texto.isEmpty) {
          return;
        }
        NotificacionFlotanteBloom.mostrar(
          contexto,
          mensaje: texto,
          tipo: _tipoAvisoPorEvento(mensaje.data['tipo_evento']?.toString()),
        );
      });

      _subscripcionApertura = FirebaseMessaging.onMessageOpenedApp.listen((
        mensaje,
      ) {
        notificarEventoFcmRecibido(Map<String, dynamic>.from(mensaje.data));
        final destino = _extraerDestinoDeMensaje(mensaje);
        if (destino != null) {
          _alAbrirDestino?.call(destino);
        }
      });

      // Se conserva onTokenRefresh para recibir el token FCM usado por FCM HTTP v1.
      // ignore: deprecated_member_use
      _subscripcionRenovacionToken = mensajeria.onTokenRefresh.listen((token) {
        unawaited(_registrarTokenSiHaySesion(token));
      });
    } catch (error) {
      debugPrint('[PsicoBloom][FCM] Error registrando escuchas: $error');
    }
  }

  /// Guarda un destino de notificacion mientras el usuario completa el inicio de sesion.
  void guardarDestinoPendienteInicio(DestinoNotificacionPush destino) {
    _destinoPendienteInicio = destino;
  }

  /// Devuelve y limpia el destino capturado si la app se abrio desde una notificacion.
  DestinoNotificacionPush? tomarDestinoPendienteInicio() {
    final pendiente = _destinoPendienteInicio;
    _destinoPendienteInicio = null;
    return pendiente;
  }

  /// Solicita permiso de notificaciones y registra el token FCM del usuario activo.
  Future<void> sincronizarTokenSesionActiva() async {
    final usaDoblesDePrueba =
        _lectorToken != null ||
        _solicitantePermiso != null ||
        _servicioSistema.ejecutorRpc != null;

    if (!usaDoblesDePrueba &&
        (!esPlataformaMovilNativa || !ConfiguracionSupabase.estaConfigurado)) {
      return;
    }

    try {
      if (!usaDoblesDePrueba && !_firebaseInicializado) {
        await inicializarFirebaseSiCorresponde();
        if (!_firebaseInicializado) return;
      }

      final permisoConcedido = await _solicitarPermiso(
        usaDoblesDePrueba: usaDoblesDePrueba,
      );
      if (!permisoConcedido) {
        return;
      }

      final token = usaDoblesDePrueba
          ? await _lectorToken?.call()
          // ignore: deprecated_member_use
          : await FirebaseMessaging.instance.getToken();

      final limpio = token?.trim() ?? '';
      if (limpio.length < 20) {
        return;
      }
      _ultimoTokenRegistrado = limpio;

      await _servicioSistema.registrarTokenFcm(
        limpio,
        plataforma: _nombrePlataforma(),
      );
    } catch (error) {
      debugPrint('[PsicoBloom][FCM] No se pudo sincronizar el token: $error');
    }
  }

  /// Desvincula el token FCM del usuario antes de cerrar sesion para preservar privacidad.
  Future<void> desvincularTokenAlCerrarSesion() async {
    final usaDoblesDePrueba =
        _lectorToken != null || _servicioSistema.ejecutorRpc != null;

    if (!usaDoblesDePrueba &&
        (!esPlataformaMovilNativa || !ConfiguracionSupabase.estaConfigurado)) {
      return;
    }

    try {
      var token = _ultimoTokenRegistrado;
      if ((token == null || token.trim().isEmpty) &&
          (usaDoblesDePrueba || _firebaseInicializado)) {
        token = usaDoblesDePrueba
            ? await _lectorToken?.call()
            // ignore: deprecated_member_use
            : await FirebaseMessaging.instance.getToken();
      }
      final limpio = token?.trim() ?? '';
      if (limpio.isNotEmpty) {
        await _servicioSistema
            .eliminarTokenFcm(limpio)
            .timeout(const Duration(seconds: 3));
      }
    } catch (_) {
      // No impedir el cierre de sesion si no hay red.
    } finally {
      _ultimoTokenRegistrado = null;
      _destinoPendienteInicio = null;
    }
  }

  Future<void> _registrarTokenSiHaySesion(String token) async {
    final limpio = token.trim();
    if (limpio.length < 20 || !ConfiguracionSupabase.estaConfigurado) {
      return;
    }
    try {
      if (Supabase.instance.client.auth.currentSession == null) {
        return;
      }
      _ultimoTokenRegistrado = limpio;
      await _servicioSistema.registrarTokenFcm(
        limpio,
        plataforma: _nombrePlataforma(),
      );
    } catch (_) {}
  }

  Future<bool> _solicitarPermiso({required bool usaDoblesDePrueba}) async {
    if (_solicitantePermiso != null) {
      return _solicitantePermiso();
    }
    if (usaDoblesDePrueba) {
      return true;
    }
    final ajustes = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    return ajustes.authorizationStatus == AuthorizationStatus.authorized ||
        ajustes.authorizationStatus == AuthorizationStatus.provisional;
  }

  String _nombrePlataforma() {
    if (kIsWeb) return 'web';
    if (defaultTargetPlatform == TargetPlatform.iOS) return 'ios';
    return 'android';
  }

  DestinoNotificacionPush? _extraerDestinoDeMensaje(RemoteMessage mensaje) {
    if (mensaje.data.isEmpty) {
      return null;
    }
    final destino = DestinoNotificacionPush.desdeMapa(
      Map<String, dynamic>.from(mensaje.data),
    );
    if (destino.ruta.isEmpty && (destino.tipoEvento ?? '').isEmpty) {
      return null;
    }
    return destino;
  }

  TipoNotificacionFlotante _tipoAvisoPorEvento(String? tipoEvento) {
    switch (tipoEvento) {
      case 'cita_confirmada':
      case 'adelanto_verificado':
      case 'resultado_revision_profesional':
        return TipoNotificacionFlotante.exito;
      case 'cita_rechazada':
      case 'cita_cancelada_paciente':
      case 'adelanto_observado':
      case 'adelanto_vencido':
      case 'adelanto_incidencia':
      case 'alerta_moderacion':
      case 'cambio_estado_cuenta':
        return TipoNotificacionFlotante.advertencia;
      case 'adelanto_pendiente':
      case 'adelanto_comprobante_en_revision':
      case 'cita_finalizada_calificar':
      case 'nuevo_mensaje':
      case 'soporte_nuevo_reporte':
      case 'soporte_reporte_resuelto':
      default:
        return TipoNotificacionFlotante.informacion;
    }
  }

  Future<void> liberarRecursos() async {
    await _subscripcionPrimerPlano?.cancel();
    await _subscripcionApertura?.cancel();
    await _subscripcionRenovacionToken?.cancel();
    _escuchasRegistradas = false;
  }
}
