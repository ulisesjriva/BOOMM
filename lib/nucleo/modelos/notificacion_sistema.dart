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
  final String? estadoAdelanto;
  final String? idConversacion;
  final String? idMensaje;
  final String? idReporte;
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
    this.estadoAdelanto,
    this.idConversacion,
    this.idMensaje,
    this.idReporte,
    this.mostrarQr = false,
  });

  bool get esEventoAdelanto =>
      (tipoEvento ?? '').startsWith('adelanto_') ||
      (estadoAdelanto ?? '').isNotEmpty ||
      ruta == 'detalle_adelanto_cita';

  bool get esDestinoChat =>
      ruta.trim().toLowerCase() == 'chat' ||
      ruta.trim().toLowerCase() == 'mensaje' ||
      tipoEvento?.trim().toLowerCase() == 'nuevo_mensaje';

  bool get esDestinoSoporteAdmin =>
      ruta.trim().toLowerCase() == 'reportes_admin' ||
      tipoEvento?.trim().toLowerCase() == 'soporte_nuevo_reporte';

  bool get esDestinoSoporteUsuario =>
      ruta.trim().toLowerCase() == 'soporte_usuario' ||
      tipoEvento?.trim().toLowerCase() == 'soporte_reporte_resuelto';

  bool get esDestinoSoporte => esDestinoSoporteAdmin || esDestinoSoporteUsuario;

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
      estadoAdelanto: leerTexto('estado_adelanto'),
      idConversacion: leerTexto('id_conversacion'),
      idMensaje: leerTexto('id_mensaje'),
      idReporte: leerTexto('id_reporte'),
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
      case 'adelanto_pendiente':
      case 'adelanto_comprobante_en_revision':
      case 'adelanto_verificado':
      case 'adelanto_observado':
      case 'adelanto_vencido':
      case 'adelanto_incidencia':
        return 'detalle_cita_paciente';
      case 'cita_rechazada':
      case 'cita_cancelada':
      case 'cita_cancelada_profesional':
        return 'mis_citas_paciente';
      case 'cita_finalizada_calificar':
        return 'calificar_atencion';
      case 'nuevo_mensaje':
        return 'chat';
      case 'soporte_nuevo_reporte':
        return 'reportes_admin';
      case 'soporte_reporte_resuelto':
        return 'soporte_usuario';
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
  final DateTime? ocultaEn;
  final String categoria;
  final String tituloCorto;
  final String detalleCompleto;
  final String? citaId;

  const NotificacionSistema({
    required this.idEvento,
    required this.tipoEvento,
    required this.titulo,
    required this.cuerpo,
    this.datos = const <String, dynamic>{},
    this.esCritico = false,
    this.leida = false,
    this.creadoEn,
    this.ocultaEn,
    String? categoria,
    String? tituloCorto,
    String? detalleCompleto,
    this.citaId,
  }) : categoria = categoria ?? 'general',
       tituloCorto = tituloCorto ?? titulo,
       detalleCompleto = detalleCompleto ?? cuerpo;

  bool get estaOculta => ocultaEn != null;

  bool get tieneDetalleExpandible =>
      detalleCompleto.trim().isNotEmpty &&
      detalleCompleto.trim() != cuerpo.trim();

  DestinoNotificacionPush get destino {
    final idCitaEnDatos = datos['id_cita']?.toString().trim();
    final tieneIdEnDatos = idCitaEnDatos != null && idCitaEnDatos.isNotEmpty;
    return DestinoNotificacionPush.desdeMapa({
      ...datos,
      'tipo_evento': tipoEvento,
      if (!tieneIdEnDatos && citaId != null && citaId!.trim().isNotEmpty)
        'id_cita': citaId!.trim(),
    });
  }

  NotificacionSistema copiarCon({
    bool? leida,
    DateTime? ocultaEn,
    bool limpiarOcultaEn = false,
  }) {
    return NotificacionSistema(
      idEvento: idEvento,
      tipoEvento: tipoEvento,
      titulo: titulo,
      cuerpo: cuerpo,
      datos: datos,
      esCritico: esCritico,
      leida: leida ?? this.leida,
      creadoEn: creadoEn,
      ocultaEn: limpiarOcultaEn ? null : (ocultaEn ?? this.ocultaEn),
      categoria: categoria,
      tituloCorto: tituloCorto,
      detalleCompleto: detalleCompleto,
      citaId: citaId,
    );
  }

  factory NotificacionSistema.desdeMapa(Map<String, dynamic> mapa) {
    final datosCrudos = mapa['datos_json'];
    final datosNormalizados = datosCrudos is Map
        ? Map<String, dynamic>.from(datosCrudos)
        : const <String, dynamic>{};

    DateTime? parsearFechaUtc(dynamic valor) {
      if (valor is String && valor.trim().isNotEmpty) {
        return DateTime.tryParse(valor.trim())?.toUtc();
      }
      if (valor is DateTime) {
        return valor.toUtc();
      }
      return null;
    }

    String? leerTextoOpcional(dynamic valor) {
      if (valor == null) return null;
      final limpio = valor.toString().trim();
      return limpio.isEmpty ? null : limpio;
    }

    final tipoEvento =
        leerTextoOpcional(mapa['tipo_evento']) ?? 'evento_general';
    final titulo = leerTextoOpcional(mapa['titulo']) ?? 'PsicoBloom';
    final cuerpo = leerTextoOpcional(mapa['cuerpo']) ?? '';
    final categoriaCruda = leerTextoOpcional(mapa['categoria'])?.toLowerCase();
    final categoria = categoriaCruda ?? _inferirCategoriaPorTipo(tipoEvento);
    final tituloCorto = leerTextoOpcional(mapa['titulo_corto']) ?? titulo;
    final detalleCompleto =
        leerTextoOpcional(mapa['detalle_completo']) ?? cuerpo;
    final citaId =
        leerTextoOpcional(mapa['cita_id']) ??
        leerTextoOpcional(datosNormalizados['id_cita']);

    return NotificacionSistema(
      idEvento: leerTextoOpcional(mapa['id_evento']) ?? '',
      tipoEvento: tipoEvento,
      titulo: titulo,
      cuerpo: cuerpo,
      datos: datosNormalizados,
      esCritico: mapa['es_critico'] as bool? ?? false,
      leida: mapa['leida'] as bool? ?? false,
      creadoEn: parsearFechaUtc(mapa['creado_en']),
      ocultaEn: parsearFechaUtc(mapa['oculta_at']),
      categoria: categoria,
      tituloCorto: tituloCorto,
      detalleCompleto: detalleCompleto,
      citaId: citaId,
    );
  }

  static String _inferirCategoriaPorTipo(String tipoEvento) {
    final normalizado = tipoEvento.trim().toLowerCase();
    if (normalizado.startsWith('adelanto_')) {
      return 'adelanto';
    }
    if (normalizado == 'cita_finalizada_calificar') {
      return 'calificar';
    }
    if (normalizado == 'cita_confirmada') {
      return 'confirmada';
    }
    if (normalizado.contains('recordatorio')) {
      return 'recordatorio';
    }
    if (normalizado.contains('cancel') || normalizado.contains('rechaz')) {
      return 'cancelada';
    }
    if (normalizado.contains('soporte')) {
      return 'soporte';
    }
    if (normalizado == 'nuevo_mensaje' ||
        normalizado.contains('mensaje') ||
        normalizado.contains('chat')) {
      return 'mensaje';
    }
    return 'general';
  }
}
