import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Pantalla sobria y accesible de apoyo en crisis, lineas de emergencia en
/// Ecuador y garantias de confidencialidad dentro de PsicoBloom.
class PantallaApoyoCrisis extends StatelessWidget {
  const PantallaApoyoCrisis({super.key, this.lanzadorLlamada});

  /// Permite inyectar un manejador en pruebas de widgets sin abrir el marcador nativo.
  final Future<bool> Function(Uri uri)? lanzadorLlamada;

  Future<void> _llamarNumero(
    BuildContext context, {
    required String numero,
    required String etiqueta,
  }) async {
    final uri = Uri(scheme: 'tel', path: numero);
    try {
      final lanzado = lanzadorLlamada != null
          ? await lanzadorLlamada!(uri)
          : await launchUrl(uri);
      if (!lanzado && context.mounted) {
        AvisoTemporalBloom.mostrarInformacion(
          context,
          mensaje:
              'Marca $numero desde tu teléfono para contactar a $etiqueta.',
        );
      }
    } catch (_) {
      if (context.mounted) {
        AvisoTemporalBloom.mostrarInformacion(
          context,
          mensaje:
              'Marca $numero desde tu teléfono para contactar a $etiqueta.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);

    return Scaffold(
      key: const Key('pantallaApoyoCrisis'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(title: const Text('Apoyo en crisis y seguridad')),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              _construirTarjetaUrgencia(context, paleta),
              const SizedBox(height: 16),
              Text(
                'Líneas de ayuda inmediata (Ecuador)',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: paleta.colorPrincipalOscuro,
                ),
              ),
              const SizedBox(height: 10),
              _construirTarjetaLinea(
                context,
                paleta: paleta,
                claveBoton: const Key('botonLlamarEcu911'),
                icono: Icons.emergency_outlined,
                colorAcento: paleta.colorError,
                colorFondoIcono: paleta.colorFondoError,
                titulo: 'ECU 911 — Emergencias',
                numero: '911',
                descripcion: 'Atención inmediata las 24 horas ante riesgo físico, urgencia médica o crisis aguda.',
                etiquetaBoton: 'Llamar al 911',
              ),
              const SizedBox(height: 12),
              _construirTarjetaLinea(
                context,
                paleta: paleta,
                claveBoton: const Key('botonLlamarLinea171'),
                icono: Icons.support_agent_rounded,
                colorAcento: paleta.colorSecundario,
                colorFondoIcono: paleta.colorMenta,
                titulo: 'Línea 171 (MSP — Opción 6)',
                numero: '171',
                descripcion: 'Servicio gratuito del Ministerio de Salud Pública del Ecuador con orientación y primeros auxilios psicológicos.',
                etiquetaBoton: 'Llamar al 171',
              ),
              const SizedBox(height: 12),
              _construirTarjetaLinea(
                context,
                paleta: paleta,
                claveBoton: const Key('botonLlamarLinea1800'),
                icono: Icons.volunteer_activism_outlined,
                colorAcento: paleta.colorPrincipal,
                colorFondoIcono: paleta.colorLavanda,
                titulo: 'Atención a niños y adolescentes (1800 020 020)',
                numero: '1800020020',
                descripcion: 'Línea gratuita de orientación y protección en situaciones de vulnerabilidad o violencia intrafamiliar.',
                etiquetaBoton: 'Llamar al 1800 020 020',
              ),
              const SizedBox(height: 20),
              _construirTarjetaConfidencialidad(paleta),
              const SizedBox(height: 14),
              _construirTarjetaAlcance(paleta),
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirTarjetaUrgencia(
    BuildContext context,
    PaletaPsicobloom paleta,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: paleta.colorFondoError,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: paleta.colorError.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: paleta.colorError.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.health_and_safety_outlined,
              color: paleta.colorError,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No estás solo, hay ayuda disponible ahora',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: paleta.colorError,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Si tú o alguien cercano corre peligro inmediato o atraviesa una crisis emocional intensa, comunícate de inmediato con el ECU 911 o acude al centro de salud más cercano.',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    color: paleta.colorTexto,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaLinea(
    BuildContext context, {
    required PaletaPsicobloom paleta,
    required Key claveBoton,
    required IconData icono,
    required Color colorAcento,
    required Color colorFondoIcono,
    required String titulo,
    required String numero,
    required String descripcion,
    required String etiquetaBoton,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: colorFondoIcono,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icono, color: colorAcento, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  titulo,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: paleta.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            descripcion,
            style: TextStyle(
              fontSize: 13.2,
              height: 1.4,
              color: paleta.colorTextoSecundario,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: claveBoton,
            onPressed: () =>
                _llamarNumero(context, numero: numero, etiqueta: titulo),
            style: OutlinedButton.styleFrom(
              foregroundColor: colorAcento,
              side: BorderSide(color: colorAcento.withValues(alpha: 0.45)),
              minimumSize: const Size(double.infinity, 46),
            ),
            icon: const Icon(Icons.call_outlined, size: 19),
            label: Text(etiquetaBoton),
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaConfidencialidad(PaletaPsicobloom paleta) {
    return Container(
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
              Icon(
                Icons.verified_user_outlined,
                color: paleta.colorPrincipal,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Confidencialidad y protección en PsicoBloom',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: paleta.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _ElementoSeguridad(
            paleta: paleta,
            texto: 'Los profesionales visibles en el directorio pasan por una revisión administrativa previa.',
          ),
          _ElementoSeguridad(
            paleta: paleta,
            texto: 'Tus datos de cuenta y comprobantes se gestionan con permisos privados por rol.',
          ),
          _ElementoSeguridad(
            paleta: paleta,
            texto: 'Puedes actualizar tu contraseña o solicitar la baja de tu cuenta en cualquier momento desde Ajustes.',
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaAlcance(PaletaPsicobloom paleta) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: paleta.colorFondoInformacion,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: paleta.colorInformacion.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: paleta.colorInformacion,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'PsicoBloom facilita la búsqueda y reserva de citas psicológicas, pero no es un servicio de atención de emergencias ni reemplaza la intervención médica urgente.',
              style: TextStyle(
                fontSize: 12.8,
                height: 1.4,
                color: paleta.colorTexto,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ElementoSeguridad extends StatelessWidget {
  const _ElementoSeguridad({required this.paleta, required this.texto});

  final PaletaPsicobloom paleta;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Icon(
              Icons.check_circle_outline_rounded,
              size: 16,
              color: paleta.colorSecundario,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 13.2,
                height: 1.38,
                color: paleta.colorTextoSecundario,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
