import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:boom/nucleo/modelos/chat_mensajeria.dart';
import 'package:boom/nucleo/servicios/servicio_chat.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_push.dart';

/// Controlador de la bandeja compartida de conversaciones (paciente y profesional).
class ControladorBandejaChat extends ChangeNotifier {
  ControladorBandejaChat({ServicioChat? servicio, this.tamanoPagina = 30})
    : servicio = servicio ?? const ServicioChat() {
    ServicioNotificacionesPush.versionEventosFcm.addListener(_alRecibirFcm);
  }

  final ServicioChat servicio;
  final int tamanoPagina;

  final List<ConversacionChat> _conversaciones = <ConversacionChat>[];
  bool _estaCargando = false;
  bool _cargandoMas = false;
  bool _hayMas = false;
  String? _mensajeError;
  int _offset = 0;
  bool _desechado = false;

  List<ConversacionChat> get conversaciones =>
      List<ConversacionChat>.unmodifiable(_conversaciones);
  bool get estaCargando => _estaCargando;
  bool get cargandoMas => _cargandoMas;
  bool get hayMas => _hayMas;
  String? get mensajeError => _mensajeError;

  void _notificar() {
    if (!_desechado) {
      notifyListeners();
    }
  }

  void _alRecibirFcm() {
    if (_desechado || !servicio.estaDisponible) return;
    unawaited(cargarConversaciones(reiniciar: true, silencioso: true));
  }

  Future<void> cargarConversaciones({
    bool reiniciar = true,
    bool silencioso = false,
  }) async {
    if (!servicio.estaDisponible) {
      _estaCargando = false;
      _mensajeError = null;
      _notificar();
      return;
    }

    if (reiniciar) {
      if (!silencioso) {
        _estaCargando = true;
      }
      _cargandoMas = false;
      _mensajeError = null;
      _offset = 0;
      _notificar();
    } else {
      if (_cargandoMas || !_hayMas) return;
      _cargandoMas = true;
      _mensajeError = null;
      _notificar();
    }

    final offsetConsulta = reiniciar ? 0 : _offset;
    try {
      final lote = await servicio.listarConversacionesPropias(
        limite: tamanoPagina,
        offset: offsetConsulta,
      );
      if (_desechado) return;

      if (reiniciar) {
        _conversaciones.clear();
      }
      final idsExistentes = _conversaciones
          .map((c) => c.idConversacion)
          .toSet();
      for (final item in lote) {
        if (item.idConversacion.isEmpty ||
            idsExistentes.add(item.idConversacion)) {
          _conversaciones.add(item);
        }
      }
      _offset = offsetConsulta + lote.length;
      _hayMas = lote.length == tamanoPagina;
      _mensajeError = null;
      unawaited(ServicioChat.refrescarContadorGlobal(servicio));
    } catch (error) {
      if (_desechado) return;
      if (!silencioso || _conversaciones.isEmpty) {
        _mensajeError = ServicioChat.explicarError(error);
      }
    } finally {
      _estaCargando = false;
      _cargandoMas = false;
      _notificar();
    }
  }

  Future<void> cargarMas() => cargarConversaciones(reiniciar: false);

  @override
  void dispose() {
    _desechado = true;
    ServicioNotificacionesPush.versionEventosFcm.removeListener(_alRecibirFcm);
    super.dispose();
  }
}
