import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Controlador global de apariencia de PsicoBloom.
/// Permite alternar entre Modo claro, Noche PsicoBloom (oscuro suave) y
/// Automático del sistema, persistiendo la elección localmente.
class ControladorTemaPsicobloom extends ValueNotifier<ThemeMode> {
  static const String _clavePreferenciaTema = 'psicobloom_modo_tema_v1';

  static final ControladorTemaPsicobloom instancia =
      ControladorTemaPsicobloom._interno();

  ControladorTemaPsicobloom._interno() : super(ThemeMode.light);

  bool _inicializado = false;

  /// Carga la preferencia guardada en el dispositivo si existe.
  Future<void> inicializar() async {
    if (_inicializado) return;
    _inicializado = true;
    try {
      final preferencias = await SharedPreferences.getInstance();
      final valorGuardado = preferencias.getString(_clavePreferenciaTema);
      final modo = parsearModo(valorGuardado);
      if (modo != value) {
        value = modo;
      }
    } catch (_) {
      // En entornos de prueba o sin plugin nativo conserva el valor en memoria.
    }
  }

  /// Actualiza el modo de tema activo y persiste la selección en disco.
  Future<void> cambiarModo(ThemeMode nuevoModo) async {
    if (value != nuevoModo) {
      value = nuevoModo;
    }
    try {
      final preferencias = await SharedPreferences.getInstance();
      await preferencias.setString(
        _clavePreferenciaTema,
        serializarModo(nuevoModo),
      );
    } catch (_) {
      // Mantiene el cambio en memoria si el almacenamiento local no responde.
    }
  }

  /// Restablece el modo claro en memoria (útil en pruebas automatizadas).
  void restablecerParaPruebas({ThemeMode modo = ThemeMode.light}) {
    _inicializado = false;
    value = modo;
  }

  static String serializarModo(ThemeMode modo) {
    switch (modo) {
      case ThemeMode.light:
        return 'claro';
      case ThemeMode.dark:
        return 'oscuro';
      case ThemeMode.system:
        return 'sistema';
    }
  }

  static ThemeMode parsearModo(String? valor) {
    switch (valor?.trim().toLowerCase()) {
      case 'oscuro':
        return ThemeMode.dark;
      case 'sistema':
        return ThemeMode.system;
      case 'claro':
      default:
        return ThemeMode.light;
    }
  }

  static String etiquetaModo(ThemeMode modo) {
    switch (modo) {
      case ThemeMode.system:
        return 'Automático del sistema';
      case ThemeMode.light:
        return 'Modo claro';
      case ThemeMode.dark:
        return 'Noche PsicoBloom';
    }
  }

  static String descripcionModo(ThemeMode modo) {
    switch (modo) {
      case ThemeMode.system:
        return 'Se adapta automáticamente a la configuración de tu dispositivo.';
      case ThemeMode.light:
        return 'Fondo luminoso en lavanda suave y blanco para lectura diurna.';
      case ThemeMode.dark:
        return 'Paleta nocturna suave en pizarra, lavanda y menta para descansar la vista.';
    }
  }
}
