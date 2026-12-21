import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/especialidad.dart';
import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/nucleo/utilidades/traductor_errores_supabase.dart';

/// Resultado normalizado de la bitacora administrativa (servidor o respaldo).
class ResultadoBitacoraAdmin {
  const ResultadoBitacoraAdmin({
    required this.eventos,
    required this.totalRegistros,
    this.usandoRespaldo = false,
  });

  final List<EventoActividadAdmin> eventos;
  final int totalRegistros;
  final bool usandoRespaldo;
}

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

  /// Actualiza el nombre y apellido del propio administrador autenticado.
  /// Usa `actualizar_perfil_administrador` (auditado en script 43) y hace
  /// respaldo automatico a `actualizar_nombre_apellido` si aun no se ha desplegado.
  Future<void> actualizarPerfilAdministrador({
    required String nombre,
    required String apellido,
  }) async {
    final nombreLimpio = nombre.trim();
    final apellidoLimpio = apellido.trim();
    if (nombreLimpio.length < 2 || apellidoLimpio.length < 2) {
      throw const ErrorAdministracion(
        'Nombre y apellido deben tener al menos 2 caracteres.',
      );
    }
    if (nombreLimpio.length > 80 || apellidoLimpio.length > 80) {
      throw const ErrorAdministracion(
        'Nombre y apellido no pueden superar los 80 caracteres.',
      );
    }

    try {
      await _invocarRpc(
        'actualizar_perfil_administrador',
        parametros: {'p_nombre': nombreLimpio, 'p_apellido': apellidoLimpio},
      );
    } on PostgrestException catch (error) {
      if (error.code == 'PGRST202' || error.code == '42883') {
        await _invocarRpc(
          'actualizar_nombre_apellido',
          parametros: {'p_nombre': nombreLimpio, 'p_apellido': apellidoLimpio},
        );
      } else {
        rethrow;
      }
    }
  }

  /// Consulta la bitacora administrativa completa (script 43) con respaldo
  /// automatico sobre `resumen_administracion` + historial de estado de cuenta.
  Future<ResultadoBitacoraAdmin> listarActividadAdministracion({
    String tipo = 'todos',
    int pagina = 0,
    int tamano = 50,
  }) async {
    try {
      final respuesta = await _invocarRpc(
        'listar_actividad_administracion',
        parametros: {
          'p_tipo': tipo,
          'p_pagina': pagina < 0 ? 0 : pagina,
          'p_tamano': tamano.clamp(1, 100),
        },
      );
      if (respuesta is List) {
        final filas = respuesta.whereType<Map>().toList();
        final total = filas.isNotEmpty
            ? (filas.first['total_registros'] as num?)?.toInt() ?? filas.length
            : 0;
        final eventos = filas
            .map(
              (fila) => EventoActividadAdmin.desdeMapa(
                Map<String, dynamic>.from(fila),
              ),
            )
            .toList();
        return ResultadoBitacoraAdmin(
          eventos: eventos,
          totalRegistros: total,
          usandoRespaldo: false,
        );
      }
    } on PostgrestException catch (error) {
      if (error.code != 'PGRST202' && error.code != '42883') {
        rethrow;
      }
    }

    // Respaldo seguro si el script 43 aun no se ha ejecutado en Supabase.
    final resumen = await obtenerResumenGeneral();
    final eventosCombinados = <EventoActividadAdmin>[
      ...resumen.actividadReciente,
    ];
    try {
      final historialCuentas = await listarHistorialEstadoCuenta(limite: 30);
      for (final reg in historialCuentas) {
        final existeSimilar = eventosCombinados.any(
          (e) =>
              e.titulo == reg.accion &&
              e.detalle.contains(reg.nombreUsuarioAfectado) &&
              e.fecha?.millisecondsSinceEpoch ==
                  reg.fechaEvento?.millisecondsSinceEpoch,
        );
        if (!existeSimilar) {
          eventosCombinados.add(
            EventoActividadAdmin(
              tipo: 'auditoria',
              titulo: reg.accion,
              detalle: '${reg.nombreUsuarioAfectado}: ${reg.motivo}',
              fecha: reg.fechaEvento,
            ),
          );
        }
      }
    } catch (_) {
      // Si el historial adicional no esta disponible, continuar con actividadReciente.
    }

    eventosCombinados.sort((a, b) {
      final fa = a.fecha ?? DateTime.fromMillisecondsSinceEpoch(0);
      final fb = b.fecha ?? DateTime.fromMillisecondsSinceEpoch(0);
      return fb.compareTo(fa);
    });

    final filtrados = tipo == 'todos'
        ? eventosCombinados
        : eventosCombinados.where((e) => e.tipo == tipo).toList();

    return ResultadoBitacoraAdmin(
      eventos: filtrados,
      totalRegistros: filtrados.length,
      usandoRespaldo: true,
    );
  }

  /// Recupera todos los usuarios para el filtro indicado paginando por lotes
  /// seguros (hasta 50 por llamada), ideal para reportes y filtros de estado.
  Future<List<UsuarioAdministracion>> listarTodosUsuariosAdministracion({
    String busqueda = '',
    String rol = 'todos',
    int maximoLotes = 20,
  }) async {
    const tamanoLote = 50;
    final acumulado = <UsuarioAdministracion>[];
    final idsVistos = <String>{};

    for (var pagina = 0; pagina < maximoLotes; pagina++) {
      final lote = await listarUsuarios(
        busqueda: busqueda,
        rol: rol,
        pagina: pagina,
        tamano: tamanoLote,
      );
      if (lote.isEmpty) break;
      var nuevos = 0;
      for (final usuario in lote) {
        if (idsVistos.add(usuario.id)) {
          acumulado.add(usuario);
          nuevos++;
        }
      }
      final totalServidor = lote.first.totalRegistros;
      if (nuevos == 0 ||
          lote.length < tamanoLote ||
          (totalServidor > 0 && acumulado.length >= totalServidor)) {
        break;
      }
    }
    return acumulado;
  }

  /// Recupera todas las citas para el filtro indicado paginando por lotes
  /// seguros (hasta 100 por llamada), garantizando exportaciones completas.
  Future<List<CitaAdministracion>> listarTodasCitasAdministracion({
    String estado = 'todas',
    String? fechaDesde,
    String? fechaHasta,
    int maximoLotes = 20,
  }) async {
    const tamanoLote = 100;
    final acumulado = <CitaAdministracion>[];
    final idsVistos = <String>{};

    for (var pagina = 0; pagina < maximoLotes; pagina++) {
      final lote = await listarCitas(
        estado: estado,
        fechaDesde: fechaDesde,
        fechaHasta: fechaHasta,
        pagina: pagina,
        tamano: tamanoLote,
      );
      if (lote.isEmpty) break;
      var nuevos = 0;
      for (final cita in lote) {
        if (idsVistos.add(cita.idCita)) {
          acumulado.add(cita);
          nuevos++;
        }
      }
      final totalServidor = lote.first.totalRegistros;
      if (nuevos == 0 ||
          lote.length < tamanoLote ||
          (totalServidor > 0 && acumulado.length >= totalServidor)) {
        break;
      }
    }
    return acumulado;
  }

  /// Consulta la fotografia y perfil propio del administrador cuando la
  /// migracion 61 esta aplicada; devuelve null si aun no esta desplegada.
  Future<String?> obtenerFotoPerfilAdministradorPropio() async {
    try {
      final respuesta = await _invocarRpc(
        'obtener_perfil_administrador_propio',
      );
      Map<String, dynamic>? fila;
      if (respuesta is List && respuesta.isNotEmpty && respuesta.first is Map) {
        fila = Map<String, dynamic>.from(respuesta.first as Map);
      } else if (respuesta is Map) {
        fila = Map<String, dynamic>.from(respuesta);
      }
      final url = (fila?['foto_url'] as String?)?.trim();
      return (url == null || url.isEmpty) ? null : url;
    } catch (_) {
      return null;
    }
  }

  /// Lista las cuentas activas con rol administrador.
  /// Compatible tanto con formato `nombre_completo` (SQL 43/61) como `nombre` + `apellido`.
  Future<List<UsuarioAdministracion>> listarAdministradores() async {
    final respuesta = await _invocarRpc('listar_administradores_admin');
    if (respuesta is! List) return const [];
    return respuesta.whereType<Map>().map((fila) {
      final mapa = Map<String, dynamic>.from(fila);
      var nombre = (mapa['nombre'] as String?)?.trim() ?? '';
      var apellido = (mapa['apellido'] as String?)?.trim() ?? '';
      if (nombre.isEmpty && apellido.isEmpty) {
        final completo = (mapa['nombre_completo'] as String?)?.trim() ?? '';
        if (completo.isNotEmpty) {
          final partes = completo.split(RegExp(r'\s+'));
          nombre = partes.first;
          apellido = partes.length > 1 ? partes.sublist(1).join(' ') : '';
        }
      }
      return UsuarioAdministracion.desdeMapa(<String, dynamic>{
        'id': mapa['id_usuario'] ?? mapa['id'] ?? '',
        'nombre': nombre,
        'apellido': apellido,
        'correo': mapa['correo'] ?? '',
        'rol': 'administrador',
        'cuenta_activa': mapa['cuenta_activa'] ?? true,
        'foto_url': mapa['foto_url'],
        'creado_en': mapa['fecha_asignacion'],
      });
    }).toList();
  }

  /// Promueve una cuenta activa de paciente al rol de administrador.
  Future<void> promoverPacienteAAdministrador(String idUsuario) async {
    final idLimpio = idUsuario.trim();
    if (idLimpio.isEmpty) {
      throw const ErrorAdministracion(
        'Debes seleccionar una cuenta de paciente válida.',
      );
    }
    await _invocarRpc(
      'asignar_rol_administrador',
      parametros: {'p_id_usuario': idLimpio},
    );
  }

  /// Cambia otra cuenta administradora activa al rol de paciente, protegiendo
  /// al administrador en sesion y al ultimo administrador activo del sistema.
  Future<void> cambiarAdministradorAPaciente(String idUsuario) async {
    final idLimpio = idUsuario.trim();
    if (idLimpio.isEmpty) {
      throw const ErrorAdministracion(
        'Debes seleccionar una cuenta de administrador válida.',
      );
    }
    await _invocarRpc(
      'cambiar_administrador_a_paciente',
      parametros: {'p_id_usuario': idLimpio},
    );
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

  static String explicarError(Object error) {
    if (error is ErrorAdministracion) return error.mensaje;
    if (error is PostgrestException) {
      if (error.code == '42501') {
        return error.message.trim().isNotEmpty
            ? error.message.trim()
            : 'Acceso denegado: esta operación requiere una cuenta de administrador activa.';
      }
      if (error.code == 'PGRST202' || error.code == '42883') {
        return 'Esta función administrativa aún no está habilitada en el servidor. Inténtalo más tarde.';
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
