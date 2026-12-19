/// Preferencias de notificaciones configuradas por el usuario autenticado.
/// Los avisos criticos de seguridad y estado de cuenta siempre se conservan.
class PreferenciasNotificaciones {
  final bool pushHabilitado;
  final bool recordatoriosHabilitados;
  final bool resumenDiarioHabilitado;

  const PreferenciasNotificaciones({
    this.pushHabilitado = true,
    this.recordatoriosHabilitados = true,
    this.resumenDiarioHabilitado = true,
  });

  factory PreferenciasNotificaciones.desdeMapa(Map<String, dynamic> datos) {
    return PreferenciasNotificaciones(
      pushHabilitado: datos['push_habilitado'] as bool? ?? true,
      recordatoriosHabilitados:
          datos['recordatorios_habilitados'] as bool? ?? true,
      resumenDiarioHabilitado:
          datos['resumen_diario_habilitado'] as bool? ?? true,
    );
  }

  PreferenciasNotificaciones copiarCon({
    bool? pushHabilitado,
    bool? recordatoriosHabilitados,
    bool? resumenDiarioHabilitado,
  }) {
    return PreferenciasNotificaciones(
      pushHabilitado: pushHabilitado ?? this.pushHabilitado,
      recordatoriosHabilitados:
          recordatoriosHabilitados ?? this.recordatoriosHabilitados,
      resumenDiarioHabilitado:
          resumenDiarioHabilitado ?? this.resumenDiarioHabilitado,
    );
  }
}

/// Destino de navegacion resuelto a partir de la carga util de una notificacion push
/// o de un elemento del historial del sistema.
class DestinoNotificacionPush {
  final String ruta;
  final String? tipoEvento;
  final String? rolDestino;
  final String? idCita;
  final String? idUsuario;
  final String? idProfesional;
  final String? filtro;
  final String? fechaIso;
  final String? motivo;
  final String? accion;
  final bool mostrarQr;

  const DestinoNotificacionPush({
    required this.ruta,
    this.tipoEvento,
    this.rolDestino,
    this.idCita,
    this.idUsuario,
    this.idProfesional,
    this.filtro,
    this.fechaIso,
    this.motivo,
    this.accion,
    this.mostrarQr = false,
  });

  factory DestinoNotificacionPush.desdeMapa(Map<String, dynamic> datos) {
    String? leerTexto(String clave) {
      final valor = datos[clave];
      if (valor == null) return null;
      final limpio = valor.toString().trim();
      return limpio.isEmpty ? null : limpio;
    }

    bool leerBooleano(String clave) {
      final valor = datos[clave];
      if (valor is bool) return valor;
      if (valor is String) {
        final normalizado = valor.trim().toLowerCase();
        return normalizado == 'true' ||
            normalizado == '1' ||
            normalizado == 'si';
      }
      if (valor is num) return valor != 0;
      return false;
    }

    final tipoEvento = leerTexto('tipo_evento');
    final rutaExplicita = leerTexto('ruta');
    final rutaResuelta = rutaExplicita ?? _inferirRutaPorTipo(tipoEvento);

    return DestinoNotificacionPush(
      ruta: rutaResuelta,
      tipoEvento: tipoEvento,
      rolDestino: leerTexto('rol_destino'),
      idCita: leerTexto('id_cita'),
      idUsuario: leerTexto('id_usuario') ?? leerTexto('id_usuario_objetivo'),
      idProfesional: leerTexto('id_profesional'),
      filtro: leerTexto('filtro'),
      fechaIso: leerTexto('fecha'),
      motivo: leerTexto('motivo'),
      accion: leerTexto('accion'),
      mostrarQr: leerBooleano('mostrar_qr'),
    );
  }

  static String _inferirRutaPorTipo(String? tipoEvento) {
    switch (tipoEvento) {
      case 'nueva_solicitud_cita':
        return 'solicitudes_profesional';
      case 'cita_cancelada_paciente':
        return 'agenda_profesional';
      case 'resultado_revision_profesional':
        return 'perfil_profesional';
      case 'recordatorio_cita_24h':
      case 'recordatorio_cita_1h':
        return 'calendario_inicio_profesional';
      case 'cita_confirmada':
        return 'detalle_cita_paciente';
      case 'cita_rechazada':
        return 'mis_citas_paciente';
      case 'cita_finalizada_calificar':
        return 'calificar_atencion';
      case 'nuevo_profesional_pendiente':
        return 'admin_profesionales';
      case 'alerta_moderacion':
        return 'admin_citas_usuario';
      case 'auditoria_estado_cuenta':
        return 'admin_usuarios';
      case 'resumen_diario_admin':
        return 'admin_panel';
      case 'cambio_estado_cuenta':
        return 'estado_cuenta';
      default:
        return '';
    }
  }
}

/// Notificacion almacenada en psicobloom_interno.eventos_notificaciones_push
/// y consultada de forma segura por el usuario autenticado.
class NotificacionSistema {
  final String idEvento;
  final String tipoEvento;
  final String titulo;
  final String cuerpo;
  final Map<String, dynamic> datos;
  final bool esCritico;
  final bool leida;
  final DateTime? creadoEn;

  const NotificacionSistema({
    required this.idEvento,
    required this.tipoEvento,
    required this.titulo,
    required this.cuerpo,
    this.datos = const <String, dynamic>{},
    this.esCritico = false,
    this.leida = false,
    this.creadoEn,
  });

  DestinoNotificacionPush get destino =>
      DestinoNotificacionPush.desdeMapa({...datos, 'tipo_evento': tipoEvento});

  NotificacionSistema copiarCon({bool? leida}) {
    return NotificacionSistema(
      idEvento: idEvento,
      tipoEvento: tipoEvento,
      titulo: titulo,
      cuerpo: cuerpo,
      datos: datos,
      esCritico: esCritico,
      leida: leida ?? this.leida,
      creadoEn: creadoEn,
    );
  }

  factory NotificacionSistema.desdeMapa(Map<String, dynamic> mapa) {
    final datosCrudos = mapa['datos_json'];
    final datosNormalizados = datosCrudos is Map
        ? Map<String, dynamic>.from(datosCrudos)
        : const <String, dynamic>{};

    final fechaCruda = mapa['creado_en'];
    DateTime? fecha;
    if (fechaCruda is String && fechaCruda.trim().isNotEmpty) {
      fecha = DateTime.tryParse(fechaCruda.trim())?.toLocal();
    } else if (fechaCruda is DateTime) {
      fecha = fechaCruda.toLocal();
    }

    return NotificacionSistema(
      idEvento: (mapa['id_evento'] as String? ?? '').trim(),
      tipoEvento: (mapa['tipo_evento'] as String? ?? 'evento_general').trim(),
      titulo: (mapa['titulo'] as String? ?? 'PsicoBloom').trim(),
      cuerpo: (mapa['cuerpo'] as String? ?? '').trim(),
      datos: datosNormalizados,
      esCritico: mapa['es_critico'] as bool? ?? false,
      leida: mapa['leida'] as bool? ?? false,
      creadoEn: fecha,
    );
  }
}
