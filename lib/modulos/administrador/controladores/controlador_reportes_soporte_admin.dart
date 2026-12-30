import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:boom/nucleo/controladores/controlador_soporte_usuario.dart';
import 'package:boom/nucleo/modelos/reporte_soporte.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_push.dart';
import 'package:boom/nucleo/servicios/servicio_soporte_reportes.dart';

/// Controlador de la bandeja administrativa de reportes y soporte.
class ControladorReportesSoporteAdmin extends ChangeNotifier {
  ControladorReportesSoporteAdmin({
    ServicioSoporteReportes? servicio,
    this.tamanoPagina = 30,
  }) : servicio = servicio ?? const ServicioSoporteReportes() {
    ServicioNotificacionesPush.versionEventosFcm.addListener(_alRecibirFcm);
  }

  final ServicioSoporteReportes servicio;
  final int tamanoPagina;

  final List<ReporteSoporte> _reportes = <ReporteSoporte>[];
  FiltroEstadoSoporte _filtroActivo = FiltroEstadoSoporte.todos;
  int _pendientesTotal = 0;
  bool _estaCargando = false;
  bool _cargandoMas = false;
  bool _hayMas = false;
  bool _resolviendo = false;
  int _offset = 0;
  String? _mensajeErrorCarga;
  String? _mensajeErrorAccion;
  bool _desechado = false;

  List<ReporteSoporte> get reportes =>
      List<ReporteSoporte>.unmodifiable(_reportes);
  FiltroEstadoSoporte get filtroActivo => _filtroActivo;
  int get pendientesTotal => _pendientesTotal;
  bool get estaCargando => _estaCargando;
  bool get cargandoMas => _cargandoMas;
  bool get hayMas => _hayMas;
  bool get resolviendo => _resolviendo;
  String? get mensajeErrorCarga => _mensajeErrorCarga;
  String? get mensajeErrorAccion => _mensajeErrorAccion;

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

  Future<void> cambiarFiltro(FiltroEstadoSoporte filtro) async {
    if (_filtroActivo == filtro) return;
    _filtroActivo = filtro;
    _notificar();
    await cargarReportes(reiniciar: true);
  }

  Future<void> refrescarContadorPendientes() async {
    if (!servicio.estaDisponible) return;
    try {
      final total = await servicio.contarPendientesAdmin();
      if (_desechado) return;
      _pendientesTotal = total;
      ServicioSoporteReportes.contadorPendientesAdmin.value = total;
      _notificar();
    } catch (_) {
      // Mantiene el ultimo conteo conocido si falla la red de forma transitoria.
    }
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
      final lote = await servicio.listarReportesAdmin(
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
      unawaited(refrescarContadorPendientes());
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
      final lista = await servicio.listarReportesAdmin(
        limite: 1,
        offset: 0,
        idReporte: limpio,
      );
      if (lista.isEmpty) return null;
      return lista.first;
    } catch (error) {
      _mensajeErrorAccion = ServicioSoporteReportes.explicarError(error);
      _notificar();
      return null;
    }
  }

  Future<bool> resolverReporte({
    required String idReporte,
    required String respuestaAdmin,
  }) async {
    if (_resolviendo) return false;
    _resolviendo = true;
    _mensajeErrorAccion = null;
    _notificar();

    try {
      final ok = await servicio.resolverReporteAdmin(
        idReporte: idReporte,
        respuestaAdmin: respuestaAdmin,
      );
      if (!ok) {
        _mensajeErrorAccion =
            'No se pudo marcar el reporte como resuelto. Inténtalo nuevamente.';
        return false;
      }
      await cargarReportes(reiniciar: true, silencioso: true);
      await refrescarContadorPendientes();
      return true;
    } catch (error) {
      _mensajeErrorAccion = ServicioSoporteReportes.explicarError(error);
      return false;
    } finally {
      _resolviendo = false;
      _notificar();
    }
  }

  @override
  void dispose() {
    _desechado = true;
    ServicioNotificacionesPush.versionEventosFcm.removeListener(_alRecibirFcm);
    super.dispose();
  }
}
