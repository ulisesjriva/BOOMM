import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';

/// Temas visuales claros disponibles en PsicoBloom (todos con contraste WCAG AA).
enum TemaAparienciaPsicobloom {
  clasico,
  verdePastel,
  azulBlanco,
  blancoNaranja,
}

/// Controlador global de apariencia de PsicoBloom.
/// Aisla la apariencia por usuario autenticado y restablece siempre al tema
/// Clasico al cerrar sesion o cuando no existe una cuenta activa.
class ControladorTemaPsicobloom
    extends ValueNotifier<TemaAparienciaPsicobloom> {
  static const String _claveLegadaGlobal = 'psicobloom_apariencia_v2';
  static const String _prefijoClavePorUsuario =
      'psicobloom_apariencia_usuario_';

  static final ControladorTemaPsicobloom instancia =
      ControladorTemaPsicobloom._interno();

  ControladorTemaPsicobloom._interno()
    : super(TemaAparienciaPsicobloom.clasico);

  String? _usuarioActivoId;
  int _epocaSesion = 0;

  String? get usuarioActivoId => _usuarioActivoId;

  static String _claveUsuario(String usuarioId) =>
      '$_prefijoClavePorUsuario${usuarioId.trim()}';

  /// Inicializa la apariencia segun si existe un usuario autenticado.
  /// Sin sesion activa, siempre muestra el tema Clasico oficial de PsicoBloom.
  Future<void> inicializar({String? usuarioId}) async {
    final idLimpio = usuarioId?.trim() ?? '';
    if (idLimpio.isEmpty) {
      restablecerAClasicoAlCerrarSesion();
      return;
    }
    await cargarParaUsuario(idLimpio);
  }

  /// Carga la preferencia visual del usuario autenticado (o Clasico por defecto).
  Future<void> cargarParaUsuario(String usuarioId) async {
    final idLimpio = usuarioId.trim();
    if (idLimpio.isEmpty) {
      restablecerAClasicoAlCerrarSesion();
      return;
    }
    final epocaLocal = ++_epocaSesion;
    _usuarioActivoId = idLimpio;
    try {
      final preferencias = await SharedPreferences.getInstance();
      if (_epocaSesion != epocaLocal) {
        // Se cerro sesion o cambio de usuario mientras se leia el disco.
        return;
      }
      final valorGuardado = preferencias.getString(_claveUsuario(idLimpio));
      final apariencia = parsearApariencia(valorGuardado);
      if (apariencia != value) {
        value = apariencia;
      }
    } catch (_) {
      // En entornos de prueba sin almacenamiento nativo conserva el valor en memoria.
    }
  }

  /// Actualiza la apariencia activa y la guarda asociada al usuario en sesion.
  Future<void> cambiarApariencia(
    TemaAparienciaPsicobloom nuevaApariencia,
  ) async {
    if (value != nuevaApariencia) {
      value = nuevaApariencia;
    }
    final idActivo = _usuarioActivoId;
    if (idActivo == null || idActivo.isEmpty) {
      return;
    }
    final epocaLocal = _epocaSesion;
    try {
      final preferencias = await SharedPreferences.getInstance();
      if (_epocaSesion != epocaLocal) return;
      await preferencias.setString(
        _claveUsuario(idActivo),
        serializarApariencia(nuevaApariencia),
      );
    } catch (_) {
      // Mantiene el cambio en memoria si el almacenamiento local no responde.
    }
  }

  /// Restablece de inmediato el tema Clasico al cerrar sesion o salir de la cuenta.
  void restablecerAClasicoAlCerrarSesion() {
    _epocaSesion++;
    _usuarioActivoId = null;
    if (value != TemaAparienciaPsicobloom.clasico) {
      value = TemaAparienciaPsicobloom.clasico;
    }
    unawaited(_limpiarClaveLegadaGlobal());
  }

  Future<void> _limpiarClaveLegadaGlobal() async {
    try {
      final preferencias = await SharedPreferences.getInstance();
      await preferencias.remove(_claveLegadaGlobal);
    } catch (_) {
      // Mantiene el restablecimiento en memoria aunque no exista plugin nativo.
    }
  }

  /// Restablece el tema en memoria (util en pruebas automatizadas).
  void restablecerParaPruebas({
    TemaAparienciaPsicobloom apariencia = TemaAparienciaPsicobloom.clasico,
    String? usuarioId,
  }) {
    _epocaSesion++;
    _usuarioActivoId = usuarioId;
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
    final en = TraduccionesPsicobloom.esInglesActivo;
    switch (apariencia) {
      case TemaAparienciaPsicobloom.clasico:
        return en ? 'Classic' : 'Clásico';
      case TemaAparienciaPsicobloom.verdePastel:
        return en ? 'Pastel Green' : 'Verde pastel';
      case TemaAparienciaPsicobloom.azulBlanco:
        return en ? 'Blue & White' : 'Azul y blanco';
      case TemaAparienciaPsicobloom.blancoNaranja:
        return en ? 'White & Orange' : 'Blanco y naranja';
    }
  }

  static String descripcionApariencia(TemaAparienciaPsicobloom apariencia) {
    final en = TraduccionesPsicobloom.esInglesActivo;
    switch (apariencia) {
      case TemaAparienciaPsicobloom.clasico:
        return en
            ? 'Original PsicoBloom palette in soft lavender and mint tones.'
            : 'Paleta original de PsicoBloom en tonos lavanda y menta suave.';
      case TemaAparienciaPsicobloom.verdePastel:
        return en
            ? 'Mint, sage, and olive tones over warm luminous cream surfaces.'
            : 'Estilo menta, salvia y oliva sobre fondos crema luminosos.';
      case TemaAparienciaPsicobloom.azulBlanco:
        return en
            ? 'Clean white background with calm, high-legibility blue accents.'
            : 'Fondo blanco limpio con tonos azules serenos de alta legibilidad.';
      case TemaAparienciaPsicobloom.blancoNaranja:
        return en
            ? 'Warm white surfaces with terracotta orange and soft peach accents.'
            : 'Fondo blanco cálido con acentos naranja terracota y durazno suave.';
    }
  }
}
