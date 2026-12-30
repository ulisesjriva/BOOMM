/// Constantes de mensajes predeterminados y limites de validacion del chat.
/// Los borradores nunca se envian automaticamente: el usuario siempre decide
/// si editarlos, borrarlos o enviarlos manualmente.
class BorradoresMensajeChat {
  const BorradoresMensajeChat._();

  static const int maximoCaracteresMensaje = 2000;

  static const String trasCancelacionCita =
      'Hola, he cancelado mi cita. Quisiera comunicarme con usted para coordinar una nueva fecha.';

  static const String trasIncidenciaPago =
      'Hola, realicé la transferencia correspondiente a mi cita, pero tuve un inconveniente al adjuntar el comprobante. ¿Podría ayudarme a revisar el pago?';
}

/// Parseo seguro de fecha UTC desde mapas devueltos por las RPC de Supabase.
DateTime? _parsearFechaUtcChat(dynamic valor) {
  if (valor is String && valor.trim().isNotEmpty) {
    return DateTime.tryParse(valor.trim())?.toUtc();
  }
  if (valor is DateTime) {
    return valor.toUtc();
  }
  return null;
}

String? _leerTextoOpcionalChat(dynamic valor) {
  if (valor == null) return null;
  final limpio = valor.toString().trim();
  return limpio.isEmpty ? null : limpio;
}

int _leerEnteroChat(dynamic valor) {
  if (valor is int) return valor;
  if (valor is num) return valor.toInt();
  if (valor is String) return int.tryParse(valor.trim()) ?? 0;
  return 0;
}

/// Convierte un instante UTC a hora pared de Ecuador continental
/// (`America/Guayaquil`, UTC-5) y formatea `HH:mm` o `dd/MM · HH:mm`.
String formatearHoraMensajeEcuador(
  DateTime? fecha, {
  DateTime? referenciaActual,
}) {
  if (fecha == null) return '';
  final ecuador = fecha.toUtc().subtract(const Duration(hours: 5));
  final hora = ecuador.hour.toString().padLeft(2, '0');
  final minuto = ecuador.minute.toString().padLeft(2, '0');

  if (referenciaActual != null) {
    final ahoraEcuador = referenciaActual.toUtc().subtract(
      const Duration(hours: 5),
    );
    final mismoDia =
        ecuador.year == ahoraEcuador.year &&
        ecuador.month == ahoraEcuador.month &&
        ecuador.day == ahoraEcuador.day;
    if (!mismoDia) {
      final dia = ecuador.day.toString().padLeft(2, '0');
      final mes = ecuador.month.toString().padLeft(2, '0');
      return '$dia/$mes · $hora:$minuto';
    }
  }
  return '$hora:$minuto';
}

/// Formatea la fecha u hora del ultimo mensaje en la bandeja de conversaciones
/// usando hora de Ecuador (`America/Guayaquil`, UTC-5).
String formatearFechaListaConversacionEcuador(
  DateTime? fecha, {
  DateTime? referenciaActual,
  bool enIngles = false,
}) {
  if (fecha == null) return '';
  final ahoraEcuador = (referenciaActual ?? DateTime.now()).toUtc().subtract(
    const Duration(hours: 5),
  );
  final hoy = DateTime.utc(
    ahoraEcuador.year,
    ahoraEcuador.month,
    ahoraEcuador.day,
  );
  final ayer = hoy.subtract(const Duration(days: 1));

  final ecuador = fecha.toUtc().subtract(const Duration(hours: 5));
  final diaMensaje = DateTime.utc(ecuador.year, ecuador.month, ecuador.day);

  if (diaMensaje == hoy) {
    final hora = ecuador.hour.toString().padLeft(2, '0');
    final minuto = ecuador.minute.toString().padLeft(2, '0');
    return '$hora:$minuto';
  }
  if (diaMensaje == ayer) {
    return enIngles ? 'Yesterday' : 'Ayer';
  }
  final dia = ecuador.day.toString().padLeft(2, '0');
  final mes = ecuador.month.toString().padLeft(2, '0');
  return '$dia/$mes/${ecuador.year}';
}

/// Resumen de una conversacion entre paciente y profesional devuelto por la RPC
/// `listar_conversaciones_propias`.
class ConversacionChat {
  const ConversacionChat({
    required this.idConversacion,
    required this.idPaciente,
    required this.idProfesional,
    required this.idOtroUsuario,
    required this.nombreOtroUsuario,
    this.fotoOtroUsuario,
    this.ultimoMensaje,
    this.ultimoMensajeEn,
    this.noLeidos = 0,
    this.creadoEn,
    this.actualizadoEn,
    this.puedeEnviar = true,
  });

  final String idConversacion;
  final String idPaciente;
  final String idProfesional;
  final String idOtroUsuario;
  final String nombreOtroUsuario;
  final String? fotoOtroUsuario;
  final String? ultimoMensaje;
  final DateTime? ultimoMensajeEn;
  final int noLeidos;
  final DateTime? creadoEn;
  final DateTime? actualizadoEn;
  final bool puedeEnviar;

  bool get tieneNoLeidos => noLeidos > 0;

  ConversacionChat copiarCon({
    String? nombreOtroUsuario,
    String? fotoOtroUsuario,
    String? ultimoMensaje,
    DateTime? ultimoMensajeEn,
    int? noLeidos,
    DateTime? actualizadoEn,
    bool? puedeEnviar,
  }) {
    return ConversacionChat(
      idConversacion: idConversacion,
      idPaciente: idPaciente,
      idProfesional: idProfesional,
      idOtroUsuario: idOtroUsuario,
      nombreOtroUsuario: nombreOtroUsuario ?? this.nombreOtroUsuario,
      fotoOtroUsuario: fotoOtroUsuario ?? this.fotoOtroUsuario,
      ultimoMensaje: ultimoMensaje ?? this.ultimoMensaje,
      ultimoMensajeEn: ultimoMensajeEn ?? this.ultimoMensajeEn,
      noLeidos: noLeidos ?? this.noLeidos,
      creadoEn: creadoEn,
      actualizadoEn: actualizadoEn ?? this.actualizadoEn,
      puedeEnviar: puedeEnviar ?? this.puedeEnviar,
    );
  }

  factory ConversacionChat.desdeMapa(Map<String, dynamic> mapa) {
    final noLeidosCrudo = _leerEnteroChat(mapa['no_leidos']);
    return ConversacionChat(
      idConversacion: _leerTextoOpcionalChat(mapa['id_conversacion']) ?? '',
      idPaciente: _leerTextoOpcionalChat(mapa['id_paciente']) ?? '',
      idProfesional: _leerTextoOpcionalChat(mapa['id_profesional']) ?? '',
      idOtroUsuario: _leerTextoOpcionalChat(mapa['id_otro_usuario']) ?? '',
      nombreOtroUsuario:
          _leerTextoOpcionalChat(mapa['nombre_otro_usuario']) ??
          'Usuario PsicoBloom',
      fotoOtroUsuario: _leerTextoOpcionalChat(mapa['foto_otro_usuario']),
      ultimoMensaje: _leerTextoOpcionalChat(mapa['ultimo_mensaje']),
      ultimoMensajeEn: _parsearFechaUtcChat(mapa['ultimo_mensaje_en']),
      noLeidos: noLeidosCrudo < 0 ? 0 : noLeidosCrudo,
      creadoEn: _parsearFechaUtcChat(mapa['creado_en']),
      actualizadoEn: _parsearFechaUtcChat(mapa['actualizado_en']),
      puedeEnviar: mapa['puede_enviar'] as bool? ?? true,
    );
  }
}

/// Mensaje individual del chat devuelto por `listar_mensajes_conversacion_propia`
/// y `enviar_mensaje_propio`.
class MensajeChat {
  const MensajeChat({
    required this.idMensaje,
    required this.idConversacion,
    required this.idRemitente,
    required this.contenido,
    this.idCita,
    this.creadoEn,
    this.leidoEn,
    required this.esPropio,
  });

  final String idMensaje;
  final String idConversacion;
  final String idRemitente;
  final String contenido;
  final String? idCita;
  final DateTime? creadoEn;
  final DateTime? leidoEn;
  final bool esPropio;

  bool get estaLeido => leidoEn != null;

  MensajeChat copiarCon({DateTime? leidoEn}) {
    return MensajeChat(
      idMensaje: idMensaje,
      idConversacion: idConversacion,
      idRemitente: idRemitente,
      contenido: contenido,
      idCita: idCita,
      creadoEn: creadoEn,
      leidoEn: leidoEn ?? this.leidoEn,
      esPropio: esPropio,
    );
  }

  factory MensajeChat.desdeMapa(Map<String, dynamic> mapa) {
    return MensajeChat(
      idMensaje: _leerTextoOpcionalChat(mapa['id_mensaje']) ?? '',
      idConversacion: _leerTextoOpcionalChat(mapa['id_conversacion']) ?? '',
      idRemitente: _leerTextoOpcionalChat(mapa['id_remitente']) ?? '',
      contenido: mapa['contenido']?.toString() ?? '',
      idCita: _leerTextoOpcionalChat(mapa['id_cita']),
      creadoEn: _parsearFechaUtcChat(mapa['creado_en']),
      leidoEn: _parsearFechaUtcChat(mapa['leido_en']),
      esPropio: mapa['es_propio'] as bool? ?? false,
    );
  }
}
