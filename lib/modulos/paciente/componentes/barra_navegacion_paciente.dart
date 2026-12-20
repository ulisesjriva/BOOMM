import 'package:flutter/material.dart';

import '../../../nucleo/idioma/traducciones_psicobloom.dart';
import '../../../nucleo/tema/tema_psicobloom.dart';

/// Barra de navegacion inferior para las pantallas del paciente en PsicoBloom.
/// Mantiene las cinco opciones del boceto aprobado con indicador visual
/// de pestana activa.
class BarraNavegacionPaciente extends StatelessWidget {
  final int indiceSeleccionado;
  final ValueChanged<int> alCambiarPestana;

  const BarraNavegacionPaciente({
    super.key,
    required this.indiceSeleccionado,
    required this.alCambiarPestana,
  });

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    return Material(
      color: paleta.colorSuperficie,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: paleta.colorBorde.withValues(alpha: 0.6),
              width: 1.0,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: paleta.colorTexto.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 8.0),
            child: Row(
              children: [
                _construirBotonPestana(
                  context: context,
                  indice: 0,
                  iconoActivo: Icons.home_rounded,
                  iconoInactivo: Icons.home_outlined,
                  etiqueta: context.tr('Inicio', 'Home'),
                ),
                _construirBotonPestana(
                  context: context,
                  indice: 1,
                  iconoActivo: Icons.search_rounded,
                  iconoInactivo: Icons.search_rounded,
                  etiqueta: context.tr('Buscar', 'Search'),
                ),
                _construirBotonPestana(
                  context: context,
                  indice: 2,
                  iconoActivo: Icons.map_rounded,
                  iconoInactivo: Icons.map_outlined,
                  etiqueta: context.tr('Mapa', 'Map'),
                ),
                _construirBotonPestana(
                  context: context,
                  indice: 3,
                  iconoActivo: Icons.calendar_month_rounded,
                  iconoInactivo: Icons.calendar_today_outlined,
                  etiqueta: context.tr('Citas', 'Visits'),
                ),
                _construirBotonPestana(
                  context: context,
                  indice: 4,
                  iconoActivo: Icons.person_rounded,
                  iconoInactivo: Icons.person_outline_rounded,
                  etiqueta: context.tr('Perfil', 'Profile'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _construirBotonPestana({
    required BuildContext context,
    required int indice,
    required IconData iconoActivo,
    required IconData iconoInactivo,
    required String etiqueta,
  }) {
    final paleta = TemaPsicobloom.paleta(context);
    final bool esActiva = indice == indiceSeleccionado;
    final Color colorActual = esActiva
        ? paleta.colorPrincipal
        : paleta.colorTextoSecundario;

    return Expanded(
      child: Semantics(
        button: true,
        selected: esActiva,
        label: etiqueta,
        child: InkWell(
          onTap: () => alCambiarPestana(indice),
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 4.0,
                vertical: 4.0,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    esActiva ? iconoActivo : iconoInactivo,
                    color: colorActual,
                    size: 24,
                  ),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      etiqueta,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: colorActual,
                        fontSize: 12,
                        fontWeight: esActiva
                            ? FontWeight.bold
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  // Punto indicador de la pestana activa segun el boceto
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: esActiva
                          ? paleta.colorPrincipal
                          : Colors.transparent,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
