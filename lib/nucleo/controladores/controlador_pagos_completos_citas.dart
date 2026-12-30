import 'package:flutter/foundation.dart';

import 'package:boom/modelos/pago_completo_cita.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_pagos_completos_citas.dart';

/// Controla la consulta, carga de comprobantes privados y reintento seguro sin
/// resubir archivos para pagos completos posteriores a la atencion.
class ControladorPagosCompletosCitas extends ChangeNotifier {
  ControladorPagosCompletosCitas({ServicioPagosCompletosCitas? servicio})
    : _servicio = servicio ?? const ServicioPagosCompletosCitas();

  final ServicioPagosCompletosCitas _servicio;

  Map<String, PagoCompletoCita> _pagosPorCita = const {};
  bool _estaCargando = false;
  String? _mensajeErrorCarga;
  final Set<String> _citasProcesando = <String>{};
  String? _mensajeErrorOperacion;

  /// Conserva en memoria la ruta ya subida cuando Storage tuvo exito pero la
  /// RPC `registrar_comprobante_pago_completo` fallo temporalmente, evitando
  /// volver a subir el mismo archivo al reintentar (incluso al reabrir).
  static final Map<String, String> _rutasPendientesRegistroPorCita =
      <String, String>{};

  static void limpiarRutasPendientesParaPruebas() {
    _rutasPendientesRegistroPorCita.clear();
  }

  ServicioPagosCompletosCitas get servicio => _servicio;
  Map<String, PagoCompletoCita> get pagosPorCita => _pagosPorCita;
  bool get estaCargando => _estaCargando;
  String? get mensajeErrorCarga => _mensajeErrorCarga;
  String? get mensajeErrorOperacion => _mensajeErrorOperacion;

  PagoCompletoCita? pagoDeCita(String idCita) => _pagosPorCita[idCita.trim()];

  bool estaProcesandoCita(String idCita) =>
      _citasProcesando.contains(idCita.trim());

  String? rutaPendienteRegistro(String idCita) =>
      _rutasPendientesRegistroPorCita[idCita.trim()];

  Future<void> cargarPagosPropios() async {
    _estaCargando = true;
    _mensajeErrorCarga = null;
    notifyListeners();

    try {
      final mapa = await _servicio.listarPagosCompletosPropios();
      _pagosPorCita = mapa;
      // Limpia pendientes cuya cita ya aparezca con comprobante en servidor.
      for (final entrada in mapa.entries) {
        if (entrada.value.tieneComprobante) {
          _rutasPendientesRegistroPorCita.remove(entrada.key);
        }
      }
      _mensajeErrorCarga = null;
    } catch (error) {
      _mensajeErrorCarga = ServicioPagosCompletosCitas.explicarError(error);
    } finally {
      _estaCargando = false;
      notifyListeners();
    }
  }

  /// Sube el comprobante privado al bucket `comprobantes-pago-completo` y luego
  /// lo registra en servidor. Si la carga funciona pero la RPC falla, conserva
  /// la ruta para reintentar el registro sin resubir la imagen.
  Future<bool> subirYRegistrarComprobante({
    required String idCita,
    required ArchivoComprobanteSeleccionado archivo,
  }) async {
    final idLimpio = idCita.trim();
    if (idLimpio.isEmpty || _citasProcesando.contains(idLimpio)) {
      return false;
    }

    _citasProcesando.add(idLimpio);
    _mensajeErrorOperacion = null;
    notifyListeners();

    try {
      final rutaSubida = await _servicio.subirComprobantePagoCompleto(
        idCita: idLimpio,
        archivo: archivo,
      );

      _rutasPendientesRegistroPorCita[idLimpio] = rutaSubida;

      final registrado = await _servicio.registrarComprobantePagoCompleto(
        idCita: idLimpio,
        rutaComprobante: rutaSubida,
      );
      if (!registrado) {
        _mensajeErrorOperacion = 'El servidor no confirmó el registro del comprobante. Puedes reintentar sin volver a subir el archivo.';
        return false;
      }

      _rutasPendientesRegistroPorCita.remove(idLimpio);
      await _refrescarPagosSilencioso();
      return true;
    } catch (error) {
      _mensajeErrorOperacion = ServicioPagosCompletosCitas.explicarError(error);
      return false;
    } finally {
      _citasProcesando.remove(idLimpio);
      notifyListeners();
    }
  }

  /// Reintenta registrar la ruta ya subida sin volver a cargarla en Storage.
  Future<bool> reintentarRegistroComprobantePendiente(String idCita) async {
    final idLimpio = idCita.trim();
    final rutaPendiente = _rutasPendientesRegistroPorCita[idLimpio];
    if (idLimpio.isEmpty ||
        rutaPendiente == null ||
        _citasProcesando.contains(idLimpio)) {
      return false;
    }

    _citasProcesando.add(idLimpio);
    _mensajeErrorOperacion = null;
    notifyListeners();

    try {
      // Verifica primero si el intento anterior ya se registro en servidor.
      final estadoServidor = await _servicio.listarPagosCompletosPropios();
      _pagosPorCita = estadoServidor;
      if (estadoServidor[idLimpio]?.tieneComprobante == true) {
        _rutasPendientesRegistroPorCita.remove(idLimpio);
        return true;
      }

      final registrado = await _servicio.registrarComprobantePagoCompleto(
        idCita: idLimpio,
        rutaComprobante: rutaPendiente,
      );
      if (!registrado) {
        _mensajeErrorOperacion = 'El servidor no confirmó el registro del comprobante. Inténtalo nuevamente.';
        return false;
      }

      _rutasPendientesRegistroPorCita.remove(idLimpio);
      await _refrescarPagosSilencioso();
      return true;
    } catch (error) {
      _mensajeErrorOperacion = ServicioPagosCompletosCitas.explicarError(error);
      return false;
    } finally {
      _citasProcesando.remove(idLimpio);
      notifyListeners();
    }
  }

  Future<void> _refrescarPagosSilencioso() async {
    try {
      final mapa = await _servicio.listarPagosCompletosPropios();
      _pagosPorCita = mapa;
      _mensajeErrorCarga = null;
    } catch (_) {
      // Mantiene el estado cargado si falla solo el refresco posterior.
    }
  }

  Future<String?> obtenerUrlTemporalQr(PagoCompletoCita pago) {
    final ruta = pago.rutaQrStorage?.trim() ?? '';
    if (ruta.isEmpty) return Future<String?>.value(null);
    return _servicio.obtenerUrlTemporalPrivada(
      bucket: ServicioPagosCompletosCitas.bucketQrPrivados,
      rutaObjeto: ruta,
    );
  }

  Future<String?> obtenerUrlTemporalComprobante(PagoCompletoCita pago) {
    final ruta = pago.comprobanteRuta?.trim() ?? '';
    if (ruta.isEmpty) return Future<String?>.value(null);
    return _servicio.obtenerUrlTemporalPrivada(
      bucket: ServicioPagosCompletosCitas.bucketComprobantesPagoCompleto,
      rutaObjeto: ruta,
    );
  }
}
