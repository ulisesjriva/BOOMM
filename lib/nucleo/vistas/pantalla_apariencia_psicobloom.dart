import 'package:flutter/material.dart';

import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_ajustes_psicobloom.dart';

/// Pantalla dedicada de personalizacion visual ("Colores y tema visual").
/// Accesible directamente desde la seccion "Mi perfil y cuenta" del menu
/// hamburguesa en ambos roles (Paciente y Profesional), sin duplicarse en Ajustes.
class PantallaAparienciaPsicobloom extends StatelessWidget {
  const PantallaAparienciaPsicobloom({super.key});

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);

    return Scaffold(
      key: const Key('pantallaAparienciaPsicobloom'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        title: Text(
          context.tr('Colores y tema visual', 'Colors & visual theme'),
        ),
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              _construirTarjetaVistaPrevia(context, paleta),
              const SizedBox(height: 16),
              const TarjetaSelectorAparienciaBloom(
                key: Key('tarjetaSelectorApariencia'),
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
                        context.tr(
                          'Tu tema se guarda solo para tu cuenta. Al cerrar sesión, la pantalla de acceso vuelve automáticamente al tema Clásico de PsicoBloom.',
                          'Your theme is saved only for your account. When you log out, the welcome screen automatically returns to the Classic PsicoBloom theme.',
                        ),
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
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
  }

  Widget _construirTarjetaVistaPrevia(
    BuildContext context,
    PaletaPsicobloom paleta,
  ) {
    return ValueListenableBuilder<TemaAparienciaPsicobloom>(
      valueListenable: ControladorTemaPsicobloom.instancia,
      builder: (_, apariencia, _) {
        final etiqueta = ControladorTemaPsicobloom.etiquetaApariencia(
          apariencia,
        );
        return Container(
          key: const Key('vistaPreviaTemaActivo'),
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
                        context.tr(
                          'Vista previa · $etiqueta',
                          'Preview · $etiqueta',
                        ),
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
                          'WCAG AA',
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
                context.tr(
                  'Elige la paleta con la que te sientas más cómodo',
                  'Choose the color palette you feel most comfortable with',
                ),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: paleta.colorTexto,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                context.tr(
                  'Los cuatro temas claros mantienen alto contraste para una lectura serena y descansada.',
                  'All four light themes maintain high contrast for calm, comfortable reading.',
                ),
                style: TextStyle(
                  fontSize: 12.8,
                  height: 1.35,
                  color: paleta.colorTextoSecundario,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
