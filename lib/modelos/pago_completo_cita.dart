import 'package:boom/modelos/adelanto_cita.dart';
import 'package:boom/modulos/paciente/modelos/info_economica_profesional.dart';

/// Registro de pago completo posterior a la atencion para citas creadas sin
/// adelanto. Mapea exactamente las columnas devueltas por la RPC autorizada
/// `listar_pagos_completos_propios`.
class PagoCompletoCita {
  final String idCita;
  final int precioConsultaCentavos;
  final String moneda;
  final String? rutaQrStorage;
  final String? bancoBeneficiario;
  final String? titularBeneficiario;
  final String? comprobanteRuta;
  final DateTime? comprobanteEn;
  final bool puedeAdjuntar;

  const PagoCompletoCita({
    required this.idCita,
    required this.precioConsultaCentavos,
    this.moneda = 'USD',
    this.rutaQrStorage,
    this.bancoBeneficiario,
    this.titularBeneficiario,
    this.comprobanteRuta,
    this.comprobanteEn,
    required this.puedeAdjuntar,
  });

  String get textoPrecioConsulta =>
      InfoEconomicaProfesional.formatearCentavosUsd(precioConsultaCentavos);

  bool get tieneComprobante =>
      comprobanteRuta != null && comprobanteRuta!.trim().isNotEmpty;

  bool get tieneQrConfigurado =>
      rutaQrStorage != null && rutaQrStorage!.trim().isNotEmpty;

  bool get tieneDatosBancarios =>
      (bancoBeneficiario != null && bancoBeneficiario!.trim().isNotEmpty) ||
      (titularBeneficiario != null && titularBeneficiario!.trim().isNotEmpty);

  String? get textoComprobanteEnEcuador =>
      comprobanteEn != null ? formatearFechaHoraEcuador(comprobanteEn!) : null;

  factory PagoCompletoCita.desdeMapa(Map<String, dynamic> datos) {
    final idCita = (datos['id_cita'] as String?)?.trim() ?? '';
    if (idCita.isEmpty) {
      throw const FormatException('Falta el identificador de la cita.');
    }

    final monedaRaw = (datos['moneda'] as String?)?.trim() ?? '';
    if (monedaRaw != 'USD') {
      throw const FormatException('La moneda del pago completo debe ser USD.');
    }

    final precioCentavos = InfoEconomicaProfesional.parsearCentavos(
      datos['precio_consulta'],
    );
    if (precioCentavos == null ||
        precioCentavos < InfoEconomicaProfesional.centavosMinimosUsd ||
        precioCentavos > InfoEconomicaProfesional.centavosMaximosUsd) {
      throw const FormatException(
        'El valor de la consulta para el pago completo es inválido.',
      );
    }

    final puedeAdjuntarRaw = datos['puede_adjuntar'];
    if (puedeAdjuntarRaw is! bool) {
      throw const FormatException(
        'La respuesta no indica correctamente si se puede adjuntar comprobante.',
      );
    }

    return PagoCompletoCita(
      idCita: idCita,
      precioConsultaCentavos: precioCentavos,
      moneda: monedaRaw,
      rutaQrStorage: _normalizarTextoOpcional(datos['ruta_qr_storage']),
      bancoBeneficiario: _normalizarTextoOpcional(datos['banco_beneficiario']),
      titularBeneficiario: _normalizarTextoOpcional(
        datos['titular_beneficiario'],
      ),
      comprobanteRuta: _normalizarTextoOpcional(datos['comprobante_ruta']),
      comprobanteEn: _parsearFechaUtc(datos['comprobante_en']),
      puedeAdjuntar: puedeAdjuntarRaw,
    );
  }
}

String? _normalizarTextoOpcional(dynamic valor) {
  if (valor is! String) return null;
  final limpio = valor.trim();
  return limpio.isEmpty ? null : limpio;
}

DateTime? _parsearFechaUtc(dynamic valor) {
  if (valor == null) return null;
  if (valor is DateTime) return valor.toUtc();
  if (valor is String && valor.trim().isNotEmpty) {
    return DateTime.tryParse(valor.trim())?.toUtc();
  }
  return null;
}
