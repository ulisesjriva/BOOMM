import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';

import '../modelos/calificacion_profesional.dart';

typedef EjecutorRpcCalificacionesPaciente = Future<dynamic> Function(
  String nombreFuncion, [
  Map<String, dynamic>? parametros,
]);
typedef LectorUsuarioActualIdCalificaciones = String? Function();

class ResumenCalificacionProfesionalDto {
  const ResumenCalificacionProfesionalDto({
    required this.idProfesional,
    this.promedioCalificacion,
    required this.cantidadCalificaciones,
  });

  final String idProfesional;
  final double? promedioCalificacion;
  final int cantidadCalificaciones;

  factory ResumenCalificacionProfesionalDto.desdeMapa(
    Map<String, dynamic> mapa,
  ) {
    final promedioRaw = mapa['promedio_calificacion'];
    final double? promedio;
    if (promedioRaw is num) {
      promedio = promedioRaw.toDouble();
    } else {
      promedio = double.tryParse((promedioRaw ?? '').toString().trim());
    }

    final cantidadRaw = mapa['cantidad_calificaciones'];
    final int cantidad;
    if (cantidadRaw is int) {
      cantidad = cantidadRaw;
    } else if (cantidadRaw is num) {
      cantidad = cantidadRaw.toInt();
    } else {
      cantidad = int.tryParse((cantidadRaw ?? '').toString().trim()) ?? 0;
    }

    return ResumenCalificacionProfesionalDto(
      idProfesional: (mapa['id_profesional'] ?? '').toString().trim(),
      promedioCalificacion: cantidad > 0 ? promedio : null,
      cantidadCalificaciones: cantidad < 0 ? 0 : cantidad,
    );
  }
}

class ErrorCalificacionesPaciente implements Exception {
  const ErrorCalificacionesPaciente(
    this.mensaje, {
    this.codigo,
    this.esCitaYaCalificada = false,
  });

  final String mensaje;
  final String? codigo;
  final bool esCitaYaCalificada;

  @override
  String toString() => mensaje;
}

class ServicioCalificacionesPaciente {
  const ServicioCalificacionesPaciente({
    this.cliente,
    this.ejecutorRpc,
    this.lectorUsuarioActualId,
  });

  final SupabaseClient? cliente;
  final EjecutorRpcCalificacionesPaciente? ejecutorRpc;
  final LectorUsuarioActualIdCalificaciones? lectorUsuarioActualId;

  SupabaseClient get _supabase => cliente ?? Supabase.instance.client;

  String? obtenerIdUsuarioActual() {
    if (lectorUsuarioActualId != null) {
      final id = lectorUsuarioActualId!()?.trim();
      return (id == null || id.isEmpty) ? null : id;
    }
    if (cliente == null && !ConfiguracionSupabase.estaConfigurado) {
      return null;
    }
    try {
      final id = _supabase.auth.currentUser?.id.trim();
      return (id == null || id.isEmpty) ? null : id;
    } catch (_) {
      return null;
    }
  }

  String _obtenerIdUsuarioExigido() {
    final id = obtenerIdUsuarioActual();
    if (id != null && id.isNotEmpty) {
      return id;
    }
    throw ErrorCalificacionesPaciente(
      TraduccionesPsicobloom.tr(
        'Debes iniciar sesión como paciente para consultar o enviar calificaciones.',
        'You must sign in as a patient to view or submit ratings.',
      ),
      codigo: '42501',
    );
  }

  Future<dynamic> _invocarRpc(
    String nombreFuncion, [
    Map<String, dynamic>? parametros,
  ]) async {
    try {
      if (ejecutorRpc != null) {
        return await ejecutorRpc!(nombreFuncion, parametros);
      }
      return await _supabase.rpc(nombreFuncion, params: parametros);
    } on ErrorCalificacionesPaciente {
      rethrow;
    } on PostgrestException catch (error) {
      throw _traducirErrorPostgrest(error);
    } catch (error) {
      final texto = error.toString().toLowerCase();
      if (texto.contains('socketexception') ||
          texto.contains('failed host lookup') ||
          texto.contains('network')) {
        throw ErrorCalificacionesPaciente(
          TraduccionesPsicobloom.tr(
            'No se pudo conectar con el servidor. Revisa tu conexión a internet e inténtalo de nuevo.',
            'Could not connect to the server. Check your internet connection and try again.',
          ),
        );
      }
      throw ErrorCalificacionesPaciente(
        TraduccionesPsicobloom.tr(
          'No se pudo procesar la calificación en este momento. Inténtalo nuevamente.',
          'Could not process your rating right now. Please try again.',
        ),
      );
    }
  }

  ErrorCalificacionesPaciente _traducirErrorPostgrest(
    PostgrestException error,
  ) {
    final codigo = (error.code ?? '').trim();
    final mensajeOriginal = error.message.trim();
    final minusculas = mensajeOriginal.toLowerCase();

    if (codigo == 'PGRST202' ||
        codigo == '42883' ||
        minusculas.contains('could not find the function')) {
      return ErrorCalificacionesPaciente(
        'El servidor aún no tiene configuradas las funciones de calificación (migración 39_calificaciones_profesionales.sql pendiente).',
        codigo: codigo.isEmpty ? 'PGRST202' : codigo,
      );
    }

    final yaCalificada =
        minusculas.contains('ya fue utilizada') ||
        minusculas.contains('ya fue calificada') ||
        minusculas.contains('atención posterior') ||
        minusculas.contains('atencion posterior');

    if (yaCalificada) {
      return ErrorCalificacionesPaciente(
        TraduccionesPsicobloom.tr(
          'Esta cita ya fue calificada anteriormente (posiblemente desde otro dispositivo). Actualizamos tu estado.',
          'This appointment was already rated (possibly from another device). We refreshed your status.',
        ),
        codigo: '42501',
        esCitaYaCalificada: true,
      );
    }

    if (codigo == '42501') {
      return ErrorCalificacionesPaciente(
        mensajeOriginal.isNotEmpty
            ? mensajeOriginal
            : TraduccionesPsicobloom.tr(
                'No tienes permiso para calificar esta atención.',
                'You do not have permission to rate this appointment.',
              ),
        codigo: codigo,
      );
    }

    if (codigo == '22023' || codigo == '23514' || codigo == 'P0002') {
      return ErrorCalificacionesPaciente(
        mensajeOriginal.isNotEmpty
            ? mensajeOriginal
            : TraduccionesPsicobloom.tr(
                'Esta cita no cumple las condiciones para ser calificada.',
                'This appointment does not meet the requirements to be rated.',
              ),
        codigo: codigo,
      );
    }

    return ErrorCalificacionesPaciente(
      mensajeOriginal.isNotEmpty
          ? mensajeOriginal
          : TraduccionesPsicobloom.tr(
              'No se pudo guardar tu calificación. Inténtalo nuevamente.',
              'Could not save your rating. Please try again.',
            ),
      codigo: codigo.isEmpty ? null : codigo,
    );
  }

  Future<EstadoCalificacionesPaciente> listarCalificacionesPropias() async {
    _obtenerIdUsuarioExigido();
    final respuesta = await _invocarRpc(
      'listar_calificaciones_paciente_propias',
    );
    if (respuesta is! List) {
      throw const ErrorCalificacionesPaciente(
        'El servidor devolvió un formato inválido al consultar tus calificaciones.',
      );
    }

    final mapa = <String, CalificacionProfesionalPaciente>{};
    for (final item in respuesta) {
      if (item is Map) {
        final registro = CalificacionProfesionalPaciente.desdeMapa(
          Map<String, dynamic>.from(item),
        );
        if (registro.idProfesional.isNotEmpty) {
          mapa[registro.idProfesional] = registro;
        }
      }
    }
    return EstadoCalificacionesPaciente(
      porProfesional: Map<String, CalificacionProfesionalPaciente>.unmodifiable(
        mapa,
      ),
    );
  }

  Future<ResultadoEnvioCalificacion> calificarCita({
    required String idCita,
    required int estrellas,
  }) async {
    _obtenerIdUsuarioExigido();
    final idCitaLimpio = idCita.trim();
    if (idCitaLimpio.isEmpty) {
      throw const ErrorCalificacionesPaciente(
        'Debes seleccionar una cita válida para calificar.',
        codigo: '22023',
      );
    }
    if (estrellas < 1 || estrellas > 5) {
      throw const ErrorCalificacionesPaciente(
        'Selecciona una puntuación entera entre 1 y 5 estrellas.',
        codigo: '22023',
      );
    }

    final respuesta = await _invocarRpc(
      'calificar_cita_profesional',
      <String, dynamic>{'p_id_cita': idCitaLimpio, 'p_estrellas': estrellas},
    );

    Map<String, dynamic>? fila;
    if (respuesta is Map) {
      fila = Map<String, dynamic>.from(respuesta);
    } else if (respuesta is List &&
        respuesta.isNotEmpty &&
        respuesta.first is Map) {
      fila = Map<String, dynamic>.from(respuesta.first as Map);
    }

    if (fila == null) {
      throw const ErrorCalificacionesPaciente(
        'El servidor devolvió una respuesta incompleta al guardar tu calificación.',
      );
    }

    final resultado = ResultadoEnvioCalificacion.desdeMapa(fila);
    if (resultado.idCita.isEmpty ||
        resultado.idProfesional.isEmpty ||
        resultado.estrellas < 1 ||
        resultado.estrellas > 5) {
      throw const ErrorCalificacionesPaciente(
        'El servidor devolvió datos inválidos al confirmar tu calificación.',
      );
    }
    return resultado;
  }

  /// Consulta en una sola operacion conjunta el promedio y cantidad de
  /// calificaciones reales de todos los profesionales publicables.
  Future<Map<String, ResumenCalificacionProfesionalDto>>
  obtenerResumenesCalificaciones() async {
    _obtenerIdUsuarioExigido();
    final respuesta = await _invocarRpc('resumen_calificaciones_profesionales');
    if (respuesta is! List) {
      throw const ErrorCalificacionesPaciente(
        'El servidor devolvió un formato inválido al consultar el resumen de calificaciones.',
      );
    }

    final mapa = <String, ResumenCalificacionProfesionalDto>{};
    for (final item in respuesta) {
      if (item is Map) {
        final resumen = ResumenCalificacionProfesionalDto.desdeMapa(
          Map<String, dynamic>.from(item),
        );
        if (resumen.idProfesional.isNotEmpty) {
          mapa[resumen.idProfesional] = resumen;
        }
      }
    }
    return Map<String, ResumenCalificacionProfesionalDto>.unmodifiable(mapa);
  }
}
