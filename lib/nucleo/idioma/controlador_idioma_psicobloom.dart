import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Idiomas soportados oficialmente por PsicoBloom.
/// Espanol es el idioma original por defecto; Ingles es el estandar internacional.
enum IdiomaPsicobloom { espanol, ingles }

/// Controlador global de idioma de PsicoBloom.
///
/// Sigue los estandares W3C I18N y UX:
/// - Persiste el idioma elegido en el dispositivo (`SharedPreferences`).
/// - Conserva el idioma al cerrar sesion para que una persona angloparlante no
///   pierda su idioma al volver a la pantalla de acceso (donde ademas tiene un
///   selector rapido ES | EN).
/// - Alimenta `MaterialApp.locale` (WCAG 2.2 SC 3.1.1 Language of Page).
class ControladorIdiomaPsicobloom extends ValueNotifier<IdiomaPsicobloom> {
  static const String _clavePreferencia = 'psicobloom_idioma_app_v1';

  static final ControladorIdiomaPsicobloom instancia =
      ControladorIdiomaPsicobloom._interno();

  ControladorIdiomaPsicobloom._interno() : super(IdiomaPsicobloom.espanol);

  bool get esIngles => value == IdiomaPsicobloom.ingles;

  bool get esEspanol => value == IdiomaPsicobloom.espanol;

  Locale get localeActual => obtenerLocale(value);

  String get codigoIso => value == IdiomaPsicobloom.ingles ? 'en' : 'es';

  String get endonimoActual => obtenerEndonimo(value);

  static const List<Locale> localesSoportados = <Locale>[
    Locale('es', 'EC'),
    Locale('es'),
    Locale('en', 'US'),
    Locale('en'),
  ];

  static Locale obtenerLocale(IdiomaPsicobloom idioma) {
    switch (idioma) {
      case IdiomaPsicobloom.espanol:
        return const Locale('es', 'EC');
      case IdiomaPsicobloom.ingles:
        return const Locale('en', 'US');
    }
  }

  /// Endonimo (nombre del idioma en su propia lengua, regla W3C I18N).
  static String obtenerEndonimo(IdiomaPsicobloom idioma) {
    switch (idioma) {
      case IdiomaPsicobloom.espanol:
        return 'Español';
      case IdiomaPsicobloom.ingles:
        return 'English';
    }
  }

  static String obtenerCodigoCorto(IdiomaPsicobloom idioma) {
    switch (idioma) {
      case IdiomaPsicobloom.espanol:
        return 'ES';
      case IdiomaPsicobloom.ingles:
        return 'EN';
    }
  }

  /// Carga el idioma guardado en el dispositivo al iniciar la aplicacion.
  Future<void> inicializar() async {
    try {
      final preferencias = await SharedPreferences.getInstance();
      final guardado = preferencias.getString(_clavePreferencia);
      final idioma = parsearIdioma(guardado);
      if (idioma != value) {
        value = idioma;
      }
    } catch (_) {
      // En pruebas sin almacenamiento nativo conserva el idioma en memoria.
    }
  }

  /// Cambia el idioma activo en vivo y lo persiste en el dispositivo.
  Future<void> cambiarIdioma(IdiomaPsicobloom nuevoIdioma) async {
    if (value != nuevoIdioma) {
      value = nuevoIdioma;
    }
    try {
      final preferencias = await SharedPreferences.getInstance();
      await preferencias.setString(
        _clavePreferencia,
        serializarIdioma(nuevoIdioma),
      );
    } catch (_) {
      // Mantiene el cambio en memoria si el almacenamiento local no responde.
    }
  }

  /// Restablece el idioma en memoria (exclusivo para pruebas automatizadas).
  void restablecerParaPruebas({
    IdiomaPsicobloom idioma = IdiomaPsicobloom.espanol,
  }) {
    value = idioma;
  }

  static String serializarIdioma(IdiomaPsicobloom idioma) {
    return idioma == IdiomaPsicobloom.ingles ? 'en' : 'es';
  }

  static IdiomaPsicobloom parsearIdioma(String? valor) {
    switch (valor?.trim().toLowerCase()) {
      case 'en':
      case 'en_us':
      case 'en-us':
      case 'english':
        return IdiomaPsicobloom.ingles;
      case 'es':
      case 'es_ec':
      case 'es-ec':
      case 'espanol':
      default:
        return IdiomaPsicobloom.espanol;
    }
  }
}
