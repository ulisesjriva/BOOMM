import 'dart:ui';

import 'package:flutter/material.dart';

import '../tema/tema_psicobloom.dart';

/// Comportamiento global de desplazamiento que habilita el gesto de arrastrar
/// (incluido estirar desde el inicio para recargar) en pantallas táctiles,
/// ratón y panel táctil.
class ComportamientoDesplazamientoBloom extends MaterialScrollBehavior {
  const ComportamientoDesplazamientoBloom();

  @override
  Set<PointerDeviceKind> get dragDevices => const <PointerDeviceKind>{
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
  };
}

/// Envoltorio estándar de recarga por deslizamiento vertical (pull-to-refresh)
/// alineado con Material 3 y la identidad visual de PsicoBloom.
class ContenedorRecargaBloom extends StatelessWidget {
  const ContenedorRecargaBloom({
    super.key,
    required this.alRecargar,
    required this.child,
    this.desplazamientoIndicador = 36.0,
  });

  final Future<void> Function() alRecargar;
  final Widget child;
  final double desplazamientoIndicador;

  /// Física recomendada para que todas las pestañas permitan estirar y recargar
  /// desde el inicio incluso cuando la lista tiene pocos elementos o está vacía.
  static const ScrollPhysics fisicaDesplazamiento =
      AlwaysScrollableScrollPhysics();

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: TemaPsicobloom.colorPrincipal,
      backgroundColor: TemaPsicobloom.colorSuperficie,
      strokeWidth: 2.6,
      displacement: desplazamientoIndicador,
      onRefresh: alRecargar,
      child: child,
    );
  }
}
