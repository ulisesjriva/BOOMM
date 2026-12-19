import 'package:flutter/material.dart';

import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Muestra el resumen agregado de calificaciones reales de un profesional
/// con formato accesible:
/// - Con valoraciones: "4,7 · 12 calificaciones" (o "5,0 · 1 calificación")
/// - Sin valoraciones confirmadas: "Aún sin calificaciones"
/// - Error de consulta: "Calificaciones no disponibles"
class ResumenCalificacionProfesional extends StatelessWidget {
  const ResumenCalificacionProfesional({
    super.key,
    required this.promedio,
    required this.cantidad,
    this.compacto = false,
    this.centrado = false,
    this.errorCarga = false,
  });

  final double? promedio;
  final int? cantidad;
  final bool compacto;
  final bool centrado;
  final bool errorCarga;

  static String formatearPromedio(double valor) {
    return valor.toStringAsFixed(1).replaceAll('.', ',');
  }

  static String formatearCantidad(int total) {
    return total == 1
        ? TraduccionesPsicobloom.tr('1 calificación', '1 rating')
        : TraduccionesPsicobloom.tr('$total calificaciones', '$total ratings');
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final total = cantidad ?? 0;
    final tieneValoraciones = !errorCarga && promedio != null && total > 0;
    final String texto;
    final String etiquetaSemantica;

    if (errorCarga) {
      texto = context.tr(
        'Calificaciones no disponibles',
        'Ratings unavailable',
      );
      etiquetaSemantica = context.tr(
        'No se pudieron cargar las calificaciones',
        'Could not load ratings',
      );
    } else if (tieneValoraciones) {
      final textoPromedio = formatearPromedio(promedio!);
      final textoCantidad = formatearCantidad(total);
      texto = '$textoPromedio · $textoCantidad';
      etiquetaSemantica = context.tr(
        '$textoPromedio de 5 estrellas, $textoCantidad',
        '$textoPromedio out of 5 stars, $textoCantidad',
      );
    } else {
      texto = context.tr('Aún sin calificaciones', 'No ratings yet');
      etiquetaSemantica = texto;
    }

    final IconData icono;
    final Color colorIcono;
    if (errorCarga) {
      icono = Icons.error_outline_rounded;
      colorIcono = paleta.colorTextoSecundario;
    } else if (tieneValoraciones) {
      icono = Icons.star_rounded;
      colorIcono = const Color(0xFFFACC15);
    } else {
      icono = Icons.star_outline_rounded;
      colorIcono = paleta.colorTextoSecundario;
    }

    return Semantics(
      label: etiquetaSemantica,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: centrado
            ? MainAxisAlignment.center
            : MainAxisAlignment.start,
        children: [
          Icon(icono, size: compacto ? 15 : 17, color: colorIcono),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              texto,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: centrado ? TextAlign.center : TextAlign.start,
              style: TextStyle(
                fontSize: compacto ? 12 : 13,
                fontWeight: tieneValoraciones
                    ? FontWeight.w600
                    : FontWeight.w500,
                color: tieneValoraciones
                    ? paleta.colorTexto
                    : paleta.colorTextoSecundario,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
