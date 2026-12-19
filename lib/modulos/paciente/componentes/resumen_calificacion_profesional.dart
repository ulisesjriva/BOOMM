import 'package:flutter/material.dart';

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
    return total == 1 ? '1 calificación' : '$total calificaciones';
  }

  @override
  Widget build(BuildContext context) {
    final total = cantidad ?? 0;
    final tieneValoraciones = !errorCarga && promedio != null && total > 0;
    final String texto;
    final String etiquetaSemantica;

    if (errorCarga) {
      texto = 'Calificaciones no disponibles';
      etiquetaSemantica = 'No se pudieron cargar las calificaciones';
    } else if (tieneValoraciones) {
      final textoPromedio = formatearPromedio(promedio!);
      final textoCantidad = formatearCantidad(total);
      texto = '$textoPromedio · $textoCantidad';
      etiquetaSemantica = '$textoPromedio de 5 estrellas, $textoCantidad';
    } else {
      texto = 'Aún sin calificaciones';
      etiquetaSemantica = 'Aún sin calificaciones';
    }

    final IconData icono;
    final Color colorIcono;
    if (errorCarga) {
      icono = Icons.error_outline_rounded;
      colorIcono = TemaPsicobloom.colorTextoSecundario;
    } else if (tieneValoraciones) {
      icono = Icons.star_rounded;
      colorIcono = const Color(0xFFFACC15);
    } else {
      icono = Icons.star_outline_rounded;
      colorIcono = TemaPsicobloom.colorTextoSecundario;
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
                    ? TemaPsicobloom.colorTexto
                    : TemaPsicobloom.colorTextoSecundario,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
