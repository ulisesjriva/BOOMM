import 'package:boom/modelos/profesional.dart';

/// Evento real reciente mostrado en el panel general del administrador.
class EventoActividadAdmin {
  final String tipo;
  final String titulo;
  final String detalle;
  final DateTime? fecha;

  const EventoActividadAdmin({
    required this.tipo,
    required this.titulo,
    required this.detalle,
    this.fecha,
  });

  factory EventoActividadAdmin.desdeMapa(Map<String, dynamic> datos) {
    final fechaRaw = datos['fecha'];
    DateTime? fecha;
    if (fechaRaw is String && fechaRaw.trim().isNotEmpty) {
      fecha = DateTime.tryParse(fechaRaw.trim());
    } else if (fechaRaw is DateTime) {
      fecha = fechaRaw;
    }
    return EventoActividadAdmin(
      tipo: datos['tipo'] as String? ?? 'evento',
      titulo: datos['titulo'] as String? ?? 'Actividad',
      detalle: datos['detalle'] as String? ?? '',
      fecha: fecha,
    );
  }
}

/// Entrada de historial de auditoría administrativa para un profesional.
class EntradaAuditoriaProfesional {
  final String idAuditoria;
  final String idAdministrador;
  final String nombreAdministrador;
  final String accion;
  final String entidad;
  final String? idObjetivo;
  final String detalle;
  final DateTime creadoEn;

  const EntradaAuditoriaProfesional({
    required this.idAuditoria,
    required this.idAdministrador,
    required this.nombreAdministrador,
    required this.accion,
    required this.entidad,
    this.idObjetivo,
    required this.detalle,
    required this.creadoEn,
  });

  factory EntradaAuditoriaProfesional.desdeMapa(Map<String, dynamic> datos) {
    final creadoRaw = datos['creado_en'];
    DateTime creadoEn = DateTime.now();
    if (creadoRaw is String && creadoRaw.trim().isNotEmpty) {
      creadoEn = DateTime.tryParse(creadoRaw.trim()) ?? DateTime.now();
    } else if (creadoRaw is DateTime) {
      creadoEn = creadoRaw;
    }

    return EntradaAuditoriaProfesional(
      idAuditoria: (datos['id_auditoria'] as String? ?? '').trim(),
      idAdministrador: (datos['id_administrador'] as String? ?? '').trim(),
      nombreAdministrador: (datos['nombre_administrador'] as String? ?? '')
          .trim(),
      accion: (datos['accion'] as String? ?? '').trim(),
      entidad: (datos['entidad'] as String? ?? '').trim(),
      idObjetivo: (datos['id_objetivo'] as String?)?.trim(),
      detalle: (datos['detalle'] as String? ?? '').trim(),
      creadoEn: creadoEn,
    );
  }
}

/// Indicadores reales del panel general calculados sobre todos los registros autorizados.
class ResumenAdministracion {
  final int usuariosRegistrados;
  final int profesionalesActivosAprobados;
  final int profesionalesPendientes;
  final int citasPendientes;
  final int citasConfirmadas;
  final int citasCanceladas;
  final int citasRechazadas;
  final int citasFinalizadas;
  final List<EventoActividadAdmin> actividadReciente;

  const ResumenAdministracion({
    required this.usuariosRegistrados,
    required this.profesionalesActivosAprobados,
    required this.profesionalesPendientes,
    required this.citasPendientes,
    required this.citasConfirmadas,
    required this.citasCanceladas,
    required this.citasRechazadas,
    required this.citasFinalizadas,
    this.actividadReciente = const [],
  });

  int get totalCitas =>
      citasPendientes +
      citasConfirmadas +
      citasCanceladas +
      citasRechazadas +
      citasFinalizadas;

  factory ResumenAdministracion.desdeMapa(Map<String, dynamic> datos) {
    final actividadBruta = datos['actividad_reciente'];
    final eventos = actividadBruta is List
        ? actividadBruta
              .whereType<Map>()
              .map(
                (item) => EventoActividadAdmin.desdeMapa(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
        : const <EventoActividadAdmin>[];

    return ResumenAdministracion(
      usuariosRegistrados:
          (datos['usuarios_registrados'] as num?)?.toInt() ?? 0,
      profesionalesActivosAprobados:
          (datos['profesionales_activos_aprobados'] as num?)?.toInt() ?? 0,
      profesionalesPendientes:
          (datos['profesionales_pendientes'] as num?)?.toInt() ?? 0,
      citasPendientes: (datos['citas_pendientes'] as num?)?.toInt() ?? 0,
      citasConfirmadas: (datos['citas_confirmadas'] as num?)?.toInt() ?? 0,
      citasCanceladas: (datos['citas_canceladas'] as num?)?.toInt() ?? 0,
      citasRechazadas: (datos['citas_rechazadas'] as num?)?.toInt() ?? 0,
      citasFinalizadas: (datos['citas_finalizadas'] as num?)?.toInt() ?? 0,
      actividadReciente: eventos,
    );
  }
}

/// Usuario registrado consultado en la gestion de usuarios.
class UsuarioAdministracion {
  final String id;
  final String nombre;
  final String apellido;
  final String correo;
  final String rol;
  final bool cuentaActiva;
  final String? aprobacion;
  final String? fotoUrl;
  final String? motivoEstadoCuenta;
  final DateTime? creadoEn;
  final int totalRegistros;

  const UsuarioAdministracion({
    required this.id,
    required this.nombre,
    required this.apellido,
    required this.correo,
    required this.rol,
    required this.cuentaActiva,
    this.aprobacion,
    this.fotoUrl,
    this.motivoEstadoCuenta,
    this.creadoEn,
    this.totalRegistros = 0,
  });

  String get nombreCompleto => '${nombre.trim()} ${apellido.trim()}'.trim();

  String get rolLegible {
    switch (rol) {
      case 'profesional':
        return 'Profesional';
      case 'paciente':
        return 'Paciente';
      case 'administrador':
        return 'Administrador';
      default:
        return rol;
    }
  }

  factory UsuarioAdministracion.desdeMapa(Map<String, dynamic> datos) {
    final creadoRaw = datos['creado_en'];
    DateTime? creadoEn;
    if (creadoRaw is String && creadoRaw.trim().isNotEmpty) {
      creadoEn = DateTime.tryParse(creadoRaw.trim());
    } else if (creadoRaw is DateTime) {
      creadoEn = creadoRaw;
    }

    return UsuarioAdministracion(
      id: (datos['id'] as String? ?? '').trim(),
      nombre: (datos['nombre'] as String? ?? '').trim(),
      apellido: (datos['apellido'] as String? ?? '').trim(),
      correo: (datos['correo'] as String? ?? '').trim(),
      rol: (datos['rol'] as String? ?? 'paciente').trim(),
      cuentaActiva: datos['cuenta_activa'] as bool? ?? true,
      aprobacion: (datos['aprobacion'] as String?)?.trim(),
      fotoUrl: (datos['foto_url'] as String?)?.trim(),
      motivoEstadoCuenta: (datos['motivo_estado_cuenta'] as String?)?.trim(),
      creadoEn: creadoEn,
      totalRegistros: (datos['total_registros'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Profesional listado en la gestion administrativa con detalle completo de revision.
class ProfesionalAdministracion {
  final String idUsuario;
  final String? idProfesional;
  final String nombre;
  final String apellido;
  final String correo;
  final String aprobacion;
  final bool cuentaActiva;
  final String especialidad;
  final String? numeroRegistro;
  final String? descripcion;
  final int? aniosExperiencia;
  final String? telefonoContacto;
  final String modalidad;
  final String? direccionConsultorio;
  final String? fotoUrl;
  final String? motivoRechazo;
  final String? motivoEstadoCuenta;
  final DateTime? creadoEn;

  const ProfesionalAdministracion({
    required this.idUsuario,
    this.idProfesional,
    required this.nombre,
    required this.apellido,
    required this.correo,
    required this.aprobacion,
    required this.cuentaActiva,
    required this.especialidad,
    this.numeroRegistro,
    this.descripcion,
    this.aniosExperiencia,
    this.telefonoContacto,
    this.modalidad = 'Presencial',
    this.direccionConsultorio,
    this.fotoUrl,
    this.motivoRechazo,
    this.motivoEstadoCuenta,
    this.creadoEn,
  });

  String get nombreCompleto => '${nombre.trim()} ${apellido.trim()}'.trim();

  String get etiquetaEstado {
    if (!cuentaActiva) return 'Deshabilitado';
    switch (aprobacion) {
      case 'aprobado':
        return 'Aprobado';
      case 'rechazado':
        return 'Rechazado';
      default:
        return 'Pendiente';
    }
  }

  factory ProfesionalAdministracion.desdeMapa(Map<String, dynamic> datos) {
    final creadoRaw = datos['creado_en'];
    DateTime? creadoEn;
    if (creadoRaw is String && creadoRaw.trim().isNotEmpty) {
      creadoEn = DateTime.tryParse(creadoRaw.trim());
    } else if (creadoRaw is DateTime) {
      creadoEn = creadoRaw;
    }

    return ProfesionalAdministracion(
      idUsuario:
          (datos['id_usuario'] as String? ?? datos['id'] as String? ?? '')
              .trim(),
      idProfesional: (datos['id_profesional'] as String?)?.trim(),
      nombre: (datos['nombre'] as String? ?? '').trim(),
      apellido: (datos['apellido'] as String? ?? '').trim(),
      correo: (datos['correo'] as String? ?? '').trim(),
      aprobacion: (datos['aprobacion'] as String? ?? 'pendiente').trim(),
      cuentaActiva: datos['cuenta_activa'] as bool? ?? true,
      especialidad:
          (datos['especialidad'] as String?)?.trim().isNotEmpty == true
          ? (datos['especialidad'] as String).trim()
          : 'Psicología General',
      numeroRegistro: (datos['numero_registro'] as String?)?.trim(),
      descripcion: (datos['descripcion'] as String?)?.trim(),
      aniosExperiencia: (datos['anios_experiencia'] as num?)?.toInt(),
      telefonoContacto: (datos['telefono_contacto'] as String?)?.trim(),
      modalidad: (datos['modalidad'] as String?)?.trim().isNotEmpty == true
          ? (datos['modalidad'] as String).trim()
          : 'Presencial',
      direccionConsultorio: (datos['direccion_consultorio'] as String?)?.trim(),
      fotoUrl: (datos['foto_url'] as String?)?.trim(),
      motivoRechazo: (datos['motivo_rechazo'] as String?)?.trim(),
      motivoEstadoCuenta: (datos['motivo_estado_cuenta'] as String?)?.trim(),
      creadoEn: creadoEn,
    );
  }

  /// Crea una copia con campos modificados para formularios de edicion administrativa.
  ProfesionalAdministracion copyWith({
    String? nombre,
    String? apellido,
    String? correo,
    String? especialidad,
    String? numeroRegistro,
    String? descripcion,
    int? aniosExperiencia,
    String? telefonoContacto,
    String? modalidad,
    String? direccionConsultorio,
    String? fotoUrl,
    String? motivoEstadoCuenta,
  }) {
    return ProfesionalAdministracion(
      idUsuario: idUsuario,
      idProfesional: idProfesional,
      nombre: nombre ?? this.nombre,
      apellido: apellido ?? this.apellido,
      correo: correo ?? this.correo,
      aprobacion: aprobacion,
      cuentaActiva: cuentaActiva,
      especialidad: especialidad ?? this.especialidad,
      numeroRegistro: numeroRegistro ?? this.numeroRegistro,
      descripcion: descripcion ?? this.descripcion,
      aniosExperiencia: aniosExperiencia ?? this.aniosExperiencia,
      telefonoContacto: telefonoContacto ?? this.telefonoContacto,
      modalidad: modalidad ?? this.modalidad,
      direccionConsultorio: direccionConsultorio ?? this.direccionConsultorio,
      fotoUrl: fotoUrl ?? this.fotoUrl,
      motivoRechazo: motivoRechazo,
      motivoEstadoCuenta: motivoEstadoCuenta ?? this.motivoEstadoCuenta,
      creadoEn: creadoEn,
    );
  }
}

/// Cita supervisada por el administrador (solo lectura autorizada).
class CitaAdministracion {
  final String idCita;
  final String pacienteNombre;
  final String profesionalNombre;
  final String fecha;
  final String horaInicio;
  final String horaFin;
  final String estado;
  final DateTime? fechaSolicitud;
  final String? motivoRespuesta;
  final int totalRegistros;

  const CitaAdministracion({
    required this.idCita,
    required this.pacienteNombre,
    required this.profesionalNombre,
    required this.fecha,
    required this.horaInicio,
    required this.horaFin,
    required this.estado,
    this.fechaSolicitud,
    this.motivoRespuesta,
    this.totalRegistros = 0,
  });

  String get estadoLegible {
    switch (estado) {
      case 'pendiente':
        return 'Pendiente';
      case 'confirmada':
        return 'Confirmada';
      case 'rechazada':
        return 'Rechazada';
      case 'cancelada':
        return 'Cancelada';
      case 'finalizada':
        return 'Finalizada';
      default:
        return estado;
    }
  }

  factory CitaAdministracion.desdeMapa(Map<String, dynamic> datos) {
    final fechaSolRaw = datos['fecha_solicitud'];
    DateTime? fechaSol;
    if (fechaSolRaw is String && fechaSolRaw.trim().isNotEmpty) {
      fechaSol = DateTime.tryParse(fechaSolRaw.trim());
    } else if (fechaSolRaw is DateTime) {
      fechaSol = fechaSolRaw;
    }

    return CitaAdministracion(
      idCita: (datos['id_cita'] as String? ?? '').trim(),
      pacienteNombre: (datos['paciente_nombre'] as String? ?? '').trim(),
      profesionalNombre: (datos['profesional_nombre'] as String? ?? '').trim(),
      fecha: (datos['fecha'] ?? '').toString().trim(),
      horaInicio: (datos['hora_inicio'] as String? ?? '').trim(),
      horaFin: (datos['hora_fin'] as String? ?? '').trim(),
      estado: (datos['estado'] as String? ?? '').trim(),
      fechaSolicitud: fechaSol,
      motivoRespuesta: (datos['motivo_respuesta'] as String?)?.trim(),
      totalRegistros: (datos['total_registros'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Evento persistido en la bitacora administrativa al desactivar o reactivar una cuenta.
class RegistroEstadoCuentaAdmin {
  final String idAuditoria;
  final String idUsuarioAfectado;
  final String nombreUsuarioAfectado;
  final String correoUsuarioAfectado;
  final String entidad;
  final String accion;
  final String motivo;
  final String detalle;
  final String idAdministrador;
  final String nombreAdministrador;
  final DateTime? fechaEvento;

  const RegistroEstadoCuentaAdmin({
    required this.idAuditoria,
    required this.idUsuarioAfectado,
    required this.nombreUsuarioAfectado,
    required this.correoUsuarioAfectado,
    this.entidad = '',
    required this.accion,
    required this.motivo,
    required this.detalle,
    required this.idAdministrador,
    required this.nombreAdministrador,
    this.fechaEvento,
  });

  bool get esReactivacion => accion.trim().toLowerCase().contains('reactiv');

  factory RegistroEstadoCuentaAdmin.desdeMapa(Map<String, dynamic> datos) {
    final fechaRaw = datos['fecha_evento'] ?? datos['creado_en'];
    DateTime? fechaEvento;
    if (fechaRaw is String && fechaRaw.trim().isNotEmpty) {
      fechaEvento = DateTime.tryParse(fechaRaw.trim());
    } else if (fechaRaw is DateTime) {
      fechaEvento = fechaRaw;
    }

    final detalle = (datos['detalle'] as String? ?? '').trim();
    final motivoBruto = (datos['motivo'] as String? ?? '').trim();

    return RegistroEstadoCuentaAdmin(
      idAuditoria: (datos['id_auditoria'] as String? ?? '').trim(),
      idUsuarioAfectado:
          (datos['id_usuario_afectado'] as String? ??
                  datos['id_objetivo'] as String? ??
                  '')
              .trim(),
      nombreUsuarioAfectado:
          (datos['nombre_usuario_afectado'] as String? ?? 'Cuenta').trim(),
      correoUsuarioAfectado: (datos['correo_usuario_afectado'] as String? ?? '')
          .trim(),
      entidad: (datos['entidad'] as String? ?? '').trim(),
      accion: (datos['accion'] as String? ?? '').trim(),
      motivo: motivoBruto.isNotEmpty ? motivoBruto : detalle,
      detalle: detalle,
      idAdministrador: (datos['id_administrador'] as String? ?? '').trim(),
      nombreAdministrador:
          (datos['nombre_administrador'] as String? ?? 'Administrador').trim(),
      fechaEvento: fechaEvento,
    );
  }
}

/// Perfil propio del administrador autenticado.
class PerfilAdministradorPropio {
  final String idUsuario;
  final String nombre;
  final String apellido;
  final String correo;
  final String? fotoUrl;
  final bool cuentaActiva;

  const PerfilAdministradorPropio({
    required this.idUsuario,
    required this.nombre,
    required this.apellido,
    required this.correo,
    required this.fotoUrl,
    required this.cuentaActiva,
  });

  String get nombreCompleto {
    final unido = '${nombre.trim()} ${apellido.trim()}'.trim();
    return unido.isNotEmpty ? unido : correo;
  }

  bool get tieneFotoPersonalizada =>
      fotoUrl != null && fotoUrl!.trim().startsWith('https://');

  factory PerfilAdministradorPropio.desdeMapa(Map<String, dynamic> datos) {
    final fotoBruta = (datos['foto_url'] as String?)?.trim();
    return PerfilAdministradorPropio(
      idUsuario:
          (datos['id_usuario'] as String? ?? datos['id'] as String? ?? '')
              .trim(),
      nombre: (datos['nombre'] as String? ?? '').trim(),
      apellido: (datos['apellido'] as String? ?? '').trim(),
      correo: (datos['correo'] as String? ?? '').trim(),
      fotoUrl: fotoBruta != null && fotoBruta.isNotEmpty ? fotoBruta : null,
      cuentaActiva: datos['cuenta_activa'] as bool? ?? true,
    );
  }
}

/// Resultado de buscar una cuenta por correo exacto para asignar rol administrador.
class CuentaCandidataAdmin {
  final bool encontrado;
  final String idUsuario;
  final String nombre;
  final String apellido;
  final String correo;
  final String rol;
  final bool cuentaActiva;
  final bool correoVerificado;
  final bool esElegible;
  final String? motivoNoElegible;

  const CuentaCandidataAdmin({
    required this.encontrado,
    required this.idUsuario,
    required this.nombre,
    required this.apellido,
    required this.correo,
    required this.rol,
    required this.cuentaActiva,
    required this.correoVerificado,
    required this.esElegible,
    required this.motivoNoElegible,
  });

  String get nombreCompleto {
    final unido = '${nombre.trim()} ${apellido.trim()}'.trim();
    return unido.isNotEmpty ? unido : correo;
  }

  factory CuentaCandidataAdmin.desdeMapa(Map<String, dynamic> datos) {
    final motivoBruto = (datos['motivo_no_elegible'] as String?)?.trim();
    return CuentaCandidataAdmin(
      encontrado: datos['encontrado'] as bool? ?? false,
      idUsuario: (datos['id_usuario'] as String? ?? '').trim(),
      nombre: (datos['nombre'] as String? ?? '').trim(),
      apellido: (datos['apellido'] as String? ?? '').trim(),
      correo: (datos['correo'] as String? ?? '').trim(),
      rol: (datos['rol'] as String? ?? '').trim(),
      cuentaActiva: datos['cuenta_activa'] as bool? ?? false,
      correoVerificado: datos['correo_verificado'] as bool? ?? false,
      esElegible: datos['es_elegible'] as bool? ?? false,
      motivoNoElegible: motivoBruto != null && motivoBruto.isNotEmpty
          ? motivoBruto
          : null,
    );
  }
}

/// Resumen de un administrador listado en el panel.
class AdministradorResumen {
  final String idUsuario;
  final String nombre;
  final String apellido;
  final String correo;
  final String? fotoUrl;
  final bool cuentaActiva;
  final DateTime? creadoEn;

  const AdministradorResumen({
    required this.idUsuario,
    required this.nombre,
    required this.apellido,
    required this.correo,
    required this.fotoUrl,
    required this.cuentaActiva,
    required this.creadoEn,
  });

  String get nombreCompleto {
    final unido = '${nombre.trim()} ${apellido.trim()}'.trim();
    return unido.isNotEmpty ? unido : correo;
  }

  factory AdministradorResumen.desdeMapa(Map<String, dynamic> datos) {
    final fotoBruta = (datos['foto_url'] as String?)?.trim();
    final creadoBruto = datos['creado_en'];
    DateTime? creadoEn;
    if (creadoBruto is String && creadoBruto.trim().isNotEmpty) {
      creadoEn = DateTime.tryParse(creadoBruto.trim());
    } else if (creadoBruto is DateTime) {
      creadoEn = creadoBruto;
    }
    return AdministradorResumen(
      idUsuario: (datos['id_usuario'] as String? ?? '').trim(),
      nombre: (datos['nombre'] as String? ?? '').trim(),
      apellido: (datos['apellido'] as String? ?? '').trim(),
      correo: (datos['correo'] as String? ?? '').trim(),
      fotoUrl: fotoBruta != null && fotoBruta.isNotEmpty ? fotoBruta : null,
      cuentaActiva: datos['cuenta_activa'] as bool? ?? true,
      creadoEn: creadoEn,
    );
  }
}

/// Solicitud dentro de "Validacion automatica" / "Acciones automaticas".
class SolicitudValidacionDemo {
  final String id;
  final String numeroIdentificacion;
  final String nombreCompleto;
  final String numeroRegistro;
  final String titulo;
  final String estado;
  final String? estadoOriginal;
  final bool decisionManualAplicada;
  final String? motivoManual;
  final DateTime? corregidaEn;
  final String nombreAdminCorrector;
  final bool esAutomatica;
  final String? motivoResultado;
  final DateTime? evaluadaEn;
  final bool? coincideIdentificacion;
  final bool? coincideNombre;
  final bool? coincideRegistro;
  final bool? coincideTitulo;

  const SolicitudValidacionDemo({
    required this.id,
    required this.numeroIdentificacion,
    required this.nombreCompleto,
    required this.numeroRegistro,
    required this.titulo,
    required this.estado,
    this.estadoOriginal,
    this.decisionManualAplicada = false,
    this.motivoManual,
    this.corregidaEn,
    this.nombreAdminCorrector = '',
    required this.esAutomatica,
    required this.motivoResultado,
    required this.evaluadaEn,
    required this.coincideIdentificacion,
    required this.coincideNombre,
    required this.coincideRegistro,
    required this.coincideTitulo,
  });

  factory SolicitudValidacionDemo.desdeMapa(Map<String, dynamic> datos) {
    final motivoBruto = (datos['motivo_resultado'] as String?)?.trim();
    final motivosLista = datos['motivos_revision'] is List
        ? (datos['motivos_revision'] as List)
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .join(' ')
        : '';
    final evalBruto = datos['evaluada_en'];
    DateTime? evaluadaEn;
    if (evalBruto is String && evalBruto.trim().isNotEmpty) {
      evaluadaEn = DateTime.tryParse(evalBruto.trim());
    } else if (evalBruto is DateTime) {
      evaluadaEn = evalBruto;
    }
    final corrBruto = datos['corregida_en'];
    DateTime? corregidaEn;
    if (corrBruto is String && corrBruto.trim().isNotEmpty) {
      corregidaEn = DateTime.tryParse(corrBruto.trim());
    } else if (corrBruto is DateTime) {
      corregidaEn = corrBruto;
    }
    final estado = (datos['estado'] as String? ?? '').trim();
    final estadoOriginalBruto = (datos['estado_original'] as String?)?.trim();
    final motivoManualBruto = (datos['motivo_manual'] as String?)?.trim();

    return SolicitudValidacionDemo(
      id: (datos['id_solicitud'] as String? ?? datos['id'] as String? ?? '')
          .trim(),
      numeroIdentificacion:
          (datos['identificacion'] as String? ??
                  datos['numero_identificacion'] as String? ??
                  '')
              .trim(),
      nombreCompleto: (datos['nombre_completo'] as String? ?? '').trim(),
      numeroRegistro: (datos['numero_registro'] as String? ?? '').trim(),
      titulo: (datos['titulo'] as String? ?? '').trim(),
      estado: estado,
      estadoOriginal:
          estadoOriginalBruto != null && estadoOriginalBruto.isNotEmpty
          ? estadoOriginalBruto
          : null,
      decisionManualAplicada:
          datos['decision_manual_aplicada'] as bool? ?? false,
      motivoManual: motivoManualBruto != null && motivoManualBruto.isNotEmpty
          ? motivoManualBruto
          : null,
      corregidaEn: corregidaEn,
      nombreAdminCorrector: (datos['nombre_admin_corrector'] as String? ?? '')
          .trim(),
      esAutomatica:
          datos['es_automatica'] as bool? ??
          (evaluadaEn != null || estado != 'pendiente'),
      motivoResultado: motivoBruto != null && motivoBruto.isNotEmpty
          ? motivoBruto
          : (motivosLista.isNotEmpty ? motivosLista : null),
      evaluadaEn: evaluadaEn,
      coincideIdentificacion: datos['coincide_identificacion'] as bool?,
      coincideNombre: datos['coincide_nombre'] as bool?,
      coincideRegistro: datos['coincide_registro'] as bool?,
      coincideTitulo: datos['coincide_titulo'] as bool?,
    );
  }
}

/// Estado completo de la seccion "Validacion automatica — Demostracion".
class EstadoValidacionDemo {
  final bool autoAprobacionActiva;
  final DateTime? actualizadoEn;
  final List<SolicitudValidacionDemo> solicitudes;

  const EstadoValidacionDemo({
    required this.autoAprobacionActiva,
    required this.actualizadoEn,
    required this.solicitudes,
  });

  factory EstadoValidacionDemo.desdeMapa(Map<String, dynamic> datos) {
    final actBruto = datos['actualizado_en'];
    DateTime? actualizadoEn;
    if (actBruto is String && actBruto.trim().isNotEmpty) {
      actualizadoEn = DateTime.tryParse(actBruto.trim());
    } else if (actBruto is DateTime) {
      actualizadoEn = actBruto;
    }
    final listaBruta = datos['solicitudes'];
    final solicitudes = listaBruta is List
        ? listaBruta
              .whereType<Map>()
              .map(
                (m) => SolicitudValidacionDemo.desdeMapa(
                  Map<String, dynamic>.from(m),
                ),
              )
              .toList()
        : const <SolicitudValidacionDemo>[];
    return EstadoValidacionDemo(
      autoAprobacionActiva: datos['auto_aprobacion_activa'] as bool? ?? false,
      actualizadoEn: actualizadoEn,
      solicitudes: List.unmodifiable(solicitudes),
    );
  }
}

/// Periodo de consulta para el historial de acciones administrativas.
enum PeriodoHistorialAdmin {
  hoy,
  ultimos7Dias,
  ultimos30Dias,
  todasLasFechas,
  personalizado,
}

/// Categoria funcional de auditoria administrativa.
enum CategoriaHistorialAdmin {
  todas,
  profesionales,
  pacientes,
  administradores,
  demostracion,
}

extension CategoriaHistorialAdminExt on CategoriaHistorialAdmin {
  String get valorRpc {
    switch (this) {
      case CategoriaHistorialAdmin.todas:
        return 'todas';
      case CategoriaHistorialAdmin.profesionales:
        return 'profesionales';
      case CategoriaHistorialAdmin.pacientes:
        return 'pacientes';
      case CategoriaHistorialAdmin.administradores:
        return 'administradores';
      case CategoriaHistorialAdmin.demostracion:
        return 'demostracion';
    }
  }
}

/// Datos autorizados para que el administrador previsualice un perfil profesional
/// sin importar si esta aprobado, pendiente, rechazado o inactivo.
class VistaPreviaProfesionalAdmin {
  final String idUsuario;
  final String idProfesional;
  final String nombre;
  final String apellido;
  final String aprobacion;
  final bool cuentaActiva;
  final String especialidad;
  final String? descripcion;
  final int? aniosExperiencia;
  final String modalidad;
  final String? direccionConsultorio;
  final double? latitud;
  final double? longitud;
  final String? fotoUrl;
  final double? calificacionPromedio;
  final int cantidadCalificaciones;

  const VistaPreviaProfesionalAdmin({
    required this.idUsuario,
    required this.idProfesional,
    required this.nombre,
    required this.apellido,
    required this.aprobacion,
    required this.cuentaActiva,
    required this.especialidad,
    this.descripcion,
    this.aniosExperiencia,
    required this.modalidad,
    this.direccionConsultorio,
    this.latitud,
    this.longitud,
    this.fotoUrl,
    this.calificacionPromedio,
    this.cantidadCalificaciones = 0,
  });

  bool get esVisibleParaPacientes =>
      cuentaActiva && aprobacion.trim().toLowerCase() == 'aprobado';

  factory VistaPreviaProfesionalAdmin.desdeMapa(Map<String, dynamic> datos) {
    final idUsuario = (datos['id_usuario'] as String? ?? '').trim();
    final idProfesional = (datos['id_profesional'] as String? ?? '').trim();
    final latRaw = datos['latitud'];
    final lngRaw = datos['longitud'];
    final califRaw = datos['calificacion_promedio'];
    final cantRaw = datos['cantidad_calificaciones'];

    return VistaPreviaProfesionalAdmin(
      idUsuario: idUsuario,
      idProfesional: idProfesional.isNotEmpty ? idProfesional : idUsuario,
      nombre: (datos['nombre'] as String? ?? '').trim(),
      apellido: (datos['apellido'] as String? ?? '').trim(),
      aprobacion: (datos['aprobacion'] as String? ?? 'pendiente').trim(),
      cuentaActiva: datos['cuenta_activa'] as bool? ?? true,
      especialidad: (datos['especialidad'] as String? ?? 'Psicología General')
          .trim(),
      descripcion: (datos['descripcion'] as String?)?.trim(),
      aniosExperiencia: (datos['anios_experiencia'] as num?)?.toInt(),
      modalidad: (datos['modalidad'] as String? ?? 'Presencial').trim(),
      direccionConsultorio: (datos['direccion_consultorio'] as String?)?.trim(),
      latitud: latRaw is num ? latRaw.toDouble() : null,
      longitud: lngRaw is num ? lngRaw.toDouble() : null,
      fotoUrl: (datos['foto_url'] as String?)?.trim(),
      calificacionPromedio: califRaw is num ? califRaw.toDouble() : null,
      cantidadCalificaciones: cantRaw is num ? cantRaw.toInt() : 0,
    );
  }

  Profesional aProfesionalPublico() {
    return Profesional.desdeMapa({
      'id': idUsuario,
      'id_profesional': idProfesional,
      'nombre': nombre,
      'apellido': apellido,
      'especialidad': especialidad,
      'descripcion': descripcion,
      'anios_experiencia': aniosExperiencia,
      'foto_url': fotoUrl,
      'modalidad': modalidad,
      'direccion_consultorio': direccionConsultorio,
      'latitud': latitud,
      'longitud': longitud,
      'calificacion_promedio': calificacionPromedio,
      'cantidad_calificaciones': cantidadCalificaciones,
      'esta_disponible': esVisibleParaPacientes,
      'es_destacado': false,
    });
  }
}
