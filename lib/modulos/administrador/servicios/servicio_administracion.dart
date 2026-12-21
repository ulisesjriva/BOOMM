import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/especialidad.dart';
import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/nucleo/utilidades/traductor_errores_supabase.dart';

class ErrorAdministracion implements Exception {
  final String mensaje;
  const ErrorAdministracion(this.mensaje);

  @override
  String toString() => mensaje;
}

typedef EjecutorRpcAdministracion = Future<dynamic> Function(
  String nombreFuncion, {
  Map<String, dynamic>? parametros,
});

/// Representa un profesional con solicitud de aprobacion pendiente.
/// Distingue explicitamente `idUsuario` (`public."Usuarios".id_usuario`, usado
/// por `perfiles_compat` y `aprobar_profesional`) de `idProfesional`
/// (`public."Profesionales".id_profesional`).
class ProfesionalPendienteRevision {
  final String id;
  final String? idProfesional;
  final String nombre;
  final String apellido;
  final String correo;
  final String? especialidad;
  final String? numeroRegistro;
  final DateTime? creadoEn;

  const ProfesionalPendienteRevision({
    required this.id,
    this.idProfesional,
    required this.nombre,
    required this.apellido,
    required this.correo,
    this.especialidad,
    this.numeroRegistro,
    this.creadoEn,
  });

  /// Identificador de usuario en `public."Usuarios".id_usuario` / `perfiles_compat.id`.
  String get idUsuario => id;

  String get nombreCompleto => '${nombre.trim()} ${apellido.trim()}'.trim();

  factory ProfesionalPendienteRevision.desdeMapa(Map<String, dynamic> datos) {
    final idUsuarioExtraido =
        (datos['id'] as String?)?.trim() ??
        (datos['id_usuario'] as String?)?.trim() ??
        '';
    final idProfesionalExtraido = (datos['id_profesional'] as String?)?.trim();
    final creadoEnBruto = datos['creado_en'];
    DateTime? fechaCreacion;
    if (creadoEnBruto is String && creadoEnBruto.trim().isNotEmpty) {
      fechaCreacion = DateTime.tryParse(creadoEnBruto.trim());
    } else if (creadoEnBruto is DateTime) {
      fechaCreacion = creadoEnBruto;
    }

    return ProfesionalPendienteRevision(
      id: idUsuarioExtraido.isNotEmpty
          ? idUsuarioExtraido
          : (idProfesionalExtraido ?? ''),
      idProfesional: idProfesionalExtraido,
      nombre: datos['nombre'] as String? ?? datos['nombres'] as String? ?? '',
      apellido:
          datos['apellido'] as String? ?? datos['apellidos'] as String? ?? '',
      correo: datos['correo'] as String? ?? '',
      especialidad: datos['especialidad'] as String?,
      numeroRegistro: datos['numero_registro'] as String?,
      creadoEn: fechaCreacion,
    );
  }
}

/// Servicio para las funciones administrativas en Supabase.
/// Todas las RPC validan en el servidor que el usuario tenga rol `administrador` activo.
class ServicioAdministracion {
  final EjecutorRpcAdministracion? ejecutorRpc;

  const ServicioAdministracion({this.ejecutorRpc});

  SupabaseClient get _cliente {
    if (!ConfiguracionSupabase.estaConfigurado) {
      throw const ErrorAdministracion(
        'Falta la configuración de Supabase. Ejecuta la aplicación con la URL y la clave pública.',
      );
    }
    return Supabase.instance.client;
  }

  Future<dynamic> _invocarRpc(
    String nombreFuncion, {
    Map<String, dynamic>? parametros,
  }) {
    if (ejecutorRpc != null) {
      return ejecutorRpc!(nombreFuncion, parametros: parametros);
    }
    return _cliente.rpc(nombreFuncion, params: parametros);
  }

  Future<ResumenAdministracion> obtenerResumenGeneral() async {
    final respuesta = await _invocarRpc('resumen_administracion');
    if (respuesta is Map) {
      return ResumenAdministracion.desdeMapa(
        Map<String, dynamic>.from(respuesta),
      );
    }
    throw const ErrorAdministracion(
      'No se pudo interpretar el resumen administrativo del servidor.',
    );
  }

  Future<List<UsuarioAdministracion>> listarUsuarios({
    String busqueda = '',
    String rol = 'todos',
    int pagina = 0,
    int tamano = 20,
  }) async {
    final respuesta = await _invocarRpc(
      'listar_usuarios_administracion',
      parametros: {
        'p_busqueda': busqueda.trim().isEmpty ? null : busqueda.trim(),
        'p_rol': rol,
        'p_pagina': pagina,
        'p_tamano': tamano,
      },
    );
    if (respuesta is! List) return const [];
    return respuesta
        .whereType<Map>()
        .map(
          (fila) =>
              UsuarioAdministracion.desdeMapa(Map<String, dynamic>.from(fila)),
        )
        .toList();
  }

  Future<List<ProfesionalAdministracion>> listarProfesionales({
    String estado = 'todos',
  }) async {
    final respuesta = await _invocarRpc(
      'listar_profesionales_administracion',
      parametros: {'p_estado': estado},
    );
    if (respuesta is! List) return const [];
    return respuesta
        .whereType<Map>()
        .map(
          (fila) => ProfesionalAdministracion.desdeMapa(
            Map<String, dynamic>.from(fila),
          ),
        )
        .toList();
  }

  Future<List<ProfesionalPendienteRevision>>
  listarProfesionalesPendientes() async {
    final respuesta = await _invocarRpc('listar_profesionales_pendientes');
    if (respuesta is! List) return const [];
    return respuesta
        .whereType<Map>()
        .map(
          (fila) => ProfesionalPendienteRevision.desdeMapa(
            Map<String, dynamic>.from(fila),
          ),
        )
        .toList();
  }

  Future<void> revisarProfesional({
    required String profesionalId,
    required bool aprobar,
    String? motivo,
  }) async {
    final idLimpio = profesionalId.trim();
    if (idLimpio.isEmpty) {
      throw const ErrorAdministracion(
        'No se identificó la solicitud profesional a revisar.',
      );
    }
    if (!aprobar && (motivo == null || motivo.trim().length < 5)) {
      throw const ErrorAdministracion(
        'Indica un motivo de rechazo de al menos 5 caracteres.',
      );
    }
    await _invocarRpc(
      'aprobar_profesional',
      parametros: {
        'p_profesional_id': idLimpio,
        'p_decision': aprobar ? 'aprobado' : 'rechazado',
        'p_motivo': motivo?.trim(),
      },
    );
  }

  /// Activa o desactiva una cuenta mediante la RPC autorizada.
  /// Nunca aprueba automaticamente un perfil profesional al reactivarlo.
  Future<void> cambiarEstadoCuenta({
    required String usuarioId,
    required bool activo,
    required String motivo,
  }) async {
    final idLimpio = usuarioId.trim();
    if (idLimpio.isEmpty) {
      throw const ErrorAdministracion(
        'Indica el usuario cuyo estado deseas actualizar.',
      );
    }
    final motivoLimpio = motivo.trim();
    if (motivoLimpio.length < 5) {
      throw const ErrorAdministracion(
        'Indica un motivo de al menos 5 caracteres para cambiar el estado de la cuenta.',
      );
    }
    if (motivoLimpio.length > 500) {
      throw const ErrorAdministracion(
        'El motivo administrativo no puede superar los 500 caracteres.',
      );
    }
    await _invocarRpc(
      'cambiar_estado_cuenta',
      parametros: {
        'p_usuario_id': idLimpio,
        'p_activo': activo,
        'p_motivo': motivoLimpio,
      },
    );
  }

  /// Consulta el historial de activaciones y desactivaciones registrado en
  /// la bitacora administrativa del servidor (solo administradores activos).
  Future<List<RegistroEstadoCuentaAdmin>> listarHistorialEstadoCuenta({
    String? usuarioId,
    int limite = 50,
  }) async {
    final idLimpio = usuarioId?.trim();
    final respuesta = await _invocarRpc(
      'listar_historial_estado_cuenta_administracion',
      parametros: {
        'p_usuario_id': (idLimpio == null || idLimpio.isEmpty)
            ? null
            : idLimpio,
        'p_limite': limite.clamp(1, 200),
      },
    );
    if (respuesta is! List) return const [];
    return respuesta
        .whereType<Map>()
        .map(
          (fila) => RegistroEstadoCuentaAdmin.desdeMapa(
            Map<String, dynamic>.from(fila),
          ),
        )
        .toList();
  }

  /// Consulta el historial general de acciones administrativas del sistema.
  Future<List<RegistroEstadoCuentaAdmin>> listarAccionesAdministrativas({
    int limite = 100,
  }) async {
    final respuesta = await _invocarRpc(
      'listar_acciones_administrativas_admin',
      parametros: {'p_limite': limite.clamp(1, 200)},
    );
    if (respuesta is! List) return const [];
    return respuesta
        .whereType<Map>()
        .map(
          (fila) => RegistroEstadoCuentaAdmin.desdeMapa(
            Map<String, dynamic>.from(fila),
          ),
        )
        .toList();
  }

  /// Consulta paginada por cursor compuesto del historial de acciones administrativas.
  Future<List<RegistroEstadoCuentaAdmin>>
  listarAccionesAdministrativasPaginado({
    String? busqueda,
    CategoriaHistorialAdmin categoria = CategoriaHistorialAdmin.todas,
    DateTime? desdeUtc,
    DateTime? hastaExclusivaUtc,
    DateTime? cursorFecha,
    String? cursorId,
    int limite = 20,
  }) async {
    final busquedaLimpia = busqueda?.trim();
    final cursorIdLimpio = cursorId?.trim();
    final respuesta = await _invocarRpc(
      'listar_acciones_administrativas_paginado_admin',
      parametros: {
        'p_busqueda': (busquedaLimpia == null || busquedaLimpia.isEmpty)
            ? null
            : busquedaLimpia,
        'p_categoria': categoria.valorRpc,
        'p_desde': desdeUtc?.toUtc().toIso8601String(),
        'p_hasta_exclusiva': hastaExclusivaUtc?.toUtc().toIso8601String(),
        'p_cursor_fecha': cursorFecha?.toUtc().toIso8601String(),
        'p_cursor_id': (cursorIdLimpio == null || cursorIdLimpio.isEmpty)
            ? null
            : cursorIdLimpio,
        'p_limite': limite.clamp(1, 100),
      },
    );
    if (respuesta is! List) return const [];
    return respuesta
        .whereType<Map>()
        .map(
          (fila) => RegistroEstadoCuentaAdmin.desdeMapa(
            Map<String, dynamic>.from(fila),
          ),
        )
        .toList();
  }

  Future<List<Especialidad>> listarEspecialidades() async {
    final respuesta = await _invocarRpc('listar_especialidades_administracion');
    if (respuesta is! List) return const [];
    return respuesta
        .whereType<Map>()
        .map((fila) => Especialidad.desdeMapa(Map<String, dynamic>.from(fila)))
        .toList();
  }

  Future<void> guardarEspecialidad({
    String? idEspecialidad,
    required String nombre,
    String? descripcion,
  }) async {
    final nombreNormalizado = nombre.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (nombreNormalizado.length < 3) {
      throw const ErrorAdministracion(
        'El nombre de la especialidad debe tener al menos 3 caracteres.',
      );
    }
    await _invocarRpc(
      'guardar_especialidad_administracion',
      parametros: {
        'p_id_especialidad': idEspecialidad,
        'p_nombre': nombreNormalizado,
        'p_descripcion': descripcion?.trim(),
      },
    );
  }

  Future<void> cambiarEstadoEspecialidad({
    required String idEspecialidad,
    required bool activa,
  }) async {
    if (idEspecialidad.trim().isEmpty) {
      throw const ErrorAdministracion('Especialidad no válida.');
    }
    await _invocarRpc(
      'cambiar_estado_especialidad_administracion',
      parametros: {
        'p_id_especialidad': idEspecialidad.trim(),
        'p_activa': activa,
      },
    );
  }

  Future<List<CitaAdministracion>> listarCitas({
    String estado = 'todas',
    String? fechaDesde,
    String? fechaHasta,
    int pagina = 0,
    int tamano = 25,
  }) async {
    final respuesta = await _invocarRpc(
      'listar_citas_administracion',
      parametros: {
        'p_estado': estado,
        'p_fecha_desde': fechaDesde,
        'p_fecha_hasta': fechaHasta,
        'p_pagina': pagina,
        'p_tamano': tamano,
      },
    );
    if (respuesta is! List) return const [];
    return respuesta
        .whereType<Map>()
        .map(
          (fila) =>
              CitaAdministracion.desdeMapa(Map<String, dynamic>.from(fila)),
        )
        .toList();
  }

  Future<void> corregirDatosUsuario({
    required String usuarioId,
    required String nombre,
    required String apellido,
    String? numeroRegistro,
  }) async {
    if (usuarioId.trim().isEmpty) {
      throw const ErrorAdministracion('Selecciona un usuario válido.');
    }
    if (nombre.trim().length < 2 || apellido.trim().length < 2) {
      throw const ErrorAdministracion(
        'Nombre y apellido deben tener al menos 2 caracteres.',
      );
    }
    await _invocarRpc(
      'corregir_datos_usuario_administracion',
      parametros: {
        'p_usuario_id': usuarioId.trim(),
        'p_nombre': nombre.trim(),
        'p_apellido': apellido.trim(),
        'p_numero_registro': numeroRegistro?.trim(),
      },
    );
  }

  /// Edita los campos de un profesional desde administración usando la RPC consolidada.
  Future<void> editarProfesionalCompleto({
    required String usuarioId,
    String? nombre,
    String? apellido,
    String? especialidadId,
    List<String>? especialidadesIds,
    String? numeroRegistro,
    String? descripcion,
    int? aniosExperiencia,
    String? telefonoContacto,
    String? modalidad,
    String? direccionConsultorio,
    String? fotoUrl,
  }) async {
    if (usuarioId.trim().isEmpty) {
      throw const ErrorAdministracion('Selecciona un profesional válido.');
    }
    if (nombre != null && nombre.trim().length < 2) {
      throw const ErrorAdministracion(
        'El nombre debe tener al menos 2 caracteres.',
      );
    }
    if (apellido != null && apellido.trim().length < 2) {
      throw const ErrorAdministracion(
        'El apellido debe tener al menos 2 caracteres.',
      );
    }
    if (aniosExperiencia != null &&
        (aniosExperiencia < 0 || aniosExperiencia > 80)) {
      throw const ErrorAdministracion('Años de experiencia inválidos (0-80).');
    }
    final modalidadNormalizada = modalidad?.trim() == 'Híbrido'
        ? 'Híbrida'
        : modalidad?.trim();
    if (modalidadNormalizada != null &&
        modalidadNormalizada.isNotEmpty &&
        !['Presencial', 'Virtual', 'Híbrida'].contains(modalidadNormalizada)) {
      throw const ErrorAdministracion(
        'Modalidad inválida. Valores permitidos: Presencial, Virtual, Híbrida.',
      );
    }

    await _invocarRpc(
      'editar_profesional_completo_administracion',
      parametros: {
        'p_usuario_id': usuarioId.trim(),
        'p_nombre': nombre?.trim(),
        'p_apellido': apellido?.trim(),
        'p_especialidad_id': especialidadId?.trim().isNotEmpty == true
            ? especialidadId!.trim()
            : null,
        'p_especialidades_ids':
            (especialidadesIds != null && especialidadesIds.isNotEmpty)
            ? especialidadesIds.where((e) => e.trim().isNotEmpty).toList()
            : null,
        'p_numero_registro': numeroRegistro?.trim(),
        'p_descripcion': descripcion?.trim(),
        'p_anios_experiencia': aniosExperiencia,
        'p_telefono_contacto': telefonoContacto?.trim(),
        'p_modalidad': modalidadNormalizada,
        'p_direccion_consultorio': direccionConsultorio?.trim(),
        'p_foto_url': fotoUrl?.trim(),
      },
    );
  }

  /// Sube una fotografía para un profesional mediante la Edge Function administrativa.
  Future<String> subirFotoProfesionalAdmin({
    required String usuarioIdObjetivo,
    required Uint8List bytesImagen,
    String extension = 'jpg',
  }) async {
    if (usuarioIdObjetivo.trim().isEmpty) {
      throw const ErrorAdministracion('Usuario objetivo no válido.');
    }
    if (bytesImagen.isEmpty) {
      throw const ErrorAdministracion('La imagen está vacía.');
    }
    if (bytesImagen.lengthInBytes > 5 * 1024 * 1024) {
      throw const ErrorAdministracion(
        'La fotografía supera el límite de 5 MB.',
      );
    }

    final base64 = base64Encode(bytesImagen);
    final respuesta = await _cliente.functions.invoke(
      'subir-foto-profesional-admin',
      body: {'archivoBase64': base64, 'usuario_id': usuarioIdObjetivo.trim()},
    );

    if (respuesta.status != 200) {
      final datos = respuesta.data;
      final mensaje = (datos is Map && datos['mensaje'] is String)
          ? datos['mensaje'] as String
          : 'No se pudo subir la fotografía.';
      throw ErrorAdministracion(mensaje);
    }

    final datos = respuesta.data;
    final url = (datos is Map && datos['fotoUrl'] is String)
        ? datos['fotoUrl'] as String
        : '';
    if (url.isEmpty || !url.startsWith('https://')) {
      throw const ErrorAdministracion(
        'No se recibió una URL válida tras subir la fotografía.',
      );
    }
    return url;
  }

  /// Consulta autorizada para previsualizar el perfil de un profesional
  /// en cualquier estado (aprobado, pendiente, rechazado o inactivo).
  Future<VistaPreviaProfesionalAdmin> obtenerVistaPreviaProfesional(
    String usuarioId,
  ) async {
    final idLimpio = usuarioId.trim();
    if (idLimpio.isEmpty) {
      throw const ErrorAdministracion('Selecciona un profesional válido.');
    }
    try {
      final respuesta = await _invocarRpc(
        'obtener_vista_previa_profesional_admin',
        parametros: {'p_id_usuario': idLimpio},
      );
      if (respuesta is List && respuesta.isNotEmpty && respuesta.first is Map) {
        return VistaPreviaProfesionalAdmin.desdeMapa(
          Map<String, dynamic>.from(respuesta.first as Map),
        );
      }
      if (respuesta is Map && respuesta.isNotEmpty) {
        return VistaPreviaProfesionalAdmin.desdeMapa(
          Map<String, dynamic>.from(respuesta),
        );
      }
      throw const ErrorAdministracion(
        'No se encontró el perfil del profesional.',
      );
    } catch (error) {
      throw ErrorAdministracion(explicarError(error));
    }
  }

  /// Actualiza la dirección y coordenadas del consultorio de un profesional.
  Future<void> actualizarUbicacionProfesional({
    required String usuarioId,
    String? direccionConsultorio,
    double? latitud,
    double? longitud,
  }) async {
    if (usuarioId.trim().isEmpty) {
      throw const ErrorAdministracion('Selecciona un profesional válido.');
    }
    if ((latitud == null) != (longitud == null)) {
      throw const ErrorAdministracion(
        'Debes proporcionar latitud y longitud juntas.',
      );
    }
    if (latitud != null &&
        (latitud < -90 || latitud > 90 || longitud! < -180 || longitud > 180)) {
      throw const ErrorAdministracion(
        'Las coordenadas están fuera del rango permitido.',
      );
    }

    await _invocarRpc(
      'actualizar_ubicacion_profesional_administracion',
      parametros: {
        'p_usuario_id': usuarioId.trim(),
        'p_direccion_consultorio': direccionConsultorio?.trim(),
        'p_latitud': latitud,
        'p_longitud': longitud,
      },
    );
  }

  /// Consulta el historial de auditoría administrativa de un profesional.
  Future<List<EntradaAuditoriaProfesional>>
  obtenerHistorialAuditoriaProfesional({
    required String usuarioId,
    int limite = 50,
    int offset = 0,
  }) async {
    if (usuarioId.trim().isEmpty) {
      throw const ErrorAdministracion('Selecciona un profesional válido.');
    }
    final respuesta = await _invocarRpc(
      'obtener_historial_auditoria_profesional',
      parametros: {
        'p_usuario_id': usuarioId.trim(),
        'p_limite': limite.clamp(1, 100),
        'p_offset': offset < 0 ? 0 : offset,
      },
    );
    if (respuesta is! List) return const [];
    return respuesta
        .whereType<Map>()
        .map(
          (fila) => EntradaAuditoriaProfesional.desdeMapa(
            Map<String, dynamic>.from(fila),
          ),
        )
        .toList();
  }

  /// Genera un CSV RFC-4180 de las citas visibles y autorizadas sin modificar estados.
  String exportarCitasCsv(List<CitaAdministracion> citas) {
    String escapar(String valor) {
      final limpio = valor.replaceAll('"', '""');
      return '"$limpio"';
    }

    final buffer = StringBuffer()
      ..writeln('Paciente,Profesional,Fecha,Hora inicio,Hora fin,Estado');
    for (final cita in citas) {
      buffer.writeln(
        [
          escapar(cita.pacienteNombre),
          escapar(cita.profesionalNombre),
          escapar(cita.fecha),
          escapar(cita.horaInicio),
          escapar(cita.horaFin),
          escapar(cita.estadoLegible),
        ].join(','),
      );
    }
    return buffer.toString();
  }

  /// Obtiene los datos propios del administrador autenticado.
  Future<PerfilAdministradorPropio> obtenerPerfilAdministradorPropio() async {
    final respuesta = await _invocarRpc('obtener_perfil_administrador_propio');
    if (respuesta is List && respuesta.isNotEmpty && respuesta.first is Map) {
      return PerfilAdministradorPropio.desdeMapa(
        Map<String, dynamic>.from(respuesta.first as Map),
      );
    }
    if (respuesta is Map) {
      return PerfilAdministradorPropio.desdeMapa(
        Map<String, dynamic>.from(respuesta),
      );
    }
    throw const ErrorAdministracion(
      'No se pudo obtener el perfil del administrador.',
    );
  }

  /// Actualiza nombre y apellido del administrador autenticado mediante RPC existente.
  Future<PerfilAdministradorPropio> actualizarNombreApellidoPropio({
    required String nombre,
    required String apellido,
  }) async {
    final nombreLimpio = nombre.trim();
    final apellidoLimpio = apellido.trim();
    if (nombreLimpio.isEmpty || apellidoLimpio.isEmpty) {
      throw const ErrorAdministracion(
        'Ingresa tu nombre y apellido antes de guardar.',
      );
    }
    await _invocarRpc(
      'actualizar_nombre_apellido',
      parametros: {'p_nombre': nombreLimpio, 'p_apellido': apellidoLimpio},
    );
    return obtenerPerfilAdministradorPropio();
  }

  /// Sube o reemplaza la fotografia propia del administrador via Edge Function.
  Future<PerfilAdministradorPropio> subirFotoAdministrador(
    Uint8List bytesImagen,
  ) async {
    if (bytesImagen.isEmpty) {
      throw const ErrorAdministracion('Selecciona una imagen válida.');
    }
    final respuesta = await _cliente.functions.invoke(
      'gestionar-foto-paciente',
      body: {'accion': 'subir', 'archivoBase64': base64Encode(bytesImagen)},
    );
    if (respuesta.status != 200) {
      final datos = respuesta.data;
      final mensaje = (datos is Map && datos['mensaje'] is String)
          ? datos['mensaje'] as String
          : 'No se pudo actualizar tu fotografía.';
      throw ErrorAdministracion(mensaje);
    }
    return obtenerPerfilAdministradorPropio();
  }

  /// Elimina la fotografia propia del administrador via Edge Function.
  Future<PerfilAdministradorPropio> eliminarFotoAdministrador() async {
    final respuesta = await _cliente.functions.invoke(
      'gestionar-foto-paciente',
      body: {'accion': 'eliminar'},
    );
    if (respuesta.status != 200) {
      final datos = respuesta.data;
      final mensaje = (datos is Map && datos['mensaje'] is String)
          ? datos['mensaje'] as String
          : 'No se pudo eliminar tu fotografía.';
      throw ErrorAdministracion(mensaje);
    }
    return obtenerPerfilAdministradorPropio();
  }

  /// Busca una cuenta por correo exacto para evaluar si puede ser administrador.
  Future<CuentaCandidataAdmin> buscarCuentaParaAdminPorCorreo(
    String correo,
  ) async {
    final limpio = correo.trim();
    if (limpio.isEmpty) {
      throw const ErrorAdministracion('Escribe un correo electrónico exacto.');
    }
    final respuesta = await _invocarRpc(
      'buscar_cuenta_para_admin_por_correo',
      parametros: {'p_correo': limpio},
    );
    if (respuesta is List && respuesta.isNotEmpty && respuesta.first is Map) {
      return CuentaCandidataAdmin.desdeMapa(
        Map<String, dynamic>.from(respuesta.first as Map),
      );
    }
    if (respuesta is Map) {
      return CuentaCandidataAdmin.desdeMapa(
        Map<String, dynamic>.from(respuesta),
      );
    }
    return const CuentaCandidataAdmin(
      encontrado: false,
      idUsuario: '',
      nombre: '',
      apellido: '',
      correo: '',
      rol: '',
      cuentaActiva: false,
      correoVerificado: false,
      esElegible: false,
      motivoNoElegible: 'No se encontró ninguna cuenta con ese correo.',
    );
  }

  /// Lista los administradores activos e inactivos registrados.
  Future<List<AdministradorResumen>> listarAdministradores() async {
    final respuesta = await _invocarRpc('listar_administradores_admin');
    if (respuesta is! List) return const [];
    return respuesta
        .whereType<Map>()
        .map(
          (fila) =>
              AdministradorResumen.desdeMapa(Map<String, dynamic>.from(fila)),
        )
        .toList();
  }

  /// Asigna el rol administrador a una cuenta elegible verificada en el servidor.
  Future<void> asignarRolAdministrador(String usuarioId) async {
    final limpio = usuarioId.trim();
    if (limpio.isEmpty) {
      throw const ErrorAdministracion('Selecciona una cuenta válida.');
    }
    await _invocarRpc(
      'asignar_rol_administrador',
      parametros: {'p_id_usuario': limpio},
    );
  }

  /// Retira los permisos administrativos de una cuenta y la convierte en paciente.
  Future<void> cambiarAdministradorAPaciente(String usuarioId) async {
    final limpio = usuarioId.trim();
    if (limpio.isEmpty) {
      throw const ErrorAdministracion('Selecciona una cuenta válida.');
    }
    await _invocarRpc(
      'cambiar_administrador_a_paciente',
      parametros: {'p_id_usuario': limpio},
    );
  }

  /// Obtiene el estado y casos de la seccion "Validacion automatica — Demostracion".
  Future<EstadoValidacionDemo> obtenerEstadoValidacionDemo() async {
    final respuesta = await _invocarRpc('obtener_estado_validacion_demo');
    if (respuesta is Map) {
      return EstadoValidacionDemo.desdeMapa(
        Map<String, dynamic>.from(respuesta),
      );
    }
    throw const ErrorAdministracion(
      'No se pudo cargar la demostración de validación.',
    );
  }

  /// Activa o desactiva la validacion automatica en demostracion.
  Future<EstadoValidacionDemo> cambiarValidacionAutomaticaDemo(
    bool activa,
  ) async {
    final respuesta = await _invocarRpc(
      'cambiar_validacion_automatica_demo',
      parametros: {'p_activa': activa},
    );
    if (respuesta is Map) {
      return EstadoValidacionDemo.desdeMapa(
        Map<String, dynamic>.from(respuesta),
      );
    }
    throw const ErrorAdministracion(
      'No se pudo actualizar el interruptor de demostración.',
    );
  }

  /// Crea una nueva solicitud ficticia dentro de la demostracion aislada.
  Future<EstadoValidacionDemo> crearSolicitudDemoValidacion({
    required String numeroIdentificacion,
    required String nombreCompleto,
    required String numeroRegistro,
    required String titulo,
  }) async {
    final respuesta = await _invocarRpc(
      'crear_solicitud_demo_validacion',
      parametros: {
        'p_numero_identificacion': numeroIdentificacion.trim(),
        'p_nombre_completo': nombreCompleto.trim(),
        'p_numero_registro': numeroRegistro.trim(),
        'p_titulo': titulo.trim(),
      },
    );
    if (respuesta is Map) {
      return EstadoValidacionDemo.desdeMapa(
        Map<String, dynamic>.from(respuesta),
      );
    }
    throw const ErrorAdministracion(
      'No se pudo registrar la solicitud ficticia.',
    );
  }

  /// Restablece los cuatro casos iniciales.
  Future<EstadoValidacionDemo> reiniciarCasosDemoValidacion() async {
    final respuesta = await _invocarRpc('reiniciar_casos_demo_validacion');
    if (respuesta is Map) {
      return EstadoValidacionDemo.desdeMapa(
        Map<String, dynamic>.from(respuesta),
      );
    }
    throw const ErrorAdministracion(
      'No se pudieron restablecer los casos de validación.',
    );
  }

  /// Corrige manualmente el resultado de una accion automatica conservando el original.
  Future<EstadoValidacionDemo> corregirResultadoValidacionAutomatica({
    required String idSolicitud,
    required String nuevoEstado,
    required String motivo,
  }) async {
    final idLimpio = idSolicitud.trim();
    final motivoLimpio = motivo.trim();
    if (idLimpio.isEmpty) {
      throw const ErrorAdministracion('Selecciona un registro válido.');
    }
    if (motivoLimpio.length < 5) {
      throw const ErrorAdministracion(
        'Ingresa un motivo de al menos 5 caracteres.',
      );
    }
    final respuesta = await _invocarRpc(
      'corregir_resultado_validacion_automatica_admin',
      parametros: {
        'p_id_solicitud': idLimpio,
        'p_nuevo_estado': nuevoEstado.trim(),
        'p_motivo': motivoLimpio,
      },
    );
    if (respuesta is Map) {
      return EstadoValidacionDemo.desdeMapa(
        Map<String, dynamic>.from(respuesta),
      );
    }
    throw const ErrorAdministracion(
      'No se pudo registrar la corrección manual.',
    );
  }

  static String explicarError(Object error) {
    if (error is ErrorAdministracion) return error.mensaje;
    if (error is PostgrestException) {
      if (error.code == '42501') {
        return error.message.trim().isNotEmpty
            ? error.message.trim()
            : 'Acceso denegado: esta operación requiere una cuenta de administrador activa.';
      }
      if (error.code == 'PGRST202' || error.code == '42883') {
        return 'Esta función administrativa aún no está habilitada en el servidor (${error.code}). Inténtalo más tarde.';
      }
      if (error.code == '23505') {
        return 'Ya existe un registro con ese nombre.';
      }
      if (error.code == '22023' && error.message.trim().isNotEmpty) {
        return error.message.trim();
      }
      return TraductorErroresSupabase.traducirErrorBaseDatos(
        error,
        accionPorDefecto:
            'No se pudo completar la operación administrativa en este momento.',
      );
    }
    return TraductorErroresSupabase.traducirErrorBaseDatos(
      error,
      accionPorDefecto: 'No se pudo completar la operación administrativa. Revisa tu conexión e inténtalo nuevamente.',
    );
  }
}
