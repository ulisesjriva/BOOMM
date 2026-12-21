import 'package:flutter/widgets.dart';

import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';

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

  /// Traduce al ingles los titulos estandar provenientes de las funciones SQL.
  String tituloLocalizado(BuildContext context) {
    final limpio = titulo.trim();
    switch (limpio.toLowerCase()) {
      case 'solicitud de cita':
        return context.tr('Solicitud de cita', 'Appointment request');
      case 'nuevo profesional registrado':
        return context.tr(
          'Nuevo profesional registrado',
          'New specialist registered',
        );
      case 'especialidad desactivada':
        return context.tr('Especialidad desactivada', 'Specialty deactivated');
      case 'especialidad activada':
        return context.tr('Especialidad activada', 'Specialty activated');
      case 'especialidad editada':
        return context.tr('Especialidad editada', 'Specialty updated');
      case 'especialidad creada':
        return context.tr('Especialidad creada', 'Specialty created');
      case 'cuenta reactivada':
        return context.tr('Cuenta reactivada', 'Account reactivated');
      case 'cuenta deshabilitada':
        return context.tr('Cuenta deshabilitada', 'Account disabled');
      case 'perfil administrador actualizado':
        return context.tr(
          'Perfil administrador actualizado',
          'Admin profile updated',
        );
      case 'corrección de datos':
      case 'correccion de datos':
        return context.tr('Corrección de datos', 'User details updated');
      case 'profesional aprobado':
        return context.tr('Profesional aprobado', 'Specialist approved');
      case 'profesional rechazado':
        return context.tr('Profesional rechazado', 'Specialist declined');
      case 'edición de profesional':
      case 'edicion de profesional':
        return context.tr(
          'Edición de profesional',
          'Specialist profile edited',
        );
      case 'ubicación de profesional actualizada':
      case 'ubicacion de profesional actualizada':
        return context.tr(
          'Ubicación de profesional actualizada',
          'Specialist location updated',
        );
      case 'auditoría administrativa':
      case 'auditoria administrativa':
        return context.tr('Auditoría administrativa', 'Administrative audit');
      default:
        return limpio;
    }
  }

  /// Traduce al ingles los patrones de detalle generados en servidor sin alterar
  /// nombres propios de pacientes, profesionales ni especialidades.
  String detalleLocalizado(BuildContext context) {
    final limpio = detalle.trim();
    if (limpio.isEmpty) return '';

    final matchCita = RegExp(
      r'^(.+?)\s+solicitó una cita con\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(limpio);
    if (matchCita != null) {
      final pac = matchCita.group(1)!.trim();
      final prof = matchCita.group(2)!.trim();
      return context.tr(
        '$pac solicitó una cita con $prof',
        '$pac requested an appointment with $prof',
      );
    }

    final matchRegistro = RegExp(
      r'^(.+?)\s+se registró como profesional$',
      caseSensitive: false,
    ).firstMatch(limpio);
    if (matchRegistro != null) {
      final prof = matchRegistro.group(1)!.trim();
      return context.tr(
        '$prof se registró como profesional',
        '$prof registered as a specialist',
      );
    }

    final matchEsp = RegExp(
      r'^Se actualizó la especialidad\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(limpio);
    if (matchEsp != null) {
      final esp = matchEsp.group(1)!.trim();
      return context.tr(
        'Se actualizó la especialidad $esp',
        'Specialty $esp was updated',
      );
    }

    final matchReact = RegExp(
      r'^Se reactivó la cuenta de\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(limpio);
    if (matchReact != null) {
      final cuenta = matchReact.group(1)!.trim();
      return context.tr(
        'Se reactivó la cuenta de $cuenta',
        'Reactivated account for $cuenta',
      );
    }

    final matchDeshab = RegExp(
      r'^Se deshabilitó la cuenta de\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(limpio);
    if (matchDeshab != null) {
      final cuenta = matchDeshab.group(1)!.trim();
      return context.tr(
        'Se deshabilitó la cuenta de $cuenta',
        'Disabled account for $cuenta',
      );
    }

    final matchAdminNombre = RegExp(
      r'^Actualizó su nombre administrativo a\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(limpio);
    if (matchAdminNombre != null) {
      final nombre = matchAdminNombre.group(1)!.trim();
      return context.tr(
        'Actualizó su nombre administrativo a $nombre',
        'Updated administrator name to $nombre',
      );
    }

    final matchCorreccion = RegExp(
      r'^Se corrigió nombre/registro de\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(limpio);
    if (matchCorreccion != null) {
      final persona = matchCorreccion.group(1)!.trim();
      return context.tr(
        'Se corrigió nombre/registro de $persona',
        'Updated name/license for $persona',
      );
    }

    return limpio;
  }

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
