/// Reglas de validacion y constantes del modulo de soporte y reportes.
class ReglasReporteSoporte {
  const ReglasReporteSoporte._();

  static const int asuntoMinimo = 5;
  static const int asuntoMaximo = 140;
  static const int descripcionMinima = 10;
  static const int descripcionMaxima = 3000;
  static const int respuestaAdminMinima = 5;
  static const int respuestaAdminMaxima = 2000;
  static const int claveIdempotenciaMaxima = 128;
  static const int limiteBytesEvidencia = 5 * 1024 * 1024; // 5 MiB
  static const String correoSoporteRespaldo = 'adminpsicobloom@gmail.com';
  static const String bucketEvidencias = 'evidencias-soporte';
}

/// Tipos de inconveniente exactos permitidos por el backend de PsicoBloom.
enum TipoInconvenienteSoporte {
  cuenta('cuenta', 'Problemas con mi cuenta'),
  cita('cita', 'Problemas con una cita'),
  pago('pago', 'Problemas con pagos o comprobantes'),
  errorApp('error_app', 'Error de la aplicación'),
  comportamiento('comportamiento', 'Comportamiento inapropiado'),
  otro('otro', 'Otro inconveniente');

  const TipoInconvenienteSoporte(this.valor, this.etiqueta);

  final String valor;
  final String etiqueta;

  static const List<TipoInconvenienteSoporte> opciones =
      TipoInconvenienteSoporte.values;

  static TipoInconvenienteSoporte? desdeValor(String? valor) {
    final limpio = valor?.trim().toLowerCase() ?? '';
    for (final tipo in values) {
      if (tipo.valor == limpio) return tipo;
    }
    return null;
  }

  static String etiquetaVisible(String valor) {
    return desdeValor(valor)?.etiqueta ?? 'Otro inconveniente';
  }
}

/// Referencia liviana de una cita propia para vincularla opcionalmente al reporte.
class CitaOpcionalSoporte {
  const CitaOpcionalSoporte({required this.idCita, required this.etiqueta});

  final String idCita;
  final String etiqueta;
}

/// Modelo compartido para reportes de soporte (vista de usuario y administrador).
class ReporteSoporte {
  const ReporteSoporte({
    required this.idReporte,
    required this.rol,
    required this.asunto,
    required this.tipoInconveniente,
    required this.descripcion,
    this.evidenciaRuta,
    this.idCita,
    required this.estado,
    this.creadoEn,
    this.actualizadoEn,
    this.resueltoEn,
    this.respuestaAdmin,
    this.idUsuario,
    this.nombreUsuario,
    this.correoUsuario,
    this.resueltoPor,
  });

  final String idReporte;
  final String rol;
  final String asunto;
  final String tipoInconveniente;
  final String descripcion;
  final String? evidenciaRuta;
  final String? idCita;
  final String estado;
  final DateTime? creadoEn;
  final DateTime? actualizadoEn;
  final DateTime? resueltoEn;
  final String? respuestaAdmin;

  // Campos exclusivos de la vista administrativa.
  final String? idUsuario;
  final String? nombreUsuario;
  final String? correoUsuario;
  final String? resueltoPor;

  bool get esPendiente => estado == 'pendiente';
  bool get estaResuelto => estado == 'resuelto';
  bool get tieneEvidencia =>
      evidenciaRuta != null && evidenciaRuta!.trim().isNotEmpty;
  bool get tieneCitaRelacionada => idCita != null && idCita!.trim().isNotEmpty;
  bool get tieneRespuestaAdmin =>
      respuestaAdmin != null && respuestaAdmin!.trim().isNotEmpty;

  String get etiquetaTipo =>
      TipoInconvenienteSoporte.etiquetaVisible(tipoInconveniente);

  String get etiquetaEstado => estaResuelto ? 'Resuelto' : 'Pendiente';

  String get etiquetaRol {
    switch (rol.trim().toLowerCase()) {
      case 'paciente':
        return 'Paciente';
      case 'profesional':
        return 'Profesional';
      case 'administrador':
        return 'Administrador';
      default:
        return rol.trim().isNotEmpty ? rol.trim() : 'Usuario';
    }
  }

  ReporteSoporte copiarCon({
    String? evidenciaRuta,
    String? estado,
    DateTime? actualizadoEn,
    DateTime? resueltoEn,
    String? respuestaAdmin,
    String? resueltoPor,
  }) {
    return ReporteSoporte(
      idReporte: idReporte,
      rol: rol,
      asunto: asunto,
      tipoInconveniente: tipoInconveniente,
      descripcion: descripcion,
      evidenciaRuta: evidenciaRuta ?? this.evidenciaRuta,
      idCita: idCita,
      estado: estado ?? this.estado,
      creadoEn: creadoEn,
      actualizadoEn: actualizadoEn ?? this.actualizadoEn,
      resueltoEn: resueltoEn ?? this.resueltoEn,
      respuestaAdmin: respuestaAdmin ?? this.respuestaAdmin,
      idUsuario: idUsuario,
      nombreUsuario: nombreUsuario,
      correoUsuario: correoUsuario,
      resueltoPor: resueltoPor ?? this.resueltoPor,
    );
  }

  factory ReporteSoporte.desdeMapa(Map<String, dynamic> mapa) {
    String? leerTexto(String clave) {
      final valor = mapa[clave];
      if (valor == null) return null;
      final limpio = valor.toString().trim();
      return limpio.isEmpty ? null : limpio;
    }

    DateTime? parsearFecha(String clave) {
      final valor = mapa[clave];
      if (valor is String && valor.trim().isNotEmpty) {
        return DateTime.tryParse(valor.trim())?.toUtc();
      }
      if (valor is DateTime) {
        return valor.toUtc();
      }
      return null;
    }

    final estadoRaw = (leerTexto('estado') ?? 'pendiente').toLowerCase();
    final estadoNormalizado = estadoRaw == 'resuelto'
        ? 'resuelto'
        : 'pendiente';

    return ReporteSoporte(
      idReporte: leerTexto('id_reporte') ?? '',
      rol: leerTexto('rol') ?? 'paciente',
      asunto: leerTexto('asunto') ?? '',
      tipoInconveniente: leerTexto('tipo_inconveniente') ?? 'otro',
      descripcion: leerTexto('descripcion') ?? '',
      evidenciaRuta: leerTexto('evidencia_ruta'),
      idCita: leerTexto('id_cita'),
      estado: estadoNormalizado,
      creadoEn: parsearFecha('creado_en'),
      actualizadoEn: parsearFecha('actualizado_en'),
      resueltoEn: parsearFecha('resuelto_en'),
      respuestaAdmin: leerTexto('respuesta_admin'),
      idUsuario: leerTexto('id_usuario'),
      nombreUsuario: leerTexto('nombre_usuario'),
      correoUsuario: leerTexto('correo_usuario'),
      resueltoPor: leerTexto('resuelto_por'),
    );
  }
}

/// Formatea un instante UTC en hora pared de Ecuador (`America/Guayaquil`, UTC-5)
/// como `dd/MM/yyyy · HH:mm`.
String formatearFechaHoraSoporteEcuador(
  DateTime? fecha, {
  String respaldo = 'Reciente',
}) {
  if (fecha == null) return respaldo;
  final ecuador = fecha.toUtc().subtract(const Duration(hours: 5));
  final dia = ecuador.day.toString().padLeft(2, '0');
  final mes = ecuador.month.toString().padLeft(2, '0');
  final anio = ecuador.year.toString();
  final hora = ecuador.hour.toString().padLeft(2, '0');
  final minuto = ecuador.minute.toString().padLeft(2, '0');
  return '$dia/$mes/$anio · $hora:$minuto';
}

/// Formatea un instante para tarjetas compactas de soporte (`Hoy, HH:mm`, `Ayer`,
/// o `dd/MM/yyyy`) en hora de Ecuador (`America/Guayaquil`, UTC-5).
String formatearFechaCortaSoporteEcuador(
  DateTime? fecha, {
  DateTime? referenciaActual,
}) {
  if (fecha == null) return 'Reciente';
  final ahoraEc = (referenciaActual ?? DateTime.now()).toUtc().subtract(
    const Duration(hours: 5),
  );
  final hoy = DateTime.utc(ahoraEc.year, ahoraEc.month, ahoraEc.day);
  final ayer = hoy.subtract(const Duration(days: 1));
  final ec = fecha.toUtc().subtract(const Duration(hours: 5));
  final diaFecha = DateTime.utc(ec.year, ec.month, ec.day);

  final hora = ec.hour.toString().padLeft(2, '0');
  final minuto = ec.minute.toString().padLeft(2, '0');
  if (diaFecha == hoy) {
    return 'Hoy, $hora:$minuto';
  }
  if (diaFecha == ayer) {
    return 'Ayer, $hora:$minuto';
  }
  final dia = ec.day.toString().padLeft(2, '0');
  final mes = ec.month.toString().padLeft(2, '0');
  return '$dia/$mes/${ec.year}';
}
