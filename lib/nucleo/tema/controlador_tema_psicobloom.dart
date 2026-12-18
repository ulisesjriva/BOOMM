import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Temas visuales claros disponibles en PsicoBloom (todos con contraste WCAG AA).
enum TemaAparienciaPsicobloom {
  clasico,
  verdePastel,
  azulBlanco,
  blancoNaranja,
}

/// Controlador global de apariencia de PsicoBloom.
/// Permite alternar entre los cuatro temas luminosos y persistir la eleccion
/// localmente en el dispositivo.
class ControladorTemaPsicobloom
    extends ValueNotifier<TemaAparienciaPsicobloom> {
  static const String _clavePreferenciaTema = 'psicobloom_apariencia_v2';

  static final ControladorTemaPsicobloom instancia =
      ControladorTemaPsicobloom._interno();

  ControladorTemaPsicobloom._interno()
    : super(TemaAparienciaPsicobloom.clasico);

  bool _inicializado = false;

  /// Carga la apariencia guardada en el dispositivo si existe.
  Future<void> inicializar() async {
    if (_inicializado) return;
    _inicializado = true;
    try {
      final preferencias = await SharedPreferences.getInstance();
      final valorGuardado = preferencias.getString(_clavePreferenciaTema);
      final apariencia = parsearApariencia(valorGuardado);
      if (apariencia != value) {
        value = apariencia;
      }
    } catch (_) {
      // En entornos de prueba o sin plugin nativo conserva el valor en memoria.
    }
  }

  /// Actualiza la apariencia activa y persiste la seleccion en disco.
  Future<void> cambiarApariencia(
    TemaAparienciaPsicobloom nuevaApariencia,
  ) async {
    if (value != nuevaApariencia) {
      value = nuevaApariencia;
    }
    try {
      final preferencias = await SharedPreferences.getInstance();
      await preferencias.setString(
        _clavePreferenciaTema,
        serializarApariencia(nuevaApariencia),
      );
    } catch (_) {
      // Mantiene el cambio en memoria si el almacenamiento local no responde.
    }
  }

  /// Restablece el tema clasico en memoria (util en pruebas automatizadas).
  void restablecerParaPruebas({
    TemaAparienciaPsicobloom apariencia = TemaAparienciaPsicobloom.clasico,
  }) {
    _inicializado = false;
    value = apariencia;
  }

  static String serializarApariencia(TemaAparienciaPsicobloom apariencia) {
    switch (apariencia) {
      case TemaAparienciaPsicobloom.clasico:
        return 'clasico';
      case TemaAparienciaPsicobloom.verdePastel:
        return 'verde_pastel';
      case TemaAparienciaPsicobloom.azulBlanco:
        return 'azul_blanco';
      case TemaAparienciaPsicobloom.blancoNaranja:
        return 'blanco_naranja';
    }
  }

  static TemaAparienciaPsicobloom parsearApariencia(String? valor) {
    switch (valor?.trim().toLowerCase()) {
      case 'verde_pastel':
        return TemaAparienciaPsicobloom.verdePastel;
      case 'azul_blanco':
        return TemaAparienciaPsicobloom.azulBlanco;
      case 'blanco_naranja':
        return TemaAparienciaPsicobloom.blancoNaranja;
      case 'clasico':
      default:
        return TemaAparienciaPsicobloom.clasico;
    }
  }

  static String etiquetaApariencia(TemaAparienciaPsicobloom apariencia) {
    switch (apariencia) {
      case TemaAparienciaPsicobloom.clasico:
        return 'Clásico';
      case TemaAparienciaPsicobloom.verdePastel:
        return 'Verde pastel';
      case TemaAparienciaPsicobloom.azulBlanco:
        return 'Azul y blanco';
      case TemaAparienciaPsicobloom.blancoNaranja:
        return 'Blanco y naranja';
    }
  }

  static String descripcionApariencia(TemaAparienciaPsicobloom apariencia) {
    switch (apariencia) {
      case TemaAparienciaPsicobloom.clasico:
        return 'Paleta original de PsicoBloom en tonos lavanda y menta suave.';
      case TemaAparienciaPsicobloom.verdePastel:
        return 'Estilo menta, salvia y oliva sobre fondos crema luminosos.';
      case TemaAparienciaPsicobloom.azulBlanco:
        return 'Fondo blanco limpio con tonos azules serenos de alta legibilidad.';
      case TemaAparienciaPsicobloom.blancoNaranja:
        return 'Fondo blanco cálido con acentos naranja terracota y durazno suave.';
    }
  }
}
