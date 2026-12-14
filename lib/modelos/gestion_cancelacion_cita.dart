import 'package:boom/modelos/adelanto_cita.dart';
import 'package:boom/modulos/paciente/modelos/info_economica_profesional.dart';

/// Contexto informativo opcional de la cita para presentar un resumen claro
/// en la vista de cancelacion, devolucion e historial.
class ResumenCitaParaHistorial {
  const ResumenCitaParaHistorial({
    this.nombrePersona,
    this.rolPersona,
    this.fechaLegible,
    this.rangoHorario,
    this.modalidad,
    this.fechaSolicitudUtc,
  });

  final String? nombrePersona;
  final String? rolPersona;
  final String? fechaLegible;
  final String? rangoHorario;
  final String? modalidad;
  final DateTime? fechaSolicitudUtc;

  String? get fechaSolicitudEcuador => fechaSolicitudUtc == null
      ? null
      : formatearFechaHoraEcuador(fechaSolicitudUtc!);
}

/// La devolución registrada representa el reporte del profesional, no una
/// confirmación bancaria automática ni una nueva confirmación de cita.
class GestionCancelacionCita {
  final Map<String, dynamic> _datos;
  const GestionCancelacionCita._(this._datos);

  factory GestionCancelacionCita.desdeMapa(Map<String, dynamic> datos) {
    const pagos = {
      'no_reportado',
      'pendiente_verificacion',
      'recibido',
      'no_recibido',
    };
    const devoluciones = {
      'no_aplica',
      'pendiente_verificacion',
      'pendiente_devolucion',
      'registrada',
    };
    final centavos = InfoEconomicaProfesional.parsearCentavos(
      datos['monto_adelanto'],
    );
    if (datos['id_cita'] is! String ||
        (datos['id_cita'] as String).isEmpty ||
        !pagos.contains(datos['estado_pago']) ||
        !devoluciones.contains(datos['estado_devolucion']) ||
        !{'paciente', 'profesional'}.contains(datos['rol']) ||
        centavos == null ||
        centavos < 0 ||
        datos['moneda'] != 'USD') {
      throw const FormatException('Respuesta de cancelación inválida.');
    }
    for (final campo in [
      'puede_cancelar',
      'corresponde_devolucion',
      'puede_revisar_pago',
      'puede_registrar_devolucion',
    ]) {
      if (datos[campo] is! bool) {
        throw FormatException('Indicador inválido: $campo.');
      }
    }
    if (datos['puede_cancelar'] == true &&
        (datos['version_previa'] is! String ||
            (datos['version_previa'] as String).isEmpty)) {
      throw const FormatException('Falta la versión de la confirmación.');
    }
    return GestionCancelacionCita._(Map.unmodifiable(datos));
  }

  String get idCita => _datos['id_cita'] as String;
  String get rol => _datos['rol'] as String;
  String get estadoCita => _datos['estado_cita'] as String;
  String get estadoPago => _datos['estado_pago'] as String;
  String get estadoDevolucion => _datos['estado_devolucion'] as String;
  String get versionPrevia => _datos['version_previa'] as String? ?? '';
  bool get puedeCancelar => _datos['puede_cancelar'] == true;
  bool get correspondeDevolucion => _datos['corresponde_devolucion'] == true;
  bool get puedeRevisarPago => _datos['puede_revisar_pago'] == true;
  bool get puedeRegistrarDevolucion =>
      _datos['puede_registrar_devolucion'] == true;
  bool get estaCancelada => _datos['cancelada_en'] != null;
  int get montoCentavos =>
      InfoEconomicaProfesional.parsearCentavos(_datos['monto_adelanto'])!;
  String get textoMonto =>
      InfoEconomicaProfesional.formatearCentavosUsd(montoCentavos);
  String? get rutaComprobante =>
      _datos['ruta_comprobante_devolucion'] as String?;
  String? get referencia => _datos['referencia_devolucion'] as String?;
  String? get motivo => _datos['motivo'] as String?;
  String? get motivoRevision => _datos['motivo_revision'] as String?;

  String? get actorCancelacion {
    final valor = (_datos['actor'] as String?)?.trim();
    return (valor == null || valor.isEmpty) ? null : valor;
  }

  String? get etiquetaActorCancelacion => switch (actorCancelacion) {
    'paciente' => 'el paciente',
    'profesional' => 'el profesional',
    _ => null,
  };

  String? get fechaCancelacion {
    final fecha = DateTime.tryParse(_datos['cancelada_en'] as String? ?? '');
    return fecha == null ? null : formatearFechaHoraEcuador(fecha);
  }

  String? get fechaRevisionPago {
    final fecha = DateTime.tryParse(
      _datos['pago_revisado_en'] as String? ?? '',
    );
    return fecha == null ? null : formatearFechaHoraEcuador(fecha);
  }

  String? get fechaRegistroDevolucion {
    final fecha = DateTime.tryParse(
      _datos['devolucion_registrada_en'] as String? ?? '',
    );
    return fecha == null ? null : formatearFechaHoraEcuador(fecha);
  }

  String get etiquetaEstadoCitaLegible {
    if (estaCancelada || estadoCita == 'cancelada') {
      return 'Cita cancelada';
    }
    return switch (estadoCita.trim().toLowerCase()) {
      'pendiente' =>
        puedeCancelar ? 'Solicitud pendiente' : 'Solicitud vencida',
      'confirmada' => puedeCancelar ? 'Cita confirmada' : 'Sesión concluida',
      'rechazada' => 'Solicitud rechazada',
      'finalizada' => 'Sesión finalizada',
      _ => estadoCita,
    };
  }

  String get etiquetaEstadoPagoLegible {
    if (montoCentavos == 0) {
      return 'Sin cobro de adelanto';
    }
    return switch (estadoPago) {
      'recibido' => 'Ingreso verificado',
      'pendiente_verificacion' => 'Pago reportado en revisión',
      'no_recibido' => 'Ingreso no recibido',
      _ => 'Sin pago reportado',
    };
  }

  String get textoConsecuencia {
    if (montoCentavos == 0) {
      return 'Esta cita se registró sin cobro de adelanto, por lo que no requiere devolución económica.';
    }
    if (estadoPago == 'no_reportado') {
      if (rol == 'paciente') {
        if (puedeCancelar) {
          return 'No hay ningún pago reportado ni verificado para esta reserva, por lo que no se genera ninguna devolución. Si ya transferiste el adelanto configurado ($textoMonto), indícalo antes de cancelar para que el profesional revise el ingreso.';
        }
        return 'No se registró ningún pago ni ingreso verificado para esta reserva, por lo que no corresponde devolución económica.';
      }
      if (puedeCancelar) {
        return 'El paciente no ha reportado ningún pago para esta reserva, por lo que no hay devolución pendiente. Si el paciente informa posteriormente una transferencia, podrás revisarla en tu cuenta bancaria.';
      }
      return 'No se registró ningún pago ni ingreso verificado por parte del paciente para esta reserva, por lo que no corresponde devolución económica.';
    }
    if (estadoPago == 'pendiente_verificacion') {
      if (correspondeDevolucion) {
        return 'El pago reportado por $textoMonto sigue pendiente de verificación bancaria; aún no figura como ingreso recibido ni genera devolución automática. Cancelar no confirma el pago: solo corresponderá devolución si el profesional verifica el ingreso real.';
      }
      return 'El pago reportado por $textoMonto sigue pendiente de verificación bancaria; aún no figura como ingreso recibido. Según la anticipación o la reprogramación previa, no corresponde devolución. Cancelar no confirma el pago.';
    }
    if (estadoPago == 'no_recibido') {
      return 'El profesional registró que no recibió el ingreso. No se genera devolución.';
    }
    if (estadoDevolucion == 'registrada') {
      return 'El profesional registró la devolución del adelanto verificado ($textoMonto). Esta constancia refleja su declaración y no constituye una verificación bancaria automática.';
    }
    return correspondeDevolucion
        ? 'Corresponde la devolución completa del adelanto recibido: $textoMonto.'
        : 'El adelanto recibido ($textoMonto) no tiene devolución según las condiciones aceptadas.';
  }

  String get etiquetaDevolucion => switch (estadoDevolucion) {
    'pendiente_verificacion' => 'Ingreso pendiente de verificación',
    'pendiente_devolucion' => 'Devolución pendiente',
    'registrada' => 'Devolución registrada por el profesional',
    _ => 'Sin devolución pendiente',
  };
}
