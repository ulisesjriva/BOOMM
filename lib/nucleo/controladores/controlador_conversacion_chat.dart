import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:boom/modulos/paciente/componentes/navegacion_lateral_paciente.dart';
import 'package:boom/nucleo/modelos/chat_mensajeria.dart';
import 'package:boom/nucleo/servicios/servicio_chat.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_push.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';

/// Controlador compartido para una conversacion individual paciente-profesional.
/// Opera exclusivamente mediante RPC (sin Realtime), mantiene idempotencia ante
/// reintentos de red, pagina mensajes anteriores y refresca de forma moderada
/// mientras la pantalla permanece visible.
class ControladorConversacionChat extends ChangeNotifier {
  ControladorConversacionChat({
    required this.idConversacion,
    ServicioChat? servicio,
    ServicioNotificacionesSistema? servicioNotificaciones,
    ConversacionChat? conversacionInicial,
    this.idCitaContexto,
    this.tamanoPagina = 50,
    this.intervaloConsultaPeriodica = const Duration(seconds: 8),
  }) : servicio = servicio ?? const ServicioChat(),
       servicioNotificaciones =
           servicioNotificaciones ?? const ServicioNotificacionesSistema(),
       _conversacion = conversacionInicial {
    ServicioNotificacionesPush.versionEventosFcm.addListener(_alRecibirFcm);
  }

  final String idConversacion;
  final ServicioChat servicio;
  final ServicioNotificacionesSistema servicioNotificaciones;
  final String? idCitaContexto;
  final int tamanoPagina;
  final Duration intervaloConsultaPeriodica;

  ConversacionChat? _conversacion;
  final List<MensajeChat> _mensajes = <MensajeChat>[];
  bool _estaCargando = false;
  bool _cargandoAnteriores = false;
  bool _hayMensajesAnteriores = false;
  bool _enviando = false;
  bool _refrescandoSilencioso = false;
  String? _mensajeErrorCarga;
  String? _mensajeErrorEnvio;

  // Conserva la misma clave de idempotencia si un envio falla y se reintenta.
  String? _claveIdempotenciaPendiente;
  String? _contenidoPendienteClave;
  String? _ultimoIdMensajeMarcadoLeido;
  Timer? _temporizadorRefresco;
  bool _desechado = false;

  ConversacionChat? get conversacion => _conversacion;

  /// Mensajes ordenados cronologicamente del mas antiguo al mas reciente.
  List<MensajeChat> get mensajes => List<MensajeChat>.unmodifiable(_mensajes);

  bool get estaCargando => _estaCargando;
  bool get cargandoAnteriores => _cargandoAnteriores;
  bool get hayMensajesAnteriores => _hayMensajesAnteriores;
  bool get enviando => _enviando;
  bool get puedeEnviar => _conversacion?.puedeEnviar ?? true;
  String? get mensajeErrorCarga => _mensajeErrorCarga;
  String? get mensajeErrorEnvio => _mensajeErrorEnvio;
  String? get claveIdempotenciaActiva => _claveIdempotenciaPendiente;

  void _notificar() {
    if (!_desechado) {
      notifyListeners();
    }
  }

  void _alRecibirFcm() {
    if (_desechado || !servicio.estaDisponible) return;
    unawaited(cargarMensajes(silencioso: true));
  }

  /// Activa las consultas periodicas moderadas mientras la conversacion esta
  /// visible en primer plano.
  void iniciarConsultaPeriodica() {
    pausarConsultaPeriodica();
    if (_desechado ||
        intervaloConsultaPeriodica <= Duration.zero ||
        !servicio.estaDisponible) {
      return;
    }
    _temporizadorRefresco = Timer.periodic(intervaloConsultaPeriodica, (_) {
      if (_desechado || _estaCargando || _enviando || _refrescandoSilencioso) {
        return;
      }
      unawaited(cargarMensajes(silencioso: true));
    });
  }

  /// Cancela las consultas periodicas al salir o pasar la app a segundo plano.
  void pausarConsultaPeriodica() {
    _temporizadorRefresco?.cancel();
    _temporizadorRefresco = null;
  }

  void limpiarErrorEnvio() {
    if (_mensajeErrorEnvio != null) {
      _mensajeErrorEnvio = null;
      _notificar();
    }
  }

  /// Carga la ultima pagina de mensajes. Cuando `silencioso` es true, conserva
  /// el historial visible ante un fallo transitorio de red.
  Future<void> cargarMensajes({bool silencioso = false}) async {
    if (!servicio.estaDisponible || _desechado) return;
    if (silencioso && _refrescandoSilencioso) return;

    if (silencioso) {
      _refrescandoSilencioso = true;
    } else {
      _estaCargando = true;
      _mensajeErrorCarga = null;
      _notificar();
    }

    try {
      if (_conversacion == null && !silencioso) {
        unawaited(_intentarCargarResumenConversacion());
      }

      final loteDesc = await servicio.listarMensajesConversacionPropia(
        idConversacion: idConversacion,
        limite: tamanoPagina,
        antesDe: null,
      );
      if (_desechado) return;

      final ordenCronologico = loteDesc.reversed.toList(growable: false);
      if (silencioso && _mensajes.isNotEmpty) {
        _fusionarMensajes(ordenCronologico);
      } else {
        _mensajes
          ..clear()
          ..addAll(_deduplicar(ordenCronologico));
        _hayMensajesAnteriores = loteDesc.length == tamanoPagina;
      }

      _mensajeErrorCarga = null;
      if (_mensajes.isNotEmpty) {
        unawaited(_sincronizarLecturaSiCorresponde());
      }
    } catch (error) {
      if (_desechado) return;
      if (!silencioso || _mensajes.isEmpty) {
        _mensajeErrorCarga = ServicioChat.explicarError(error);
      }
    } finally {
      _estaCargando = false;
      _refrescandoSilencioso = false;
      _notificar();
    }
  }

  Future<void> _intentarCargarResumenConversacion() async {
    try {
      final lista = await servicio.listarConversacionesPropias(
        limite: 100,
        offset: 0,
      );
      if (_desechado) return;
      for (final item in lista) {
        if (item.idConversacion == idConversacion) {
          _conversacion = item;
          _notificar();
          return;
        }
      }
    } catch (_) {
      // No bloquea la visualizacion del historial si falla el resumen auxiliar.
    }
  }

  /// Carga mensajes anteriores usando `p_antes_de` con el ID del mensaje mas
  /// antiguo actualmente cargado.
  Future<void> cargarMensajesAnteriores() async {
    if (_desechado ||
        _cargandoAnteriores ||
        !_hayMensajesAnteriores ||
        _mensajes.isEmpty) {
      return;
    }

    _cargandoAnteriores = true;
    _mensajeErrorEnvio = null;
    _notificar();

    final idMasAntiguo = _mensajes.first.idMensaje;
    try {
      final loteDesc = await servicio.listarMensajesConversacionPropia(
        idConversacion: idConversacion,
        limite: tamanoPagina,
        antesDe: idMasAntiguo,
      );
      if (_desechado) return;

      final anteriores = loteDesc.reversed.toList(growable: false);
      final idsActuales = _mensajes.map((m) => m.idMensaje).toSet();
      final nuevosAnteriores = anteriores
          .where((m) => m.idMensaje.isEmpty || idsActuales.add(m.idMensaje))
          .toList(growable: false);

      if (nuevosAnteriores.isNotEmpty) {
        _mensajes.insertAll(0, nuevosAnteriores);
      }
      _hayMensajesAnteriores =
          loteDesc.length == tamanoPagina && nuevosAnteriores.isNotEmpty;
    } catch (error) {
      if (_desechado) return;
      _mensajeErrorEnvio = ServicioChat.explicarError(error);
    } finally {
      _cargandoAnteriores = false;
      _notificar();
    }
  }

  /// Envia un mensaje reutilizando la clave de idempotencia si se reintenta el
  /// mismo texto tras un error de red. Devuelve `true` solo cuando el servidor
  /// confirma el registro.
  Future<bool> enviarMensaje(String texto) async {
    if (_desechado || _enviando) return false;
    if (!puedeEnviar) {
      _mensajeErrorEnvio = 'Esta conversación está en modo solo lectura. No puedes enviar nuevos mensajes.';
      _notificar();
      return false;
    }

    final limpio = texto.trim();
    if (limpio.isEmpty) {
      _mensajeErrorEnvio = 'Escribe un mensaje antes de enviar.';
      _notificar();
      return false;
    }
    if (limpio.length > BorradoresMensajeChat.maximoCaracteresMensaje) {
      _mensajeErrorEnvio = 'El mensaje no puede superar los 2000 caracteres.';
      _notificar();
      return false;
    }

    if (_contenidoPendienteClave != limpio ||
        _claveIdempotenciaPendiente == null) {
      _claveIdempotenciaPendiente = ServicioChat.generarClaveIdempotencia();
      _contenidoPendienteClave = limpio;
    }
    final claveUsar = _claveIdempotenciaPendiente!;

    _enviando = true;
    _mensajeErrorEnvio = null;
    _notificar();

    try {
      final registrado = await servicio.enviarMensajePropio(
        idConversacion: idConversacion,
        contenido: limpio,
        claveIdempotencia: claveUsar,
        idCita: idCitaContexto,
      );
      if (_desechado) return true;

      _claveIdempotenciaPendiente = null;
      _contenidoPendienteClave = null;
      _fusionarMensajes(<MensajeChat>[registrado]);
      if (_conversacion != null) {
        _conversacion = _conversacion!.copiarCon(
          ultimoMensaje: registrado.contenido,
          ultimoMensajeEn: registrado.creadoEn,
          actualizadoEn: registrado.creadoEn,
        );
      }
      _mensajeErrorEnvio = null;
      unawaited(_sincronizarContadores());
      return true;
    } catch (error) {
      if (_desechado) return false;
      _mensajeErrorEnvio = ServicioChat.explicarError(error);
      return false;
    } finally {
      _enviando = false;
      _notificar();
    }
  }

  Future<void> _sincronizarLecturaSiCorresponde() async {
    if (_mensajes.isEmpty || !servicio.estaDisponible) return;
    final idUltimoMensaje = _mensajes.last.idMensaje.trim();
    if (idUltimoMensaje.isEmpty) return;

    final hayRecibidosSinLeer = _mensajes.any(
      (m) => !m.esPropio && !m.estaLeido,
    );
    final cambioUltimo = idUltimoMensaje != _ultimoIdMensajeMarcadoLeido;
    if (!cambioUltimo && !hayRecibidosSinLeer) {
      return;
    }

    try {
      await servicio.marcarMensajesLeidosPropios(
        idConversacion: idConversacion,
        hastaIdMensaje: idUltimoMensaje,
      );
      _ultimoIdMensajeMarcadoLeido = idUltimoMensaje;
      if (_conversacion != null && _conversacion!.noLeidos > 0) {
        _conversacion = _conversacion!.copiarCon(noLeidos: 0);
        _notificar();
      }
      await _sincronizarContadores();
    } catch (_) {
      // No interrumpe la lectura si falla temporalmente el marcado.
    }
  }

  Future<void> _sincronizarContadores() async {
    await ServicioChat.refrescarContadorGlobal(servicio);
    if (servicioNotificaciones.estaDisponible) {
      await NavegacionLateralPaciente.refrescarConteoNotificaciones(
        servicioNotificaciones,
      );
    }
  }

  List<MensajeChat> _deduplicar(List<MensajeChat> lista) {
    final vistos = <String>{};
    final resultado = <MensajeChat>[];
    for (final item in lista) {
      if (item.idMensaje.isEmpty || vistos.add(item.idMensaje)) {
        resultado.add(item);
      }
    }
    return resultado;
  }

  void _fusionarMensajes(List<MensajeChat> entrantes) {
    final porId = <String, int>{};
    for (var i = 0; i < _mensajes.length; i++) {
      final id = _mensajes[i].idMensaje;
      if (id.isNotEmpty) {
        porId[id] = i;
      }
    }
    for (final nuevo in entrantes) {
      final id = nuevo.idMensaje;
      if (id.isNotEmpty && porId.containsKey(id)) {
        _mensajes[porId[id]!] = nuevo;
      } else {
        if (id.isNotEmpty) {
          porId[id] = _mensajes.length;
        }
        _mensajes.add(nuevo);
      }
    }
  }

  @override
  void dispose() {
    _desechado = true;
    pausarConsultaPeriodica();
    ServicioNotificacionesPush.versionEventosFcm.removeListener(_alRecibirFcm);
    super.dispose();
  }
}
