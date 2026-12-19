import 'package:flutter/foundation.dart';

import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/servicios/servicio_favoritos_paciente.dart';

/// Resultado de intentar guardar o quitar un profesional favorito.
class ResultadoAlternarFavorito {
  final bool fueExitoso;
  final bool ignoradoPorProceso;
  final bool? esFavorito;
  final String? mensajeError;

  const ResultadoAlternarFavorito._({
    required this.fueExitoso,
    this.ignoradoPorProceso = false,
    this.esFavorito,
    this.mensajeError,
  });

  const ResultadoAlternarFavorito.exito({required bool esFavorito})
    : this._(fueExitoso: true, esFavorito: esFavorito);

  const ResultadoAlternarFavorito.ignorado()
    : this._(fueExitoso: false, ignoradoPorProceso: true);

  const ResultadoAlternarFavorito.error(String mensaje)
    : this._(fueExitoso: false, mensajeError: mensaje);
}

/// Gestor compartido para sincronizar el estado de favoritos entre pantallas
/// del paciente, respaldado por [ServicioFavoritosPaciente] cuando hay backend.
class GestorFavoritos {
  static final GestorFavoritos instancia = GestorFavoritos._interno();

  GestorFavoritos._interno();

  final ValueNotifier<Set<String>> favoritos = ValueNotifier<Set<String>>(
    <String>{},
  );
  final ValueNotifier<Set<String>> enProceso = ValueNotifier<Set<String>>(
    <String>{},
  );
  final ValueNotifier<String?> errorCarga = ValueNotifier<String?>(null);

  ServicioFavoritosPaciente _servicio = const ServicioFavoritosPaciente();
  String? _usuarioCargadoId;
  bool _cargado = false;
  Future<void>? _cargaEnCurso;
  int _generacionSesion = 0;
  int _ultimaVersionCarga = 0;
  int _contadorOperaciones = 0;
  final Map<String, int> _tokensEnProcesoPorClave = <String, int>{};
  final List<({Set<String> claves, bool agregar})> _deltasSesion =
      <({Set<String> claves, bool agregar})>[];

  /// Permite inyectar un servicio simulado en pruebas de widgets o unitarias.
  void configurarServicioParaPruebas(ServicioFavoritosPaciente servicio) {
    _servicio = servicio;
  }

  /// Restaura la implementacion por defecto conectada con Supabase.
  void restablecerServicio() {
    _servicio = const ServicioFavoritosPaciente();
  }

  /// Comprueba si un identificador esta marcado como favorito.
  bool esFavorito(String idProfesional) {
    return favoritos.value.contains(idProfesional.trim());
  }

  /// Comprueba si un [Profesional] esta guardado comparando sus claves posibles.
  bool esFavoritoProfesional(Profesional profesional) {
    return esFavorito(profesional.id) ||
        esFavorito(profesional.idProfesionalEfectivo);
  }

  /// Indica si existe una operacion pendiente para este profesional.
  bool estaProcesando(String idProfesional, {String? idAlterno}) {
    final limpio = idProfesional.trim();
    if (enProceso.value.contains(limpio)) return true;
    final alterno = idAlterno?.trim();
    if (alterno != null && alterno.isNotEmpty) {
      return enProceso.value.contains(alterno);
    }
    return false;
  }

  /// Alterna el estado de favorito en memoria (util para pruebas unitarias locales).
  bool alternarFavorito(String idProfesional) {
    final limpio = idProfesional.trim();
    final nuevoConjunto = Set<String>.from(favoritos.value);
    final bool seraFavorito;

    if (nuevoConjunto.contains(limpio)) {
      nuevoConjunto.remove(limpio);
      seraFavorito = false;
    } else {
      nuevoConjunto.add(limpio);
      seraFavorito = true;
    }

    favoritos.value = Set<String>.unmodifiable(nuevoConjunto);
    return seraFavorito;
  }

  /// Carga los favoritos del paciente autenticado y aísla por usuario activo.
  Future<void> cargarFavoritos({
    ServicioFavoritosPaciente? servicio,
    bool forzar = false,
  }) async {
    final servicioEfectivo = servicio ?? _servicio;
    if (!servicioEfectivo.tieneBackendDisponible) {
      return;
    }

    final uid = servicioEfectivo.obtenerUsuarioActualId();
    if (uid == null || uid.isEmpty) {
      limpiar();
      return;
    }

    if (_usuarioCargadoId != uid) {
      _reiniciarEstadoSesion(nuevoUsuarioId: uid);
    } else if (_cargado && !forzar) {
      return;
    }

    if (_cargaEnCurso != null && !forzar) {
      return _cargaEnCurso;
    }

    final generacion = _generacionSesion;
    final versionCarga = ++_ultimaVersionCarga;
    final indiceDeltaInicio = _deltasSesion.length;
    final tarea = _ejecutarCarga(
      servicioEfectivo,
      uid,
      generacion: generacion,
      versionCarga: versionCarga,
      indiceDeltaInicio: indiceDeltaInicio,
    );
    _cargaEnCurso = tarea;
    try {
      await tarea;
    } finally {
      if (identical(_cargaEnCurso, tarea)) {
        _cargaEnCurso = null;
      }
    }
  }

  Future<void> _ejecutarCarga(
    ServicioFavoritosPaciente servicioEfectivo,
    String uidEsperado, {
    required int generacion,
    required int versionCarga,
    required int indiceDeltaInicio,
  }) async {
    try {
      final registros = await servicioEfectivo.listarFavoritos();
      if (_generacionSesion != generacion ||
          _usuarioCargadoId != uidEsperado ||
          servicioEfectivo.obtenerUsuarioActualId() != uidEsperado ||
          versionCarga != _ultimaVersionCarga) {
        return;
      }
      final claves = <String>{};
      for (final registro in registros) {
        claves.addAll(registro.clavesCompatibles);
      }
      if (indiceDeltaInicio < _deltasSesion.length) {
        for (final delta in _deltasSesion.sublist(indiceDeltaInicio)) {
          if (delta.agregar) {
            claves.addAll(delta.claves);
          } else {
            claves.removeAll(delta.claves);
          }
        }
      }
      favoritos.value = Set<String>.unmodifiable(claves);
      _cargado = true;
      errorCarga.value = null;
    } catch (error) {
      if (_generacionSesion == generacion &&
          _usuarioCargadoId == uidEsperado &&
          servicioEfectivo.obtenerUsuarioActualId() == uidEsperado &&
          versionCarga == _ultimaVersionCarga) {
        errorCarga.value = ServicioFavoritosPaciente.explicarError(error);
      }
    }
  }

  /// Persiste guardar o quitar favorito evitando duplicados y revirtiendo en fallo.
  Future<ResultadoAlternarFavorito> alternarFavoritoPersistente({
    required String idProfesional,
    String? idAlterno,
    ServicioFavoritosPaciente? servicio,
  }) async {
    final servicioEfectivo = servicio ?? _servicio;
    final limpio = idProfesional.trim();
    final alterno = idAlterno?.trim();
    if (limpio.isEmpty) {
      return const ResultadoAlternarFavorito.error(
        'No se identificó al profesional seleccionado.',
      );
    }

    if (!servicioEfectivo.tieneBackendDisponible) {
      return const ResultadoAlternarFavorito.error(
        'No hay conexión con el servidor para guardar tus favoritos.',
      );
    }

    final uid = servicioEfectivo.obtenerUsuarioActualId();
    if (uid == null || uid.isEmpty) {
      return const ResultadoAlternarFavorito.error(
        'Inicia sesión con tu cuenta de paciente para guardar favoritos.',
      );
    }

    // Si cambio de cuenta sin recarga previa, aislar antes de operar.
    if (_usuarioCargadoId != null && _usuarioCargadoId != uid) {
      _reiniciarEstadoSesion(nuevoUsuarioId: uid);
    } else {
      _usuarioCargadoId = uid;
    }

    if (estaProcesando(limpio, idAlterno: alterno)) {
      return const ResultadoAlternarFavorito.ignorado();
    }

    final clavesBloqueo = <String>{
      limpio,
      if (alterno != null && alterno.isNotEmpty) alterno,
    };

    final eraFavorito =
        esFavorito(limpio) || (alterno != null && esFavorito(alterno));
    final idObjetivo = (alterno != null && alterno.isNotEmpty)
        ? alterno
        : limpio;
    final generacion = _generacionSesion;
    final tokenOperacion = ++_contadorOperaciones;

    for (final clave in clavesBloqueo) {
      _tokensEnProcesoPorClave[clave] = tokenOperacion;
    }
    enProceso.value = Set<String>.unmodifiable(_tokensEnProcesoPorClave.keys);

    try {
      final registro = eraFavorito
          ? await servicioEfectivo.quitarFavorito(idObjetivo)
          : await servicioEfectivo.agregarFavorito(idObjetivo);

      // Verifica que siga siendo la misma sesion antes de aplicar el estado.
      if (_generacionSesion != generacion ||
          servicioEfectivo.obtenerUsuarioActualId() != uid ||
          _usuarioCargadoId != uid) {
        return const ResultadoAlternarFavorito.ignorado();
      }

      final siguiente = Set<String>.from(favoritos.value);
      final clavesRegistro = <String>{
        ...clavesBloqueo,
        ...registro.clavesCompatibles,
      };
      if (eraFavorito) {
        siguiente.removeAll(clavesRegistro);
      } else {
        siguiente.addAll(clavesRegistro);
      }
      _deltasSesion.add((claves: clavesRegistro, agregar: !eraFavorito));
      favoritos.value = Set<String>.unmodifiable(siguiente);
      errorCarga.value = null;
      return ResultadoAlternarFavorito.exito(esFavorito: !eraFavorito);
    } catch (error) {
      if (_generacionSesion != generacion ||
          servicioEfectivo.obtenerUsuarioActualId() != uid ||
          _usuarioCargadoId != uid) {
        return const ResultadoAlternarFavorito.ignorado();
      }
      return ResultadoAlternarFavorito.error(
        ServicioFavoritosPaciente.explicarError(error),
      );
    } finally {
      if (_generacionSesion == generacion) {
        for (final clave in clavesBloqueo) {
          if (_tokensEnProcesoPorClave[clave] == tokenOperacion) {
            _tokensEnProcesoPorClave.remove(clave);
          }
        }
        enProceso.value = Set<String>.unmodifiable(
          _tokensEnProcesoPorClave.keys,
        );
      }
    }
  }

  void _reiniciarEstadoSesion({String? nuevoUsuarioId}) {
    favoritos.value = const <String>{};
    enProceso.value = const <String>{};
    errorCarga.value = null;
    _usuarioCargadoId = nuevoUsuarioId;
    _cargado = false;
    _cargaEnCurso = null;
    _generacionSesion++;
    _ultimaVersionCarga = 0;
    _deltasSesion.clear();
    _tokensEnProcesoPorClave.clear();
  }

  /// Limpia los favoritos y estado en memoria (util para cierre de sesion y pruebas).
  void limpiar() {
    _reiniciarEstadoSesion();
  }
}
