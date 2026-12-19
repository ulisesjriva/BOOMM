import 'package:flutter/foundation.dart';

import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/repositorios/repositorio_profesionales_supabase.dart';

import '../modelos/calificacion_profesional.dart';
import '../modelos/cita_paciente.dart';
import '../servicios/servicio_calificaciones_paciente.dart';

class ControladorCalificacionesPaciente extends ChangeNotifier {
  ControladorCalificacionesPaciente({ServicioCalificacionesPaciente? servicio})
    : _servicio = servicio ?? const ServicioCalificacionesPaciente();

  final ServicioCalificacionesPaciente _servicio;

  EstadoCalificacionesPaciente _estado = EstadoCalificacionesPaciente.vacio;
  String? _idUsuarioSesion;
  int _epoca = 0;

  bool _estaCargando = false;
  bool _estaEnviando = false;
  String? _idCitaEnEnvio;
  String? _errorCarga;
  String? _errorEnvio;

  EstadoCalificacionesPaciente get estado => _estado;
  bool get estaCargando => _estaCargando;
  bool get estaEnviando => _estaEnviando;
  String? get idCitaEnEnvio => _idCitaEnEnvio;
  String? get errorCarga => _errorCarga;
  String? get errorEnvio => _errorEnvio;

  void _reiniciarPorCambioSesion(String? nuevoUsuario) {
    _epoca++;
    _idUsuarioSesion = nuevoUsuario;
    _estado = EstadoCalificacionesPaciente.vacio;
    _estaCargando = false;
    _estaEnviando = false;
    _idCitaEnEnvio = null;
    _errorCarga = null;
    _errorEnvio = null;
  }

  /// Verifica si cambio la sesion activa y limpia datos previos para no mezclar cuentas.
  bool sincronizarSesion() {
    final usuarioActual = _servicio.obtenerIdUsuarioActual();
    if (usuarioActual != _idUsuarioSesion) {
      _reiniciarPorCambioSesion(usuarioActual);
      notifyListeners();
      return true;
    }
    return false;
  }

  void limpiarSesion() {
    _reiniciarPorCambioSesion(null);
    notifyListeners();
  }

  CalificacionProfesionalPaciente? calificacionDeProfesional(
    String idProfesional,
  ) {
    if (_errorCarga != null) {
      return null;
    }
    return _estado.paraProfesional(idProfesional);
  }

  bool esCitaCalificable(CitaPaciente cita) {
    if (_errorCarga != null) {
      return false;
    }
    return _estado.esCitaCalificable(cita.idProfesional, cita.idCita);
  }

  Future<void> cargarCalificacionesPropias() async {
    final usuarioInicio = _servicio.obtenerIdUsuarioActual();
    if (usuarioInicio != _idUsuarioSesion) {
      _reiniciarPorCambioSesion(usuarioInicio);
    }

    if (usuarioInicio == null) {
      _errorCarga = TraduccionesPsicobloom.tr(
        'Debes iniciar sesión como paciente para consultar tus calificaciones.',
        'You must sign in as a patient to view your ratings.',
      );
      _estaCargando = false;
      notifyListeners();
      return;
    }

    final epocaCaptura = ++_epoca;
    _estaCargando = true;
    _errorCarga = null;
    notifyListeners();

    try {
      final nuevoEstado = await _servicio.listarCalificacionesPropias();
      if (_epoca != epocaCaptura ||
          _servicio.obtenerIdUsuarioActual() != usuarioInicio) {
        return;
      }
      _estado = nuevoEstado;
      _errorCarga = null;
    } on ErrorCalificacionesPaciente catch (error) {
      if (_epoca != epocaCaptura ||
          _servicio.obtenerIdUsuarioActual() != usuarioInicio) {
        return;
      }
      _errorCarga = error.mensaje;
    } catch (_) {
      if (_epoca != epocaCaptura ||
          _servicio.obtenerIdUsuarioActual() != usuarioInicio) {
        return;
      }
      _errorCarga = TraduccionesPsicobloom.tr(
        'No se pudo consultar tus calificaciones. Inténtalo nuevamente.',
        'Could not load your ratings. Please try again.',
      );
    } finally {
      if (_epoca == epocaCaptura &&
          _servicio.obtenerIdUsuarioActual() == usuarioInicio) {
        _estaCargando = false;
        notifyListeners();
      }
    }
  }

  Future<ResultadoEnvioCalificacion?> enviarCalificacion({
    required String idCita,
    required int estrellas,
  }) async {
    if (_estaEnviando) {
      return null;
    }

    final usuarioInicio = _servicio.obtenerIdUsuarioActual();
    if (usuarioInicio != _idUsuarioSesion) {
      _reiniciarPorCambioSesion(usuarioInicio);
      notifyListeners();
    }
    if (usuarioInicio == null) {
      _errorEnvio = TraduccionesPsicobloom.tr(
        'Debes iniciar sesión como paciente para enviar una calificación.',
        'You must sign in as a patient to submit a rating.',
      );
      notifyListeners();
      return null;
    }

    final epocaCaptura = _epoca;
    final idLimpio = idCita.trim();
    _estaEnviando = true;
    _idCitaEnEnvio = idLimpio;
    _errorEnvio = null;
    notifyListeners();

    try {
      final resultado = await _servicio.calificarCita(
        idCita: idLimpio,
        estrellas: estrellas,
      );
      if (_epoca != epocaCaptura ||
          _servicio.obtenerIdUsuarioActual() != usuarioInicio) {
        return null;
      }
      _estaEnviando = false;
      _idCitaEnEnvio = null;
      _errorEnvio = null;
      notifyListeners();

      await cargarCalificacionesPropias();
      RepositorioProfesionalesSupabase.notificarActualizacionCalificaciones();
      return resultado;
    } on ErrorCalificacionesPaciente catch (error) {
      if (_epoca != epocaCaptura ||
          _servicio.obtenerIdUsuarioActual() != usuarioInicio) {
        return null;
      }
      _estaEnviando = false;
      _idCitaEnEnvio = null;
      _errorEnvio = error.mensaje;
      notifyListeners();

      if (error.esCitaYaCalificada) {
        await cargarCalificacionesPropias();
      }
      return null;
    } catch (_) {
      if (_epoca != epocaCaptura ||
          _servicio.obtenerIdUsuarioActual() != usuarioInicio) {
        return null;
      }
      _estaEnviando = false;
      _idCitaEnEnvio = null;
      _errorEnvio = TraduccionesPsicobloom.tr(
        'No se pudo guardar tu calificación. Inténtalo nuevamente.',
        'Could not save your rating. Please try again.',
      );
      notifyListeners();
      return null;
    }
  }
}
