import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';

import '../modelos/cita_profesional.dart';

typedef EjecutorRpcCitasProfesional = Future<dynamic> Function(
  String nombreFuncion, [
  Map<String, dynamic>? parametros,
]);
typedef LectorUsuarioActualIdCitasProfesional = String? Function();
typedef ProveedorAhoraUtcCitasProfesional = DateTime Function();
typedef LectorCitasOcultasProfesional = Future<Set<String>> Function(
  String idUsuario,
);
typedef GuardadorCitasOcultasProfesional = Future<void> Function(
  String idUsuario,
  Set<String> idsOcultos,
);

class ResultadoFinalizacionCita {
  const ResultadoFinalizacionCita({
    required this.idCita,
    required this.estado,
    this.finalizadaEn,
    this.finalizadaPor,
    this.yaFinalizada = false,
  });

  final String idCita;
  final String estado;
  final DateTime? finalizadaEn;
  final String? finalizadaPor;
  final bool yaFinalizada;
}

class ErrorCitasProfesional implements Exception {
  const ErrorCitasProfesional(
    this.mensaje, {
    this.codigo,
    this.esSolicitudYaRespondida = false,
  });

  final String mensaje;
  final String? codigo;
  final bool esSolicitudYaRespondida;

  @override
  String toString() => mensaje;
}

class ServicioCitasProfesional {
  const ServicioCitasProfesional({
    this.cliente,
    this.ejecutorRpc,
    this.lectorUsuarioActualId,
    this.proveedorAhoraUtc,
    this.lectorCitasOcultas,
    this.guardadorCitasOcultas,
  });

  static const String claveMetadatosCitasOcultas = 'citas_ocultas_profesional';
  static const int _maximoCitasOcultasPersistidas = 300;

  static final Map<String, Set<String>> _citasOcultasMemoriaPorUsuario =
      <String, Set<String>>{};

  static void limpiarCitasOcultasMemoriaParaPruebas() {
    _citasOcultasMemoriaPorUsuario.clear();
  }

  final SupabaseClient? cliente;
  final EjecutorRpcCitasProfesional? ejecutorRpc;
  final LectorUsuarioActualIdCitasProfesional? lectorUsuarioActualId;
  final ProveedorAhoraUtcCitasProfesional? proveedorAhoraUtc;
  final LectorCitasOcultasProfesional? lectorCitasOcultas;
  final GuardadorCitasOcultasProfesional? guardadorCitasOcultas;

  SupabaseClient get _supabase => cliente ?? Supabase.instance.client;

  DateTime obtenerAhoraUtc() {
    if (proveedorAhoraUtc != null) {
      return proveedorAhoraUtc!().toUtc();
    }
    return DateTime.now().toUtc();
  }

  String _obtenerIdUsuarioActualExigido() {
    if (lectorUsuarioActualId != null) {
      final idInyectado = lectorUsuarioActualId!()?.trim();
      if (idInyectado != null && idInyectado.isNotEmpty) {
        return idInyectado;
      }
      throw const ErrorCitasProfesional(
        'Debes iniciar sesión como profesional para gestionar tus solicitudes de citas.',
        codigo: '42501',
      );
    }
    final idSesion = _supabase.auth.currentUser?.id.trim();
    if (idSesion == null || idSesion.isEmpty) {
      throw const ErrorCitasProfesional(
        'Debes iniciar sesión como profesional para gestionar tus solicitudes de citas.',
        codigo: '42501',
      );
    }
    return idSesion;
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
    } on ErrorCitasProfesional {
      rethrow;
    } on PostgrestException catch (error) {
      throw _traducirErrorPostgrest(error);
    } catch (error) {
      final texto = error.toString().toLowerCase();
      if (texto.contains('socketexception') ||
          texto.contains('failed host lookup') ||
          texto.contains('network')) {
        throw const ErrorCitasProfesional(
          'No se pudo conectar con el servidor. Revisa tu conexión a internet e inténtalo de nuevo.',
        );
      }
      throw const ErrorCitasProfesional(
        'No se pudo procesar la operación sobre las solicitudes de citas. Inténtalo nuevamente.',
      );
    }
  }

  ErrorCitasProfesional _traducirErrorPostgrest(PostgrestException error) {
    final codigo = (error.code ?? '').trim();
    final mensajeOriginal = error.message.trim();
    final mensajeMinusculas = mensajeOriginal.toLowerCase();

    if (codigo == 'PGRST202' ||
        codigo == '42883' ||
        mensajeMinusculas.contains('could not find the function')) {
      return ErrorCitasProfesional(
        'El servidor aún no tiene configuradas las funciones de gestión de citas del profesional (migración 10_respuesta_citas_profesional.sql pendiente). No se guardaron cambios.',
        codigo: codigo.isEmpty ? 'PGRST202' : codigo,
      );
    }

    if (codigo == '23P01' ||
        mensajeMinusculas.contains('ya fue respondida') ||
        mensajeMinusculas.contains('estado pendiente')) {
      return ErrorCitasProfesional(
        mensajeOriginal.isNotEmpty ? mensajeOriginal : 'Esta solicitud ya fue respondida anteriormente y su estado no puede modificarse.',
        codigo: '23P01',
        esSolicitudYaRespondida: true,
      );
    }

    if (codigo == '42501') {
      return ErrorCitasProfesional(
        mensajeOriginal.isNotEmpty ? mensajeOriginal : 'No tienes permisos activos de profesional aprobado para realizar esta operación.',
        codigo: codigo,
      );
    }

    if (codigo == '22023' || codigo == '23514' || codigo == 'P0002') {
      return ErrorCitasProfesional(
        mensajeOriginal.isNotEmpty ? mensajeOriginal : 'La solicitud no puede responderse porque ya inició o no cumple las condiciones requeridas.',
        codigo: codigo,
      );
    }

    return ErrorCitasProfesional(
      mensajeOriginal.isNotEmpty
          ? mensajeOriginal
          : 'No se pudo completar la operación en la solicitud de cita.',
      codigo: codigo.isEmpty ? null : codigo,
    );
  }

  List<CitaProfesional> _ordenarCitas(List<CitaProfesional> citas) {
    final copia = List<CitaProfesional>.from(citas);
    copia.sort((a, b) {
      final comparacionFecha = a.fechaIso.compareTo(b.fechaIso);
      if (comparacionFecha != 0) {
        return comparacionFecha;
      }
      return a.minutosInicio.compareTo(b.minutosInicio);
    });
    return copia;
  }

  Future<Set<String>> obtenerIdsCitasOcultas() async {
    final idUsuario = _obtenerIdUsuarioActualExigido();
    final conjunto = <String>{...?_citasOcultasMemoriaPorUsuario[idUsuario]};

    if (lectorCitasOcultas != null) {
      final leidas = await lectorCitasOcultas!(idUsuario);
      conjunto.addAll(
        leidas.map((id) => id.trim()).where((id) => id.isNotEmpty),
      );
      _citasOcultasMemoriaPorUsuario[idUsuario] = Set<String>.from(conjunto);
      return conjunto;
    }

    if (cliente != null || ConfiguracionSupabase.estaConfigurado) {
      try {
        final usuarioActual = _supabase.auth.currentUser;
        if (usuarioActual != null && usuarioActual.id.trim() == idUsuario) {
          final crudo = usuarioActual.userMetadata?[claveMetadatosCitasOcultas];
          if (crudo is Iterable) {
            for (final item in crudo) {
              final limpio = item?.toString().trim() ?? '';
              if (limpio.isNotEmpty) {
                conjunto.add(limpio);
              }
            }
          }
        }
      } catch (_) {
        // En entornos de prueba sin cliente Auth activo se conserva la copia en memoria.
      }
    }

    _citasOcultasMemoriaPorUsuario[idUsuario] = Set<String>.from(conjunto);
    return conjunto;
  }

  Future<void> ocultarCitaDeBandeja(String idCita) async {
    final idLimpio = idCita.trim();
    if (idLimpio.isEmpty) {
      return;
    }
    final idUsuario = _obtenerIdUsuarioActualExigido();
    final actual = await obtenerIdsCitasOcultas();
    actual.add(idLimpio);
    await _persistirCitasOcultas(idUsuario, actual);
  }

  Future<void> restaurarCitaEnBandeja(String idCita) async {
    final idLimpio = idCita.trim();
    if (idLimpio.isEmpty) {
      return;
    }
    final idUsuario = _obtenerIdUsuarioActualExigido();
    final actual = await obtenerIdsCitasOcultas();
    if (!actual.remove(idLimpio)) {
      return;
    }
    await _persistirCitasOcultas(idUsuario, actual);
  }

  Future<void> _persistirCitasOcultas(
    String idUsuario,
    Set<String> idsOcultos,
  ) async {
    final listaOrdenada = idsOcultos
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final listaRecortada = listaOrdenada.length > _maximoCitasOcultasPersistidas
        ? listaOrdenada.sublist(
            listaOrdenada.length - _maximoCitasOcultasPersistidas,
          )
        : listaOrdenada;
    final conjuntoFinal = listaRecortada.toSet();
    _citasOcultasMemoriaPorUsuario[idUsuario] = conjuntoFinal;

    if (guardadorCitasOcultas != null) {
      await guardadorCitasOcultas!(idUsuario, conjuntoFinal);
      return;
    }

    if (cliente != null || ConfiguracionSupabase.estaConfigurado) {
      try {
        final usuarioActual = _supabase.auth.currentUser;
        if (usuarioActual != null && usuarioActual.id.trim() == idUsuario) {
          await _supabase.auth.updateUser(
            UserAttributes(
              data: <String, dynamic>{
                claveMetadatosCitasOcultas: listaRecortada,
              },
            ),
          );
        }
      } catch (_) {
        // Conserva el estado en memoria de la sesion actual aunque falle la red secundaria.
      }
    }
  }

  Future<List<CitaProfesional>> listarCitasPropias() async {
    _obtenerIdUsuarioActualExigido();
    final respuesta = await _invocarRpc('listar_citas_profesional_propias');
    if (respuesta is! List) {
      return const <CitaProfesional>[];
    }

    final idsOcultos = await obtenerIdsCitasOcultas();
    final citas = respuesta
        .whereType<Map>()
        .map(
          (fila) => CitaProfesional.desdeMapa(Map<String, dynamic>.from(fila)),
        )
        .where(
          (cita) => cita.idCita.isNotEmpty && !idsOcultos.contains(cita.idCita),
        )
        .toList();

    return _ordenarCitas(citas);
  }

  Future<CitaProfesional> responderSolicitudCita({
    required String idCita,
    required String decision,
  }) async {
    _obtenerIdUsuarioActualExigido();
    final idCitaLimpio = idCita.trim();
    if (idCitaLimpio.isEmpty) {
      throw const ErrorCitasProfesional(
        'Debes indicar la solicitud de cita que deseas responder.',
        codigo: '22023',
      );
    }

    final decisionNormalizada = decision.trim().toLowerCase();
    final String estadoDestino;
    if (decisionNormalizada == 'confirmada' ||
        decisionNormalizada == 'aceptar' ||
        decisionNormalizada == 'aceptada') {
      estadoDestino = 'confirmada';
    } else if (decisionNormalizada == 'rechazada' ||
        decisionNormalizada == 'rechazar') {
      estadoDestino = 'rechazada';
    } else {
      throw const ErrorCitasProfesional(
        'La decisión indicada no es válida. Selecciona aceptar o rechazar.',
        codigo: '22023',
      );
    }

    final respuesta = await _invocarRpc(
      'responder_solicitud_cita_profesional',
      <String, dynamic>{'p_id_cita': idCitaLimpio, 'p_decision': estadoDestino},
    );

    if (respuesta is List && respuesta.isNotEmpty) {
      final primero = respuesta.first;
      if (primero is Map) {
        return CitaProfesional.desdeMapa(Map<String, dynamic>.from(primero));
      }
    }
    if (respuesta is Map) {
      return CitaProfesional.desdeMapa(Map<String, dynamic>.from(respuesta));
    }

    throw const ErrorCitasProfesional(
      'El servidor devolvió una respuesta incompleta al procesar la solicitud de cita.',
    );
  }

  /// Invoca la RPC autorizada para confirmar que la atención de la cita se realizó.
  Future<ResultadoFinalizacionCita> finalizarCita({
    required String idCita,
  }) async {
    _obtenerIdUsuarioActualExigido();
    final idCitaLimpio = idCita.trim();
    if (idCitaLimpio.isEmpty) {
      throw const ErrorCitasProfesional(
        'Debes indicar la cita que deseas confirmar como realizada.',
        codigo: '22023',
      );
    }

    final respuesta = await _invocarRpc(
      'finalizar_cita_profesional',
      <String, dynamic>{'p_id_cita': idCitaLimpio},
    );

    Map<String, dynamic>? fila;
    if (respuesta is List && respuesta.isNotEmpty && respuesta.first is Map) {
      fila = Map<String, dynamic>.from(respuesta.first as Map);
    } else if (respuesta is Map) {
      fila = Map<String, dynamic>.from(respuesta);
    }

    if (fila == null) {
      throw const ErrorCitasProfesional(
        'El servidor devolvió una respuesta incompleta al confirmar la atención.',
      );
    }

    final estado = (fila['estado'] ?? '').toString().trim().toLowerCase();
    final idDevuelto = (fila['id_cita'] ?? '').toString().trim();
    if (idDevuelto.isEmpty || estado != 'finalizada') {
      throw const ErrorCitasProfesional(
        'El servidor no confirmó la finalización de la cita.',
      );
    }

    final finalizadaEn = DateTime.tryParse(
      (fila['finalizada_en'] ?? '').toString().trim(),
    );
    final finalizadaPor = (fila['finalizada_por'] ?? '').toString().trim();

    return ResultadoFinalizacionCita(
      idCita: idDevuelto,
      estado: estado,
      finalizadaEn: finalizadaEn,
      finalizadaPor: finalizadaPor.isNotEmpty ? finalizadaPor : null,
      yaFinalizada: fila['ya_finalizada'] == true,
    );
  }
}
