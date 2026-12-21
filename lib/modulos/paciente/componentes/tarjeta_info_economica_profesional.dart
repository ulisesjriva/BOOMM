import 'package:flutter/material.dart';

import 'package:boom/modulos/paciente/controladores/controlador_info_economica_profesional.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Tarjeta compacta de informacion economica para el paciente.
/// Se reutiliza en el perfil publico del profesional y en el resumen previo
/// al envio de una solicitud de cita.
/// En esta etapa solo muestra informacion economica (sin botones de pago,
/// sin adjuntar comprobantes y sin mostrar QR ni datos bancarios).
class TarjetaInfoEconomicaProfesional extends StatelessWidget {
  final ControladorInfoEconomicaProfesional controlador;
  final VoidCallback alReintentar;
  final bool mostrarAvisoResumenSolicitud;

  const TarjetaInfoEconomicaProfesional({
    super.key,
    required this.controlador,
    required this.alReintentar,
    this.mostrarAvisoResumenSolicitud = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('tarjetaInfoEconomicaProfesional'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.payments_outlined,
                size: 19,
                color: context.paleta.colorPrincipal,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr('Información económica', 'Fee & payment info'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _construirContenido(context),
          if (mostrarAvisoResumenSolicitud &&
              controlador.info != null &&
              controlador.info!.exigeAdelanto) ...[
            const SizedBox(height: 10),
            Container(
              key: const Key('avisoCondicionesAdelantoSolicitud'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: context.paleta.colorFondo,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: context.paleta.colorBorde),
              ),
              child: Text(
                'Al enviar esta solicitud con adelanto, si el profesional acepta podrás ver su QR privado y tendrás hasta exactamente 24 horas antes de la cita para transferir y adjuntar el comprobante. El profesional dispone de 12 horas para verificar el ingreso.',
                style: TextStyle(
                  fontSize: 12,
                  color: context.paleta.colorTextoSecundario,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirContenido(BuildContext context) {
    if (controlador.estaCargando) {
      return Row(
        key: Key('estadoCargandoInfoEconomica'),
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: context.paleta.colorPrincipal,
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Consultando información económica...',
              style: TextStyle(
                fontSize: 13,
                color: context.paleta.colorTextoSecundario,
              ),
            ),
          ),
        ],
      );
    }

    if (controlador.mensajeError != null) {
      return Column(
        key: const Key('estadoErrorInfoEconomica'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            controlador.mensajeError!,
            style: TextStyle(
              fontSize: 13,
              color: context.paleta.colorError,
              fontWeight: FontWeight.w500,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('botonReintentarInfoEconomica'),
            onPressed: alReintentar,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(120, 36),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            ),
            icon: const Icon(Icons.refresh_rounded, size: 17),
            label: Text(context.tr('Reintentar', 'Retry')),
          ),
        ],
      );
    }

    final info = controlador.info;
    if (info == null || !info.profesionalVisible) {
      return Text(
        context.tr(
          'Información económica no disponible para este profesional.',
          'Pricing information is not available for this specialist.',
        ),
        key: Key('estadoNoDisponibleInfoEconomica'),
        style: TextStyle(
          fontSize: 13,
          color: context.paleta.colorTextoSecundario,
        ),
      );
    }

    if (!info.tienePrecioConfigurado) {
      return Text(
        'Precio por confirmar con el profesional',
        key: Key('estadoSinPrecioInfoEconomica'),
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: context.paleta.colorTextoSecundario,
        ),
      );
    }

    if (!info.exigeAdelanto) {
      return Column(
        key: const Key('estadoSinAdelantoInfoEconomica'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _construirLineaImporte(
            context,
            'Valor de consulta: ${info.textoPrecioConsulta}',
            destacado: true,
          ),
          const SizedBox(height: 4),
          Text(
            'Este profesional no requiere adelanto',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: context.paleta.colorSecundario,
            ),
          ),
        ],
      );
    }

    return Column(
      key: const Key('estadoConAdelantoInfoEconomica'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _construirLineaImporte(
          context,
          'Valor de consulta: ${info.textoPrecioConsulta}',
          destacado: true,
        ),
        const SizedBox(height: 4),
        _construirLineaImporte(
          context,
          'Adelanto: ${info.textoMontoAdelanto}',
          color: context.paleta.colorPrincipalOscuro,
        ),
        const SizedBox(height: 4),
        _construirLineaImporte(
          context,
          'Saldo después del adelanto: ${info.textoSaldoDespuesAdelanto}',
          color: context.paleta.colorTextoSecundario,
        ),
      ],
    );
  }

  Widget _construirLineaImporte(
    BuildContext context,
    String texto, {
    bool destacado = false,
    Color? color,
  }) {
    return Text(
      texto,
      style: TextStyle(
        fontSize: destacado ? 14 : 13.5,
        fontWeight: destacado ? FontWeight.bold : FontWeight.w600,
        color: color ?? context.paleta.colorTexto,
      ),
    );
  }
}
