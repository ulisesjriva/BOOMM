import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';

import 'horario_disponibilidad.dart';

enum FiltroEstadoCitaProfesional {
  pendientes('pendiente', 'Pendientes'),
  confirmadas('confirmada', 'Confirmadas'),
  rechazadas('rechazada', 'Rechazadas'),
  canceladas('cancelada', 'Canceladas'),
  finalizadas('finalizada', 'Finalizadas');

  const FiltroEstadoCitaProfesional(this.valorEstado, this.etiqueta);

  final String valorEstado;
  final String etiqueta;
}

enum FiltroRangoFechaCitaProfesional {
  todos('todos', 'Todos'),
  hoy('hoy', 'Hoy'),
  estaSemana('esta_semana', 'Esta semana'),
  mesActual('mes_actual', 'Mes actual'),
  personalizado('personalizado', 'Personalizado');

  const FiltroRangoFechaCitaProfesional(this.codigo, this.etiqueta);

  final String codigo;
  final String etiqueta;
}

class FiltroAvanzadoCitasProfesional {
  const FiltroAvanzadoCitasProfesional({
    this.modalidad = opcionTodasModalidades,
    this.rangoFecha = FiltroRangoFechaCitaProfesional.todos,
    this.fechaPersonalizadaInicio,
    this.fechaPersonalizadaFin,
    this.duracionMinutos,
  });

  static const String opcionTodasModalidades = 'Todas';

  static const List<String> opcionesModalidad = <String>[
    opcionTodasModalidades,
    'Presencial',
    'Virtual',
    'Híbrida',
  ];

  static const FiltroAvanzadoCitasProfesional vacio =
      FiltroAvanzadoCitasProfesional();

  final String modalidad;
  final FiltroRangoFechaCitaProfesional rangoFecha;
  final DateTime? fechaPersonalizadaInicio;
  final DateTime? fechaPersonalizadaFin;
  final int? duracionMinutos;

  bool get tieneModalidadActiva =>
      modalidad.trim().isNotEmpty && modalidad != opcionTodasModalidades;

  bool get tieneRangoFechaActivo {
    if (rangoFecha == FiltroRangoFechaCitaProfesional.todos) {
      return false;
    }
    if (rangoFecha == FiltroRangoFechaCitaProfesional.personalizado) {
      return fechaPersonalizadaInicio != null && fechaPersonalizadaFin != null;
    }
    return true;
  }

  bool get tieneDuracionActiva =>
      duracionMinutos != null && duracionMinutos! > 0;

  int get cantidadFiltrosActivos =>
      (tieneModalidadActiva ? 1 : 0) +
      (tieneRangoFechaActivo ? 1 : 0) +
      (tieneDuracionActiva ? 1 : 0);

  bool get tieneFiltrosActivos => cantidadFiltrosActivos > 0;

  String get etiquetaChipFecha {
    if (rangoFecha != FiltroRangoFechaCitaProfesional.personalizado) {
      return rangoFecha.etiqueta;
    }
    final inicio = fechaPersonalizadaInicio;
    final fin = fechaPersonalizadaFin;
    if (inicio == null || fin == null) {
      return rangoFecha.etiqueta;
    }
    const mesesCortos = <String>[
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];
    final textoInicio = '${inicio.day} ${mesesCortos[inicio.month - 1]}';
    final textoFin = '${fin.day} ${mesesCortos[fin.month - 1]}';
    if (inicio.year == fin.year &&
        inicio.month == fin.month &&
        inicio.day == fin.day) {
      return '$textoInicio ${inicio.year}';
    }
    return '$textoInicio – $textoFin';
  }

  String get etiquetaChipDuracion =>
      duracionMinutos != null ? '$duracionMinutos min' : 'Todas';

  FiltroAvanzadoCitasProfesional copiarCon({
    String? modalidad,
    FiltroRangoFechaCitaProfesional? rangoFecha,
    DateTime? fechaPersonalizadaInicio,
    DateTime? fechaPersonalizadaFin,
    bool limpiarFechasPersonalizadas = false,
    int? duracionMinutos,
    bool limpiarDuracion = false,
  }) {
    return FiltroAvanzadoCitasProfesional(
      modalidad: modalidad ?? this.modalidad,
      rangoFecha: rangoFecha ?? this.rangoFecha,
      fechaPersonalizadaInicio: limpiarFechasPersonalizadas
          ? null
          : (fechaPersonalizadaInicio ?? this.fechaPersonalizadaInicio),
      fechaPersonalizadaFin: limpiarFechasPersonalizadas
          ? null
          : (fechaPersonalizadaFin ?? this.fechaPersonalizadaFin),
      duracionMinutos: limpiarDuracion
          ? null
          : (duracionMinutos ?? this.duracionMinutos),
    );
  }
}

class CitaProfesional {
  const CitaProfesional({
    required this.idCita,
    required this.idPaciente,
    required this.idProfesional,
    required this.idDisponibilidad,
    required this.nombrePaciente,
    this.fotoPacienteUrl,
    required this.modalidadProfesional,
    required this.fecha,
    required this.horaInicio,
    required this.horaFin,
    required this.estado,
    this.estadoDisponibilidad = 'reservada',
    this.fechaSolicitud,
    this.finalizadaEn,
    this.finalizadaPor,
  });

  final String idCita;
  final String idPaciente;
  final String idProfesional;
  final String idDisponibilidad;
  final String nombrePaciente;
  final String? fotoPacienteUrl;
  final String modalidadProfesional;
  final DateTime fecha;
  final String horaInicio;
  final String horaFin;
  final String estado;
  final String estadoDisponibilidad;
  final DateTime? fechaSolicitud;
  final DateTime? finalizadaEn;
  final String? finalizadaPor;

  bool get tieneFotoPaciente =>
      fotoPacienteUrl != null && fotoPacienteUrl!.trim().isNotEmpty;

  String get fechaIso => HorarioDisponibilidad.formatearFechaIso(fecha);

  String get fechaLegible => HorarioDisponibilidad.formatearFechaLegible(fecha);

  String get horaInicioNormalizada =>
      HorarioDisponibilidad.normalizarHoraTexto(horaInicio);

  String get horaFinNormalizada =>
      HorarioDisponibilidad.normalizarHoraTexto(horaFin);

  String get rangoHorarioTexto =>
      '$horaInicioNormalizada - $horaFinNormalizada';

  /// Formato compacto de intervalo: "09:00–10:00".
  String get rangoHorarioCompacto =>
      '$horaInicioNormalizada–$horaFinNormalizada';

  int get minutosInicio =>
      HorarioDisponibilidad.convertirHoraAMinutos(horaInicio) ?? 0;

  int get minutosFin =>
      HorarioDisponibilidad.convertirHoraAMinutos(horaFin) ?? 0;

  int get duracionMinutos {
    final diferencia = minutosFin - minutosInicio;
    return diferencia > 0 ? diferencia : 0;
  }

  bool get esPendiente => estado.trim().toLowerCase() == 'pendiente';

  bool get esConfirmada => estado.trim().toLowerCase() == 'confirmada';

  bool get esRechazada => estado.trim().toLowerCase() == 'rechazada';

  bool get esCancelada => estado.trim().toLowerCase() == 'cancelada';

  bool get esFinalizada => estado.trim().toLowerCase() == 'finalizada';

  String get etiquetaEstado {
    if (esPendiente) {
      return TraduccionesPsicobloom.tr('Pendiente', 'Pending');
    }
    if (esConfirmada) {
      return TraduccionesPsicobloom.tr('Confirmada', 'Confirmed');
    }
    if (esFinalizada) {
      return 'Atención realizada';
    }
    if (esRechazada) {
      return TraduccionesPsicobloom.tr('Rechazada', 'Declined');
    }
    if (esCancelada) {
      return TraduccionesPsicobloom.tr('Cancelada', 'Cancelled');
    }
    return estado;
  }

  bool esFuturoEnEcuador({DateTime? referenciaUtc}) {
    return HorarioDisponibilidad.esIntervaloEnFuturoEcuador(
      fecha: fecha,
      horaInicio: horaInicio,
      referenciaUtc: referenciaUtc,
    );
  }

  bool estaEnCursoEnEcuador({DateTime? referenciaUtc}) {
    final ahoraEc = HorarioDisponibilidad.obtenerAhoraEnEcuador(
      referenciaUtc: referenciaUtc,
    );
    final hoyEc = DateTime(ahoraEc.year, ahoraEc.month, ahoraEc.day);
    final diaCita = DateTime(fecha.year, fecha.month, fecha.day);
    if (diaCita != hoyEc) {
      return false;
    }
    final minutosActuales = ahoraEc.hour * 60 + ahoraEc.minute;
    return minutosActuales >= minutosInicio && minutosActuales < minutosFin;
  }

  bool yaConcluyoEnEcuador({DateTime? referenciaUtc}) {
    final ahoraEc = HorarioDisponibilidad.obtenerAhoraEnEcuador(
      referenciaUtc: referenciaUtc,
    );
    final hoyEc = DateTime(ahoraEc.year, ahoraEc.month, ahoraEc.day);
    final diaCita = DateTime(fecha.year, fecha.month, fecha.day);
    if (diaCita.isBefore(hoyEc)) {
      return true;
    }
    if (diaCita.isAfter(hoyEc)) {
      return false;
    }
    final minutosActuales = ahoraEc.hour * 60 + ahoraEc.minute;
    return minutosActuales >= minutosFin;
  }

  bool puedeResponder({DateTime? referenciaUtc}) {
    return esPendiente && esFuturoEnEcuador(referenciaUtc: referenciaUtc);
  }

  /// Indica si la cita confirmada ya concluyó su horario en Ecuador y puede
  /// ofrecer la acción de confirmar atención realizada.
  bool puedeConfirmarAtencion({DateTime? referenciaUtc}) {
    return esConfirmada && yaConcluyoEnEcuador(referenciaUtc: referenciaUtc);
  }

  CitaProfesional copiarCon({
    String? estado,
    DateTime? finalizadaEn,
    String? finalizadaPor,
  }) {
    return CitaProfesional(
      idCita: idCita,
      idPaciente: idPaciente,
      idProfesional: idProfesional,
      idDisponibilidad: idDisponibilidad,
      nombrePaciente: nombrePaciente,
      fotoPacienteUrl: fotoPacienteUrl,
      modalidadProfesional: modalidadProfesional,
      fecha: fecha,
      horaInicio: horaInicio,
      horaFin: horaFin,
      estado: estado ?? this.estado,
      estadoDisponibilidad: estadoDisponibilidad,
      fechaSolicitud: fechaSolicitud,
      finalizadaEn: finalizadaEn ?? this.finalizadaEn,
      finalizadaPor: finalizadaPor ?? this.finalizadaPor,
    );
  }

  /// Determina si el profesional puede retirar esta cita de su bandeja para evitar
  /// acumulados: solo solicitudes vencidas sin confirmar, citas canceladas/rechazadas
  /// o citas confirmadas que ya concluyeron. Nunca mientras una cita este en curso
  /// ni cuando sea una cita futura activa.
  bool puedeEliminarDeBandeja({DateTime? referenciaUtc}) {
    if (esConfirmada && estaEnCursoEnEcuador(referenciaUtc: referenciaUtc)) {
      return false;
    }
    if (esPendiente) {
      return !puedeResponder(referenciaUtc: referenciaUtc);
    }
    if (esConfirmada) {
      return yaConcluyoEnEcuador(referenciaUtc: referenciaUtc);
    }
    return esCancelada || esRechazada || esFinalizada;
  }

  factory CitaProfesional.desdeMapa(Map<String, dynamic> mapa) {
    final fechaCruda = (mapa['fecha'] ?? '').toString().trim();
    final partesFecha = fechaCruda.split('-');
    DateTime fechaParseada;
    if (partesFecha.length >= 3) {
      final anio = int.tryParse(partesFecha[0]) ?? 1970;
      final mes = int.tryParse(partesFecha[1]) ?? 1;
      final dia = int.tryParse(partesFecha[2].substring(0, 2)) ?? 1;
      fechaParseada = DateTime(anio, mes, dia);
    } else {
      final intento = DateTime.tryParse(fechaCruda) ?? DateTime(1970, 1, 1);
      fechaParseada = DateTime(intento.year, intento.month, intento.day);
    }

    final fechaSolicitudCruda = (mapa['fecha_solicitud'] ?? '')
        .toString()
        .trim();
    final fechaSolicitudParseada = fechaSolicitudCruda.isNotEmpty
        ? DateTime.tryParse(fechaSolicitudCruda)
        : null;

    final finalizadaEnCruda = (mapa['finalizada_en'] ?? '').toString().trim();
    final finalizadaEnParseada = finalizadaEnCruda.isNotEmpty
        ? DateTime.tryParse(finalizadaEnCruda)
        : null;
    final finalizadaPorCruda = (mapa['finalizada_por'] ?? '').toString().trim();

    final nombre = (mapa['nombre_paciente'] ?? '').toString().trim();
    final fotoBruta =
        (mapa['foto_paciente_url'] ??
                mapa['foto_url_paciente'] ??
                mapa['foto_url'] ??
                '')
            .toString()
            .trim();
    final modalidad = (mapa['modalidad_profesional'] ?? '').toString().trim();
    final estadoDisp = (mapa['estado_disponibilidad'] ?? 'reservada')
        .toString()
        .trim()
        .toLowerCase();

    return CitaProfesional(
      idCita: (mapa['id_cita'] ?? '').toString().trim(),
      idPaciente: (mapa['id_paciente'] ?? '').toString().trim(),
      idProfesional: (mapa['id_profesional'] ?? '').toString().trim(),
      idDisponibilidad: (mapa['id_disponibilidad'] ?? '').toString().trim(),
      nombrePaciente: nombre.isNotEmpty ? nombre : 'Paciente PsicoBloom',
      fotoPacienteUrl: fotoBruta.isNotEmpty ? fotoBruta : null,
      modalidadProfesional: modalidad.isNotEmpty ? modalidad : 'Presencial',
      fecha: fechaParseada,
      horaInicio: HorarioDisponibilidad.normalizarHoraTexto(
        (mapa['hora_inicio'] ?? '').toString(),
      ),
      horaFin: HorarioDisponibilidad.normalizarHoraTexto(
        (mapa['hora_fin'] ?? '').toString(),
      ),
      estado: (mapa['estado'] ?? 'pendiente').toString().trim().toLowerCase(),
      estadoDisponibilidad: estadoDisp.isNotEmpty ? estadoDisp : 'reservada',
      fechaSolicitud: fechaSolicitudParseada,
      finalizadaEn: finalizadaEnParseada,
      finalizadaPor: finalizadaPorCruda.isNotEmpty ? finalizadaPorCruda : null,
    );
  }
}
