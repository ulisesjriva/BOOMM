import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Abre un dialogo flotante independiente a nivel de pantalla sobre la pestana
/// Mapa, centrado y dimensionado segun el area segura disponible sin quedar
/// limitado por el rectangulo del mapa.
Future<void> mostrarDialogoSeleccionMapa({
  required BuildContext context,
  required Widget Function(
    BuildContext dialogoContext,
    VoidCallback cerrarDialogo,
  )
  constructorContenido,
}) {
  return showDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierColor: Colors.black.withValues(alpha: 0.20),
    builder: (dialogoContext) {
      final media = MediaQuery.of(dialogoContext);
      final tamano = media.size;
      final rellenoSeguro = media.padding + media.viewInsets;
      final anchoSeguro = (tamano.width - rellenoSeguro.horizontal).clamp(
        260.0,
        tamano.width,
      );
      final altoSeguro = (tamano.height - rellenoSeguro.vertical).clamp(
        280.0,
        tamano.height,
      );
      final anchoMaximo = math
          .min(anchoSeguro - 24.0, 440.0)
          .clamp(260.0, 440.0);
      final altoMaximo = (altoSeguro * 0.78).clamp(260.0, 680.0);

      void cerrar() {
        if (dialogoContext.mounted) {
          Navigator.of(dialogoContext, rootNavigator: true).maybePop();
        }
      }

      return SafeArea(
        child: Dialog(
          key: const Key('dialogoFlotanteSeleccionMapa'),
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          shadowColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 20,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: anchoMaximo,
              maxHeight: altoMaximo,
            ),
            child: VentanaFlotanteSeleccionMapa(
              child: constructorContenido(dialogoContext, cerrar),
            ),
          ),
        ),
      );
    },
  );
}

/// Superficie flotante lavanda muy clara y ligeramente translucida para el
/// dialogo de seleccion del mapa. Aplica la transparencia unicamente al fondo
/// para conservar nitidez total en fotos, textos, estrellas y botones.
class VentanaFlotanteSeleccionMapa extends StatelessWidget {
  final Widget child;
  final Key? claveContenedor;
  final double opacidadFondo;

  const VentanaFlotanteSeleccionMapa({
    super.key,
    required this.child,
    this.claveContenedor,
    this.opacidadFondo = 0.87,
  });

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final colorBase = Color.alphaBlend(
      paleta.colorLavanda.withValues(alpha: 0.36),
      paleta.colorSuperficie,
    );
    final fondoTransluz = colorBase.withValues(alpha: opacidadFondo);

    return DecoratedBox(
      key: claveContenedor ?? const Key('ventanaFlotanteSeleccionMapa'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: paleta.colorPrincipalOscuro.withValues(alpha: 0.18),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: fondoTransluz,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: paleta.colorPrincipal.withValues(alpha: 0.24),
                width: 1.2,
              ),
            ),
            child: Material(type: MaterialType.transparency, child: child),
          ),
        ),
      ),
    );
  }
}
