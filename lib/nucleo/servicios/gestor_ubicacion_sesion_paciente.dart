import 'package:flutter/foundation.dart';

/// Gestiona el estado de consentimiento y preferencia de ubicacion del paciente
/// durante la sesion activa.
///
/// Regla UX:
/// - Al iniciar una nueva sesion de paciente, pregunta una vez si desea activar
///   la ubicacion para encontrar especialistas cercanos.
/// - El usuario puede activar o desactivar la ubicacion comodamente en
///   cualquier momento desde el Mapa o desde Ajustes.
/// - Al cerrar sesion, el estado se reinicia para volver a consultar en la
///   siguiente sesion.
class GestorUbicacionSesionPaciente {
  GestorUbicacionSesionPaciente._();

  static final GestorUbicacionSesionPaciente instancia =
      GestorUbicacionSesionPaciente._();

  /// Preferencia activa en la sesion: `true` si el paciente habilito ubicacion,
  /// `false` si la denego o la desactivo manualmente.
  final ValueNotifier<bool> ubicacionHabilitada = ValueNotifier<bool>(true);

  bool _yaSePreguntoEnSesion = false;

  bool get yaSePreguntoEnSesion => _yaSePreguntoEnSesion;

  void marcarPreguntaRealizada({required bool habilitada}) {
    _yaSePreguntoEnSesion = true;
    ubicacionHabilitada.value = habilitada;
  }

  void establecerHabilitada(bool habilitada) {
    _yaSePreguntoEnSesion = true;
    ubicacionHabilitada.value = habilitada;
  }

  void reiniciarSesion() {
    _yaSePreguntoEnSesion = false;
    ubicacionHabilitada.value = true;
  }
}
