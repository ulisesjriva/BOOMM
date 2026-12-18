import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/nucleo/utilidades/traductor_errores_supabase.dart';

/// Error controlado al consultar o actualizar favoritos del paciente.
class ErrorFavoritosPaciente implements Exception {
  final String mensaje;
  final String? codigo;

  const ErrorFavoritosPaciente(this.mensaje, {this.codigo});

  @override
  String toString() => mensaje;
}

typedef EjecutorRpcFavoritos = Future<dynamic> Function(
  String nombreFuncion, {
  Map<String, dynamic>? parametros,
});

/// Par de identificadores devuelto por el servidor para asociar un favorito
/// tanto por `id_profesional` como por `id_usuario`.
class RegistroFavoritoPaciente {
  final String idProfesional;
  final String? idUsuario;

  const RegistroFavoritoPaciente({required this.idProfesional, this.idUsuario});

  Set<String> get clavesCompatibles => <String>{
    if (idProfesional.trim().isNotEmpty) idProfesional.trim(),
    if (idUsuario != null && idUsuario!.trim().isNotEmpty) idUsuario!.trim(),
  };
}

/// Servicio encargado de consultar y persistir los profesionales favoritos del
/// paciente autenticado en Supabase mediante RPC seguras.
class ServicioFavoritosPaciente {
  final EjecutorRpcFavoritos? ejecutorRpc;
  final String? Function()? lectorUsuarioActualId;

  const ServicioFavoritosPaciente({
    this.ejecutorRpc,
    this.lectorUsuarioActualId,
  });

  bool get tieneBackendDisponible =>
      ejecutorRpc != null || ConfiguracionSupabase.estaConfigurado;

  String? obtenerUsuarioActualId() {
    if (lectorUsuarioActualId != null) {
      return lectorUsuarioActualId!()?.trim();
    }
    if (!ConfiguracionSupabase.estaConfigurado) {
      return null;
    }
    return Supabase.instance.client.auth.currentUser?.id.trim();
  }

  Future<dynamic> _invocarRpc(
    String nombreFuncion, {
    Map<String, dynamic>? parametros,
  }) {
    if (ejecutorRpc != null) {
      return ejecutorRpc!(nombreFuncion, parametros: parametros);
    }
    if (!ConfiguracionSupabase.estaConfigurado) {
      throw const ErrorFavoritosPaciente(
        'No hay conexión con el servidor para guardar tus favoritos.',
      );
    }
    final cliente = Supabase.instance.client;
    if (parametros == null || parametros.isEmpty) {
      return cliente.rpc(nombreFuncion);
    }
    return cliente.rpc(nombreFuncion, params: parametros);
  }

  /// Lista los favoritos persistidos del paciente autenticado.
  Future<List<RegistroFavoritoPaciente>> listarFavoritos() async {
    final uid = obtenerUsuarioActualId();
    if (uid == null || uid.isEmpty) {
      return const <RegistroFavoritoPaciente>[];
    }

    try {
      final respuesta = await _invocarRpc('listar_favoritos_paciente');
      if (respuesta is! List) {
        throw const ErrorFavoritosPaciente(
          'No pudimos interpretar tus profesionales favoritos.',
        );
      }

      final registros = <RegistroFavoritoPaciente>[];
      for (final fila in respuesta) {
        if (fila is! Map) {
          throw const ErrorFavoritosPaciente(
            'El servidor devolvió un registro inválido en tus favoritos.',
          );
        }
        final mapa = Map<String, dynamic>.from(fila);
        final idProf = (mapa['id_profesional'] as String? ?? '').trim();
        final idUsuario = (mapa['id_usuario'] as String?)?.trim();
        if (idProf.isEmpty && (idUsuario == null || idUsuario.isEmpty)) {
          throw const ErrorFavoritosPaciente(
            'El servidor devolvió un favorito sin identificador válido.',
          );
        }
        registros.add(
          RegistroFavoritoPaciente(
            idProfesional: idProf.isNotEmpty ? idProf : idUsuario!,
            idUsuario: idUsuario,
          ),
        );
      }
      return List<RegistroFavoritoPaciente>.unmodifiable(registros);
    } on ErrorFavoritosPaciente {
      rethrow;
    } on PostgrestException catch (error) {
      throw ErrorFavoritosPaciente(explicarError(error), codigo: error.code);
    } catch (_) {
      throw const ErrorFavoritosPaciente(
        'No pudimos recuperar tus profesionales favoritos. Revisa tu conexión e inténtalo de nuevo.',
      );
    }
  }

  /// Guarda un profesional en los favoritos del paciente autenticado.
  Future<RegistroFavoritoPaciente> agregarFavorito(String idProfesional) async {
    final uid = obtenerUsuarioActualId();
    if (uid == null || uid.isEmpty) {
      throw const ErrorFavoritosPaciente(
        'Inicia sesión con tu cuenta de paciente para guardar favoritos.',
        codigo: '42501',
      );
    }
    final limpio = idProfesional.trim();
    if (limpio.isEmpty) {
      throw const ErrorFavoritosPaciente('Selecciona un profesional válido.');
    }

    try {
      final respuesta = await _invocarRpc(
        'agregar_favorito_paciente',
        parametros: <String, dynamic>{'p_id_profesional': limpio},
      );
      return _interpretarRegistroRespuesta(respuesta, esperadoEsFavorito: true);
    } on ErrorFavoritosPaciente {
      rethrow;
    } on PostgrestException catch (error) {
      throw ErrorFavoritosPaciente(explicarError(error), codigo: error.code);
    } catch (_) {
      throw const ErrorFavoritosPaciente(
        'No pudimos guardar el favorito en este momento. Inténtalo de nuevo.',
      );
    }
  }

  /// Quita un profesional de los favoritos del paciente autenticado.
  Future<RegistroFavoritoPaciente> quitarFavorito(String idProfesional) async {
    final uid = obtenerUsuarioActualId();
    if (uid == null || uid.isEmpty) {
      throw const ErrorFavoritosPaciente(
        'Inicia sesión con tu cuenta de paciente para actualizar tus favoritos.',
        codigo: '42501',
      );
    }
    final limpio = idProfesional.trim();
    if (limpio.isEmpty) {
      throw const ErrorFavoritosPaciente('Selecciona un profesional válido.');
    }

    try {
      final respuesta = await _invocarRpc(
        'quitar_favorito_paciente',
        parametros: <String, dynamic>{'p_id_profesional': limpio},
      );
      return _interpretarRegistroRespuesta(
        respuesta,
        esperadoEsFavorito: false,
      );
    } on ErrorFavoritosPaciente {
      rethrow;
    } on PostgrestException catch (error) {
      throw ErrorFavoritosPaciente(explicarError(error), codigo: error.code);
    } catch (_) {
      throw const ErrorFavoritosPaciente(
        'No pudimos quitar el favorito en este momento. Inténtalo de nuevo.',
      );
    }
  }

  RegistroFavoritoPaciente _interpretarRegistroRespuesta(
    dynamic respuesta, {
    required bool esperadoEsFavorito,
  }) {
    if (respuesta is! Map) {
      throw const ErrorFavoritosPaciente(
        'El servidor devolvió una respuesta inválida al actualizar tus favoritos.',
      );
    }
    final mapa = Map<String, dynamic>.from(respuesta);
    final idProf = (mapa['id_profesional'] as String? ?? '').trim();
    final idUsuario = (mapa['id_usuario'] as String?)?.trim();
    final esFavorito = mapa['es_favorito'];
    if (idProf.isEmpty ||
        esFavorito is! bool ||
        esFavorito != esperadoEsFavorito) {
      throw const ErrorFavoritosPaciente(
        'El servidor devolvió datos incompletos al actualizar tus favoritos.',
      );
    }
    return RegistroFavoritoPaciente(
      idProfesional: idProf,
      idUsuario: idUsuario != null && idUsuario.isEmpty ? null : idUsuario,
    );
  }

  static String explicarError(Object error) {
    if (error is ErrorFavoritosPaciente) return error.mensaje;
    if (error is PostgrestException) {
      if (error.code == 'PGRST202' || error.code == '42883') {
        return 'La función de favoritos aún no está habilitada en Supabase.';
      }
      if (error.code == '42501') {
        return error.message.trim().isNotEmpty
            ? error.message.trim()
            : 'Solo los pacientes con cuenta activa pueden gestionar favoritos.';
      }
      if (error.code == '22023' && error.message.trim().isNotEmpty) {
        return error.message.trim();
      }
      return TraductorErroresSupabase.traducirErrorBaseDatos(
        error,
        accionPorDefecto: 'No pudimos actualizar tus favoritos en este momento. Inténtalo nuevamente.',
      );
    }
    return 'No pudimos actualizar tus favoritos. Revisa tu conexión e inténtalo de nuevo.';
  }
}
