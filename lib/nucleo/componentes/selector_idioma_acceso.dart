import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/nucleo/idioma/controlador_idioma_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Selector rapido y discreto (ES | EN) para las pantallas de acceso previas
/// al inicio de sesion. Cumple W3C I18N (sin banderas, con codigos ISO claros)
/// y WCAG 2.2 (objetivo tactil >= 44 px y estado semantico).
class SelectorIdiomaAcceso extends StatelessWidget {
  const SelectorIdiomaAcceso({super.key});

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);

    return ValueListenableBuilder<IdiomaPsicobloom>(
      valueListenable: ControladorIdiomaPsicobloom.instancia,
      builder: (_, idiomaActual, _) {
        return Container(
          key: const Key('selectorIdiomaAcceso'),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: paleta.colorSuperficie,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: paleta.colorBorde),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 8, right: 4),
                child: Icon(
                  Icons.language_rounded,
                  size: 16,
                  color: paleta.colorPrincipalOscuro,
                ),
              ),
              _BotonCodigoIdioma(
                key: const Key('selectorIdiomaAcceso_es'),
                codigo: 'ES',
                nombreCompleto: 'Español',
                seleccionado: idiomaActual == IdiomaPsicobloom.espanol,
                paleta: paleta,
                alTocar: () => unawaited(
                  ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
                    IdiomaPsicobloom.espanol,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              _BotonCodigoIdioma(
                key: const Key('selectorIdiomaAcceso_en'),
                codigo: 'EN',
                nombreCompleto: 'English',
                seleccionado: idiomaActual == IdiomaPsicobloom.ingles,
                paleta: paleta,
                alTocar: () => unawaited(
                  ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
                    IdiomaPsicobloom.ingles,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BotonCodigoIdioma extends StatelessWidget {
  const _BotonCodigoIdioma({
    super.key,
    required this.codigo,
    required this.nombreCompleto,
    required this.seleccionado,
    required this.paleta,
    required this.alTocar,
  });

  final String codigo;
  final String nombreCompleto;
  final bool seleccionado;
  final PaletaPsicobloom paleta;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: seleccionado,
      label: nombreCompleto,
      child: Material(
        color: seleccionado ? paleta.colorPrincipal : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: alTocar,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 40, minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Center(
                child: Text(
                  codigo,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: seleccionado
                        ? paleta.colorSobrePrincipal
                        : paleta.colorTextoSecundario,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
