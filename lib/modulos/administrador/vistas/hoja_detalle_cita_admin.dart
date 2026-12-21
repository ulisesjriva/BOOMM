import 'package:flutter/material.dart';

import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/modulos/administrador/vistas/componentes_administracion.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/modelos/adelanto_cita.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Hoja modal inferior con el detalle operativo de una cita (solo lectura).
///
/// Sigue el principio HIPAA *Minimum Necessary* y la LOPDP de Ecuador:
/// presenta metadatos administrativos para supervision de agenda y pagos sin
/// exponer notas clinicas, diagnosticos ni historial terapeutico.
class HojaDetalleCitaAdmin {
  const HojaDetalleCitaAdmin._();

  static Future<void> mostrar(
    BuildContext context, {
    required CitaAdministracion cita,
    ResumenAdelantoCita? adelanto,
  }) {
    final codigoCorto = cita.idCita.length >= 8
        ? cita.idCita.substring(0, 8).toUpperCase()
        : cita.idCita.toUpperCase();

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.paleta.colorSuperficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (contextoModal) {
        final paleta = contextoModal.paleta;
        return SingleChildScrollView(
          key: const Key('hojaDetalleCitaAdmin'),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: paleta.colorBorde,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: paleta.colorLavanda,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.event_note_rounded,
                      color: paleta.colorPrincipal,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          contextoModal.tr(
                            'Detalle operativo de cita',
                            'Operational appointment details',
                          ),
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: paleta.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          contextoModal.tr(
                            'Código #$codigoCorto',
                            'Code #$codigoCorto',
                          ),
                          style: TextStyle(
                            fontSize: 12.2,
                            fontWeight: FontWeight.w600,
                            color: paleta.colorTextoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                  EtiquetaEstadoAdministracion.desdeCita(cita.estado),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: paleta.colorFondo,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: paleta.colorBorde),
                ),
                child: Column(
                  children: [
                    _FilaDetalleOperativo(
                      icono: Icons.person_outline_rounded,
                      etiqueta: contextoModal.tr('Paciente', 'Patient'),
                      valor: cita.pacienteNombre,
                    ),
                    const Divider(height: 18),
                    _FilaDetalleOperativo(
                      icono: Icons.medical_services_outlined,
                      etiqueta: contextoModal.tr('Profesional', 'Specialist'),
                      valor: cita.profesionalNombre,
                    ),
                    const Divider(height: 18),
                    _FilaDetalleOperativo(
                      icono: Icons.calendar_today_outlined,
                      etiqueta: contextoModal.tr(
                        'Fecha y horario programado',
                        'Scheduled date & time',
                      ),
                      valor:
                          '${cita.fecha} · ${cita.horaInicio} - ${cita.horaFin}',
                    ),
                    if (cita.fechaSolicitud != null) ...[
                      const Divider(height: 18),
                      _FilaDetalleOperativo(
                        icono: Icons.schedule_rounded,
                        etiqueta: contextoModal.tr(
                          'Fecha de solicitud',
                          'Request timestamp',
                        ),
                        valor: _formatearFechaHora(cita.fechaSolicitud!),
                      ),
                    ],
                    const Divider(height: 18),
                    _FilaDetalleOperativo(
                      icono: Icons.payments_outlined,
                      etiqueta: contextoModal.tr(
                        'Estado del adelanto / comprobante',
                        'Deposit / receipt status',
                      ),
                      valor: adelanto != null
                          ? adelanto.etiquetaEstado
                          : contextoModal.tr(
                              'Sin adelanto registrado',
                              'No deposit recorded',
                            ),
                      destacadoAdvertencia: adelanto?.revisionDemorada == true,
                    ),
                    if (cita.motivoRespuesta != null &&
                        cita.motivoRespuesta!.isNotEmpty) ...[
                      const Divider(height: 18),
                      _FilaDetalleOperativo(
                        icono: Icons.comment_outlined,
                        etiqueta: contextoModal.tr(
                          'Motivo registrado',
                          'Recorded reason',
                        ),
                        valor: cita.motivoRespuesta!,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                key: const Key('avisoConfidencialidadCitaAdmin'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: paleta.colorLavanda.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: paleta.colorPrincipal.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 18,
                      color: paleta.colorPrincipalOscuro,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        contextoModal.tr(
                          'Supervisión operativa de solo lectura (LOPDP / HIPAA). El rol administrador no tiene acceso a notas clínicas, diagnósticos ni conversaciones terapéuticas.',
                          'Read-only operational oversight (HIPAA / LOPDP). Administrators do not have access to clinical notes, diagnoses, or therapy conversations.',
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.38,
                          color: paleta.colorTexto,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: () => Navigator.of(contextoModal).pop(),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 46),
                ),
                child: Text(contextoModal.tr('Entendido', 'Close')),
              ),
            ],
          ),
        );
      },
    );
  }

  static String _formatearFechaHora(DateTime fecha) {
    final local = fecha.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    final yyyy = local.year.toString();
    final hh = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$dd/$mm/$yyyy $hh:$min';
  }
}

class _FilaDetalleOperativo extends StatelessWidget {
  const _FilaDetalleOperativo({
    required this.icono,
    required this.etiqueta,
    required this.valor,
    this.destacadoAdvertencia = false,
  });

  final IconData icono;
  final String etiqueta;
  final String valor;
  final bool destacadoAdvertencia;

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icono,
          size: 19,
          color: destacadoAdvertencia
              ? paleta.colorAdvertencia
              : paleta.colorPrincipal,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                etiqueta,
                style: TextStyle(
                  fontSize: 11.8,
                  color: paleta.colorTextoSecundario,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                valor,
                style: TextStyle(
                  fontSize: 13.8,
                  fontWeight: FontWeight.bold,
                  color: destacadoAdvertencia
                      ? paleta.colorAdvertencia
                      : paleta.colorTexto,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
