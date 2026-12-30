import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:boom/nucleo/modelos/reporte_soporte.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_push.dart';
import 'package:boom/nucleo/servicios/servicio_soporte_reportes.dart';

enum FiltroEstadoSoporte { todos, pendientes, resueltos }

/// Resultado de un intento de envio de reporte con o sin evidencia.
class ResultadoEnvioReporte {
  const ResultadoEnvioReporte({
    required this.reporteCreado,
    required this.evidenciaPendiente,
    this.idReporte,
    this.mensajeError,
  });

  final bool reporteCreado;
  final bool evidenciaPendiente;
  final String? idReporte;
  final String? mensajeError;

  bool get exitosoCompleto => reporteCreado && !evidenciaPendiente;
}

/// Controlador compartido para Ayuda y soporte (Paciente y Profesional).
/// Maneja idempotencia, fallo parcial al subir/registrar evidencia sin duplicar
/// el reporte, filtros y paginacion de Mis reportes.
class ControladorSoporteUsuario extends ChangeNotifier {
  ControladorSoporteUsuario({
    ServicioSoporteReportes? servicio,
    this.tamanoPagina = 30,
  }) : servicio = servicio ?? const ServicioSoporteReportes() {
    ServicioNotificacionesPush.versionEventosFcm.addListener(_alRecibirFcm);
  }

  final ServicioSoporteReportes servicio;
  final int tamanoPagina;

  String _correoContacto = ReglasReporteSoporte.correoSoporteRespaldo;
  final List<ReporteSoporte> _reportes = <ReporteSoporte>[];
  FiltroEstadoSoporte _filtroActivo = FiltroEstadoSoporte.todos;
  bool _estaCargando = false;
  bool _cargandoMas = false;
  bool _hayMas = false;
  bool _enviando = false;
  int _offset = 0;
  String? _mensajeErrorCarga;
  String? _mensajeErrorOperacion;

  // Idempotencia para evitar duplicados al reintentar crear el reporte.
  String? _claveIdempotenciaActiva;

  // Estado para reintentar unicamente la evidencia si el reporte ya se creo.
  String? _idReportePendienteEvidencia;
  String? _rutaEvidenciaSubidaPendiente;
  final Map<String, String> _rutasSubidasPorReporte = <String, String>{};
  bool _desechado = false;

  String get correoContacto => _correoContacto;
  List<ReporteSoporte> get reportes =>
      List<ReporteSoporte>.unmodifiable(_reportes);
  FiltroEstadoSoporte get filtroActivo => _filtroActivo;
  bool get estaCargando => _estaCargando;
  bool get cargandoMas => _cargandoMas;
  bool get hayMas => _hayMas;
  bool get enviando => _enviando;
  String? get mensajeErrorCarga => _mensajeErrorCarga;
  String? get mensajeErrorOperacion => _mensajeErrorOperacion;
  String? get idReportePendienteEvidencia => _idReportePendienteEvidencia;
  bool get tieneEvidenciaPendienteDeReintento =>
      _idReportePendienteEvidencia != null &&
      _idReportePendienteEvidencia!.isNotEmpty;

  String? get _estadoRpc {
    switch (_filtroActivo) {
      case FiltroEstadoSoporte.todos:
        return null;
      case FiltroEstadoSoporte.pendientes:
        return 'pendiente';
      case FiltroEstadoSoporte.resueltos:
        return 'resuelto';
    }
  }

  void _notificar() {
    if (!_desechado) notifyListeners();
  }

  void _alRecibirFcm() {
    if (_desechado || !servicio.estaDisponible) return;
    unawaited(cargarReportes(reiniciar: true, silencioso: true));
  }

  void limpiarErrorOperacion() {
    if (_mensajeErrorOperacion != null) {
      _mensajeErrorOperacion = null;
      _notificar();
    }
  }

  void reiniciarBorradorEnvio() {
    _claveIdempotenciaActiva = null;
    _idReportePendienteEvidencia = null;
    _rutaEvidenciaSubidaPendiente = null;
    _mensajeErrorOperacion = null;
    _notificar();
  }

  Future<void> cargarInicial() async {
    await Future.wait(<Future<void>>[
      cargarContactoSoporte(),
      cargarReportes(reiniciar: true),
    ]);
  }

  Future<void> cargarContactoSoporte() async {
    if (!servicio.estaDisponible) return;
    final correo = await servicio.obtenerContactoSoporte();
    if (_desechado) return;
    if (correo.isNotEmpty && correo != _correoContacto) {
      _correoContacto = correo;
      _notificar();
    }
  }

  Future<void> cambiarFiltro(FiltroEstadoSoporte filtro) async {
    if (_filtroActivo == filtro) return;
    _filtroActivo = filtro;
    _notificar();
    await cargarReportes(reiniciar: true);
  }

  Future<void> cargarReportes({
    bool reiniciar = true,
    bool silencioso = false,
  }) async {
    if (!servicio.estaDisponible) {
      _estaCargando = false;
      _notificar();
      return;
    }

    if (reiniciar) {
      if (!silencioso) _estaCargando = true;
      _cargandoMas = false;
      _mensajeErrorCarga = null;
      _offset = 0;
      _notificar();
    } else {
      if (_cargandoMas || !_hayMas) return;
      _cargandoMas = true;
      _notificar();
    }

    final offsetConsulta = reiniciar ? 0 : _offset;
    try {
      final lote = await servicio.listarReportesPropios(
        estado: _estadoRpc,
        limite: tamanoPagina,
        offset: offsetConsulta,
      );
      if (_desechado) return;

      if (reiniciar) _reportes.clear();
      final idsExistentes = _reportes.map((r) => r.idReporte).toSet();
      for (final item in lote) {
        if (item.idReporte.isEmpty || idsExistentes.add(item.idReporte)) {
          _reportes.add(item);
        }
      }
      _offset = offsetConsulta + lote.length;
      _hayMas = lote.length == tamanoPagina;
      _mensajeErrorCarga = null;
    } catch (error) {
      if (_desechado) return;
      if (!silencioso || _reportes.isEmpty) {
        _mensajeErrorCarga = ServicioSoporteReportes.explicarError(error);
      }
    } finally {
      _estaCargando = false;
      _cargandoMas = false;
      _notificar();
    }
  }

  Future<void> cargarMas() => cargarReportes(reiniciar: false);

  Future<ReporteSoporte?> obtenerReportePorId(String idReporte) async {
    final limpio = idReporte.trim();
    if (limpio.isEmpty || !servicio.estaDisponible) return null;
    try {
      final lista = await servicio.listarReportesPropios(
        limite: 1,
        offset: 0,
        idReporte: limpio,
      );
      if (lista.isEmpty) return null;
      return lista.first;
    } catch (error) {
      _mensajeErrorOperacion = ServicioSoporteReportes.explicarError(error);
      _notificar();
      return null;
    }
  }

  /// Crea el reporte y, si hay evidencia, la sube y registra.
  /// Ante fallo de evidencia conserva `idReportePendienteEvidencia` para que el
  /// usuario reintente unicamente la evidencia sin duplicar el reporte.
  Future<ResultadoEnvioReporte> enviarReporte({
    required String asunto,
    required String tipoInconveniente,
    required String descripcion,
    String? idCita,
    ArchivoComprobanteSeleccionado? evidencia,
  }) async {
    if (_enviando) {
      return const ResultadoEnvioReporte(
        reporteCreado: false,
        evidenciaPendiente: false,
      );
    }

    _enviando = true;
    _mensajeErrorOperacion = null;
    _notificar();

    try {
      var idReporte = _idReportePendienteEvidencia;
      if (idReporte == null || idReporte.isEmpty) {
        _claveIdempotenciaActiva ??=
            ServicioSoporteReportes.generarClaveIdempotencia();
        idReporte = await servicio.crearReportePropio(
          asunto: asunto,
          tipoInconveniente: tipoInconveniente,
          descripcion: descripcion,
          claveIdempotencia: _claveIdempotenciaActiva!,
          idCita: idCita,
        );
        _claveIdempotenciaActiva = null;
      }

      if (evidencia != null) {
        final okEvidencia = await _subirYAdjuntarEvidencia(
          idReporte: idReporte,
          archivo: evidencia,
        );
        if (!okEvidencia) {
          _idReportePendienteEvidencia = idReporte;
          unawaited(cargarReportes(reiniciar: true, silencioso: true));
          return ResultadoEnvioReporte(
            reporteCreado: true,
            evidenciaPendiente: true,
            idReporte: idReporte,
            mensajeError: _mensajeErrorOperacion,
          );
        }
      }

      _idReportePendienteEvidencia = null;
      _rutaEvidenciaSubidaPendiente = null;
      _rutasSubidasPorReporte.remove(idReporte);
      await cargarReportes(reiniciar: true, silencioso: true);
      return ResultadoEnvioReporte(
        reporteCreado: true,
        evidenciaPendiente: false,
        idReporte: idReporte,
      );
    } catch (error) {
      _mensajeErrorOperacion = ServicioSoporteReportes.explicarError(error);
      return ResultadoEnvioReporte(
        reporteCreado: false,
        evidenciaPendiente: false,
        mensajeError: _mensajeErrorOperacion,
      );
    } finally {
      _enviando = false;
      _notificar();
    }
  }

  /// Reintenta unicamente la subida/registro de la evidencia de un reporte ya
  /// creado (nunca llama a `crear_reporte_soporte_propio`).
  Future<bool> reintentarAdjuntarEvidencia({
    required String idReporte,
    ArchivoComprobanteSeleccionado? archivo,
    bool estaResuelto = false,
  }) async {
    if (_enviando) return false;
    if (estaResuelto) {
      _mensajeErrorOperacion =
          'Este reporte ya fue resuelto y no permite adjuntar evidencias.';
      _notificar();
      return false;
    }

    _enviando = true;
    _mensajeErrorOperacion = null;
    _notificar();

    try {
      final ok = await _subirYAdjuntarEvidencia(
        idReporte: idReporte,
        archivo: archivo,
      );
      if (ok) {
        if (_idReportePendienteEvidencia == idReporte) {
          _idReportePendienteEvidencia = null;
          _rutaEvidenciaSubidaPendiente = null;
        }
        _rutasSubidasPorReporte.remove(idReporte);
        await cargarReportes(reiniciar: true, silencioso: true);
      }
      return ok;
    } finally {
      _enviando = false;
      _notificar();
    }
  }

  Future<bool> _subirYAdjuntarEvidencia({
    required String idReporte,
    ArchivoComprobanteSeleccionado? archivo,
  }) async {
    try {
      var ruta =
          _rutasSubidasPorReporte[idReporte] ??
          (_idReportePendienteEvidencia == idReporte
              ? _rutaEvidenciaSubidaPendiente
              : null);

      if (ruta == null || ruta.isEmpty) {
        if (archivo == null) {
          _mensajeErrorOperacion = 'Selecciona una imagen PNG o JPEG.';
          return false;
        }
        ruta = await servicio.subirEvidenciaPrivada(
          idReporte: idReporte,
          archivo: archivo,
        );
        _rutasSubidasPorReporte[idReporte] = ruta;
        if (_idReportePendienteEvidencia == idReporte ||
            _idReportePendienteEvidencia == null) {
          _rutaEvidenciaSubidaPendiente = ruta;
        }
      }

      final registrado = await servicio.adjuntarEvidenciaPropia(
        idReporte: idReporte,
        ruta: ruta,
      );
      if (!registrado) {
        _mensajeErrorOperacion = 'El reporte fue creado, pero no se pudo vincular la evidencia. Intenta adjuntarla nuevamente.';
        return false;
      }
      return true;
    } catch (error) {
      final detalle = ServicioSoporteReportes.explicarError(error);
      _mensajeErrorOperacion =
          'Tu reporte ya fue creado, pero la evidencia no pudo guardarse ($detalle). Puedes reintentar solo la evidencia sin duplicar el reporte.';
      return false;
    }
  }

  bool tieneRutaPendienteRegistro(String idReporte) =>
      _rutasSubidasPorReporte.containsKey(idReporte);

  @override
  void dispose() {
    _desechado = true;
    ServicioNotificacionesPush.versionEventosFcm.removeListener(_alRecibirFcm);
    super.dispose();
  }
}
