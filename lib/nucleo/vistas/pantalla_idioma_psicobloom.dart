import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/idioma/controlador_idioma_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Pantalla dedicada para elegir el idioma de PsicoBloom (Español / English).
///
/// Sigue estandares W3C I18N y WCAG 2.2 AA:
/// - Usa endonimos nativos ("Español", "English") sin banderas de paises.
/// - Mantiene objetivos tactiles >= 56 px y contraste WCAG AA en los 4 temas.
/// - Conserva la preferencia en el dispositivo al cerrar sesion.
class PantallaIdiomaPsicobloom extends StatelessWidget {
  const PantallaIdiomaPsicobloom({super.key});

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);

    return ValueListenableBuilder<IdiomaPsicobloom>(
      valueListenable: ControladorIdiomaPsicobloom.instancia,
      builder: (context, idiomaActual, _) {
        final enIngles = idiomaActual == IdiomaPsicobloom.ingles;
        return Scaffold(
          key: const Key('pantallaIdiomaPsicobloom'),
          backgroundColor: paleta.colorFondo,
          appBar: AppBar(title: Text(enIngles ? 'Language' : 'Idioma')),
          body: FondoDecorativoBloom(
            mostrarHojas: false,
            mostrarCorazones: false,
            child: SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: [
                  _construirTarjetaResumen(paleta, idiomaActual, enIngles),
                  const SizedBox(height: 16),
                  Container(
                    key: const Key('tarjetaSelectorIdioma'),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: paleta.colorSuperficie,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: paleta.colorBorde),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: paleta.colorLavanda.withValues(
                                  alpha: 0.8,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.language_rounded,
                                color: paleta.colorPrincipalOscuro,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Semantics(
                                    header: true,
                                    child: Text(
                                      enIngles
                                          ? 'App language'
                                          : 'Idioma de la aplicación',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: paleta.colorPrincipalOscuro,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    ControladorIdiomaPsicobloom.obtenerEndonimo(
                                      idiomaActual,
                                    ),
                                    style: TextStyle(
                                      fontSize: 12.4,
                                      color: paleta.colorTextoSecundario,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _OpcionIdiomaBloom(
                          key: const Key('opcionIdioma_es'),
                          paleta: paleta,
                          idioma: IdiomaPsicobloom.espanol,
                          codigoIso: 'ES',
                          endonimo: 'Español',
                          subtitulo: enIngles
                              ? 'Original language · Spanish (Ecuador)'
                              : 'Idioma original · Español (Ecuador)',
                          seleccionado:
                              idiomaActual == IdiomaPsicobloom.espanol,
                        ),
                        const SizedBox(height: 8),
                        _OpcionIdiomaBloom(
                          key: const Key('opcionIdioma_en'),
                          paleta: paleta,
                          idioma: IdiomaPsicobloom.ingles,
                          codigoIso: 'EN',
                          endonimo: 'English',
                          subtitulo: enIngles
                              ? 'International standard · English (US)'
                              : 'Estándar internacional · Inglés (EE. UU.)',
                          seleccionado: idiomaActual == IdiomaPsicobloom.ingles,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: paleta.colorSuperficieElevada,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: paleta.colorBorde),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: paleta.colorPrincipalOscuro,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            enIngles
                                ? 'Your language choice is saved on this device even when you log out. You can also switch between ES and EN on the welcome screen. Professional bios and clinic addresses remain as written by each specialist.'
                                : 'Tu idioma preferido se guarda en este dispositivo incluso al cerrar sesión. También puedes cambiar entre ES y EN en la pantalla de bienvenida. Las biografías y direcciones de consultorio conservan el texto escrito por cada profesional.',
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.38,
                              color: paleta.colorTextoSecundario,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _construirTarjetaResumen(
    PaletaPsicobloom paleta,
    IdiomaPsicobloom idiomaActual,
    bool enIngles,
  ) {
    final endonimo = ControladorIdiomaPsicobloom.obtenerEndonimo(idiomaActual);
    return Container(
      key: const Key('resumenIdiomaActivo'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: paleta.colorLavanda,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    enIngles
                        ? 'Active language · $endonimo'
                        : 'Idioma activo · $endonimo',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: paleta.colorPrincipalOscuro,
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.verified_outlined,
                      size: 18,
                      color: paleta.colorExito,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'W3C I18N',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: paleta.colorExito,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            enIngles
                ? 'Choose the language you feel most comfortable using'
                : 'Elige el idioma con el que te sientas más cómodo',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            enIngles
                ? 'Navigation, menus, dates, error messages, and AI guidance update immediately.'
                : 'La navegación, los menús, las fechas, los mensajes y la orientación IA se actualizan al instante.',
            style: TextStyle(
              fontSize: 12.8,
              height: 1.35,
              color: paleta.colorTextoSecundario,
            ),
          ),
        ],
      ),
    );
  }
}

class _OpcionIdiomaBloom extends StatelessWidget {
  const _OpcionIdiomaBloom({
    super.key,
    required this.paleta,
    required this.idioma,
    required this.codigoIso,
    required this.endonimo,
    required this.subtitulo,
    required this.seleccionado,
  });

  final PaletaPsicobloom paleta;
  final IdiomaPsicobloom idioma;
  final String codigoIso;
  final String endonimo;
  final String subtitulo;
  final bool seleccionado;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: seleccionado,
      label: '$endonimo ($codigoIso). $subtitulo',
      child: Material(
        color: seleccionado
            ? paleta.colorLavanda.withValues(alpha: 0.65)
            : paleta.colorFondo,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => unawaited(
            ControladorIdiomaPsicobloom.instancia.cambiarIdioma(idioma),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 58),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: seleccionado
                      ? paleta.colorPrincipal
                      : paleta.colorBorde,
                  width: seleccionado ? 1.6 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: seleccionado
                          ? paleta.colorPrincipal
                          : paleta.colorLavanda,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      codigoIso,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: seleccionado
                            ? paleta.colorSobrePrincipal
                            : paleta.colorPrincipalOscuro,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          endonimo,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: paleta.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitulo,
                          style: TextStyle(
                            fontSize: 12,
                            color: paleta.colorTextoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    seleccionado
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    color: seleccionado
                        ? paleta.colorPrincipal
                        : paleta.colorTextoSecundario,
                    size: 22,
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
