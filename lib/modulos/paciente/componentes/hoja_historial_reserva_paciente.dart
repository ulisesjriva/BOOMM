import 'package:flutter/material.dart';

import 'package:boom/modelos/adelanto_cita.dart';
import 'package:boom/modelos/gestion_cancelacion_cita.dart';
import 'package:boom/modulos/paciente/modelos/cita_paciente.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_cancelaciones_citas.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Ventana flotante de solo visualizacion que muestra la linea de tiempo real
/// del historial de una reserva del paciente encima de Detalle de la cita.
class HojaHistorialReservaPaciente extends StatefulWidget {
  const HojaHistorialReservaPaciente({
    super.key,
    required this.cita,
    this.servicio = const ServicioCancelacionesCitas(),
    this.resumenCita,
  });

  final CitaPaciente cita;
  final ServicioCancelacionesCitas servicio;
  final ResumenCitaParaHistorial? resumenCita;

  /// Abre el historial de la reserva como modal flotante superiormente redondeado.
  static Future<void> mostrar(
    BuildContext context, {
    required CitaPaciente cita,
    ServicioCancelacionesCitas servicio = const ServicioCancelacionesCitas(),
    ResumenCitaParaHistorial? resumenCita,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      barrierColor: Colors.black54,
      backgroundColor: Colors.transparent,
      builder: (_) => HojaHistorialReservaPaciente(
        cita: cita,
        servicio: servicio,
        resumenCita: resumenCita,
      ),
    );
  }

  @override
  State<HojaHistorialReservaPaciente> createState() =>
      _HojaHistorialReservaPacienteState();
}

class _HojaHistorialReservaPacienteState
    extends State<HojaHistorialReservaPaciente> {
  GestionCancelacionCita? _gestion;
  bool _estaCargando = false;
  String? _mensajeError;
  String? _avisoImagen;
  String? _urlComprobanteDevolucion;

  @override
  void initState() {
    super.initState();
    _cargarHistorial();
  }

  String _explicarError(Object error) => error is FormatException
      ? error.message.toString()
      : ServicioAdelantosCitas.explicarError(error);

  Future<void> _cargarHistorial() async {
    if (_estaCargando) return;
    setState(() {
      _estaCargando = true;
      _mensajeError = null;
      _avisoImagen = null;
    });
    try {
      final gestion = await widget.servicio.obtener(widget.cita.idCita);
      String? urlFirmada;
      String? avisoDevolucion;
      if (gestion.rutaComprobante != null) {
        try {
          urlFirmada = await widget.servicio.obtenerUrlDevolucion(
            gestion.rutaComprobante!,
          );
        } catch (_) {
          avisoDevolucion = TraduccionesPsicobloom.tr(
            'La devolución está registrada. Vuelve a abrir el historial para renovar la vista del comprobante.',
            'The refund is recorded. Reopen history to refresh the receipt preview.',
          );
        }
      }
      if (!mounted) return;
      setState(() {
        _gestion = gestion;
        _urlComprobanteDevolucion = urlFirmada;
        _avisoImagen = avisoDevolucion;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _mensajeError = _explicarError(error));
      }
    } finally {
      if (mounted) {
        setState(() => _estaCargando = false);
      }
    }
  }

  String _formatearFechaCapsula(DateTime fecha) {
    final enIngles = context.esIngles;
    final diaSemana = TraduccionesPsicobloom.nombreDiaSemanaLargo(
      fecha.weekday,
      enIngles: enIngles,
    );
    final mesCorto = TraduccionesPsicobloom.nombreMesCorto(
      fecha.month,
      enIngles: enIngles,
    );
    final dia = fecha.day.toString().padLeft(2, '0');
    return enIngles
        ? '$diaSemana, $mesCorto $dia'
        : '$diaSemana $dia $mesCorto';
  }

  String _formatearHorarioCapsula(CitaPaciente cita) {
    final duracion = cita.duracionMinutos > 0
        ? ' (${cita.duracionMinutos} min)'
        : '';
    return '${cita.rangoHorarioTexto}$duracion';
  }

  List<_PasoHistorialReserva> _construirPasosReales(
    GestionCancelacionCita gestion,
  ) {
    final pasos = <_PasoHistorialReserva>[];
    final fechaSolicitudReal =
        widget.resumenCita?.fechaSolicitudEcuador ??
        (widget.cita.fechaSolicitud != null
            ? formatearFechaHoraEcuador(widget.cita.fechaSolicitud!)
            : null);

    pasos.add(
      _PasoHistorialReserva(
        icono: Icons.event_note_rounded,
        titulo: context.tr('Solicitud registrada', 'Request submitted'),
        descripcion: context.tr(
          'Reserva registrada en tu historial de PsicoBloom.',
          'Booking recorded in your PsicoBloom history.',
        ),
        fechaHoraTexto: fechaSolicitudReal,
      ),
    );

    pasos.add(
      _PasoHistorialReserva(
        icono: gestion.montoCentavos == 0
            ? Icons.check_circle_outline_rounded
            : Icons.account_balance_wallet_outlined,
        titulo: gestion.montoCentavos == 0
            ? context.tr(
                'Reserva sin adelanto económico',
                'Booking without deposit',
              )
            : context.tr(
                'Estado del adelanto (${gestion.textoMonto})',
                'Deposit status (${gestion.textoMonto})',
              ),
        descripcion: gestion.montoCentavos == 0
            ? context.tr(
                'No se requirió pago previo para esta cita.',
                'No upfront deposit was required for this appointment.',
              )
            : '${gestion.etiquetaEstadoPagoLegible}.',
      ),
    );

    if (gestion.motivoRevision != null || gestion.fechaRevisionPago != null) {
      final detalleRevision =
          (gestion.motivoRevision != null &&
              gestion.motivoRevision!.trim().isNotEmpty)
          ? 'Verificación del ingreso: ${gestion.motivoRevision!.trim()}'
          : context.tr(
              'El profesional revisó el estado del ingreso bancario.',
              'The professional reviewed the bank deposit status.',
            );
      pasos.add(
        _PasoHistorialReserva(
          icono: gestion.estadoPago == 'recibido'
              ? Icons.verified_outlined
              : Icons.rule_outlined,
          titulo: gestion.estadoPago == 'recibido'
              ? context.tr(
                  'Ingreso bancario verificado',
                  'Bank deposit verified',
                )
              : context.tr(
                  'Revisión bancaria registrada',
                  'Bank review recorded',
                ),
          descripcion: detalleRevision,
          fechaHoraTexto: gestion.fechaRevisionPago,
        ),
      );
    }

    final estadoCitaLimpio = gestion.estadoCita.trim().toLowerCase();
    if (gestion.estaCancelada || widget.cita.esCancelada) {
      final tituloCancelacion = gestion.etiquetaActorCancelacion != null
          ? 'Cancelada por ${gestion.etiquetaActorCancelacion}'
          : context.tr('Cita cancelada', 'Appointment cancelled');
      final descripcionCancelacion =
          (gestion.motivo != null && gestion.motivo!.trim().isNotEmpty)
          ? 'Motivo: ${gestion.motivo!.trim()}'
          : context.tr(
              'La cita fue cancelada y el horario quedó liberado.',
              'The appointment was cancelled and the time slot was released.',
            );
      pasos.add(
        _PasoHistorialReserva(
          icono: Icons.cancel_outlined,
          titulo: tituloCancelacion,
          descripcion: descripcionCancelacion,
          fechaHoraTexto: gestion.fechaCancelacion,
        ),
      );
    } else if (estadoCitaLimpio == 'finalizada' || widget.cita.esFinalizada) {
      final fechaFinalizadaReal = widget.cita.finalizadaEn != null
          ? formatearFechaHoraEcuador(widget.cita.finalizadaEn!)
          : null;
      pasos.add(
        _PasoHistorialReserva(
          icono: Icons.task_alt_rounded,
          titulo: context.tr('Atención finalizada', 'Session completed'),
          descripcion: context.tr(
            'El profesional registró que la atención se realizó.',
            'The professional recorded that the session took place.',
          ),
          fechaHoraTexto: fechaFinalizadaReal,
        ),
      );
    } else if (gestion.puedeCancelar) {
      pasos.add(
        _PasoHistorialReserva(
          icono: Icons.schedule_rounded,
          titulo: context.tr('Reserva activa', 'Active booking'),
          descripcion: context.tr(
            'Aún puedes cancelar esta cita antes de su hora de inicio si necesitas liberar el turno.',
            'You can still cancel this appointment before its start time if you need to release the slot.',
          ),
        ),
      );
    } else if (estadoCitaLimpio == 'rechazada' || widget.cita.esRechazada) {
      pasos.add(
        _PasoHistorialReserva(
          icono: Icons.highlight_off_rounded,
          titulo: context.tr('Solicitud rechazada', 'Request declined'),
          descripcion: context.tr(
            'El profesional rechazó la solicitud. El registro se conserva en tu historial.',
            'The professional declined the request. The record is kept in your history.',
          ),
        ),
      );
    } else {
      final esPendienteVencida = estadoCitaLimpio == 'pendiente';
      pasos.add(
        _PasoHistorialReserva(
          icono: Icons.inventory_2_outlined,
          titulo: esPendienteVencida
              ? context.tr(
                  'Solicitud expirada sin confirmación',
                  'Request expired without confirmation',
                )
              : context.tr(
                  'Etapa de cancelación cerrada',
                  'Cancellation window closed',
                ),
          descripcion: esPendienteVencida
              ? context.tr(
                  'La fecha programada ya pasó sin confirmarse. Este registro se conserva como consulta histórica.',
                  'The scheduled date passed without confirmation. This record is kept for historical reference.',
                )
              : context.tr(
                  'La fecha programada ya comenzó o concluyó, por lo que no admite cambios y se conserva en tu historial.',
                  'The scheduled date has started or ended, so it no longer admits changes and is kept in your history.',
                ),
        ),
      );
    }

    if (gestion.estadoDevolucion == 'pendiente_devolucion' ||
        gestion.estadoDevolucion == 'registrada' ||
        gestion.referencia != null) {
      final partesDevolucion = <String>[
        if (gestion.referencia != null && gestion.referencia!.trim().isNotEmpty)
          'Referencia de devolución: ${gestion.referencia!.trim()}',
        if (gestion.estadoDevolucion == 'pendiente_devolucion')
          context.tr(
            'Pendiente de que el profesional registre el comprobante de devolución.',
            'Waiting for the professional to record the refund receipt.',
          ),
        if (gestion.estadoDevolucion == 'registrada' &&
            (gestion.referencia == null || gestion.referencia!.trim().isEmpty))
          context.tr(
            'El profesional adjuntó la constancia de devolución.',
            'The professional attached the refund receipt.',
          ),
      ];
      pasos.add(
        _PasoHistorialReserva(
          icono: gestion.estadoDevolucion == 'registrada'
              ? Icons.task_alt_rounded
              : Icons.hourglass_top_rounded,
          titulo: gestion.etiquetaDevolucion,
          descripcion: partesDevolucion.join('\n'),
          fechaHoraTexto: gestion.fechaRegistroDevolucion,
        ),
      );
    }

    return pasos;
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final altoMaximo = MediaQuery.sizeOf(context).height * 0.85;
    final gestion = _gestion;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: altoMaximo),
      child: Container(
        key: Key('hojaHistorialReservaPaciente_${widget.cita.idCita}'),
        decoration: BoxDecoration(
          color: paleta.colorSuperficie,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                  key: const Key('barraSuperiorHistorialReservaPaciente'),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: paleta.colorBorde,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 12, 6),
                child: _construirEncabezado(paleta),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
                child: _construirCapsulaFechaHorario(paleta),
              ),
              Divider(color: paleta.colorBorde, height: 1),
              Flexible(
                child: SingleChildScrollView(
                  key: const Key('scrollHistorialReservaPaciente'),
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_estaCargando && gestion == null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: paleta.colorPrincipal,
                            ),
                          ),
                        )
                      else ...[
                        if (_mensajeError != null) ...[
                          _construirBannerMensaje(
                            paleta,
                            _mensajeError!,
                            esError: true,
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (_avisoImagen != null) ...[
                          _construirBannerMensaje(
                            paleta,
                            _avisoImagen!,
                            esError: false,
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (gestion != null) ...[
                          _construirLineaTiempo(
                            paleta,
                            _construirPasosReales(gestion),
                          ),
                          if (gestion.rutaComprobante != null) ...[
                            const SizedBox(height: 14),
                            _construirTarjetaComprobanteDevolucion(paleta),
                          ],
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirEncabezado(PaletaPsicobloom paleta) {
    final etiquetaCerrar = context.tr('Cerrar historial', 'Close history');
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              context.tr('Historial de la reserva', 'Booking history'),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: paleta.colorTexto,
              ),
            ),
          ),
        ),
        Semantics(
          button: true,
          label: etiquetaCerrar,
          child: IconButton(
            key: const Key('botonCerrarHistorialReservaPaciente'),
            tooltip: etiquetaCerrar,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(
              Icons.close_rounded,
              size: 21,
              color: paleta.colorTextoSecundario,
            ),
          ),
        ),
      ],
    );
  }

  Widget _construirCapsulaFechaHorario(PaletaPsicobloom paleta) {
    final nombreProfesional = widget.cita.nombreProfesional.trim();
    final textoProfesional = context.tr(
      'Cita con $nombreProfesional',
      'Appointment with $nombreProfesional',
    );

    return Container(
      key: Key('capsulaCitaHistorialReserva_${widget.cita.idCita}'),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: paleta.colorLavanda.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: paleta.colorPrincipal.withValues(alpha: 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: paleta.colorPrincipalOscuro,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      _formatearFechaCapsula(widget.cita.fecha),
                      softWrap: true,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: paleta.colorPrincipalOscuro,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.access_time_rounded,
                    size: 14.5,
                    color: paleta.colorPrincipalOscuro,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      _formatearHorarioCapsula(widget.cita),
                      softWrap: true,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: paleta.colorPrincipalOscuro,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (nombreProfesional.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  textoProfesional,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: paleta.colorTexto,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirLineaTiempo(
    PaletaPsicobloom paleta,
    List<_PasoHistorialReserva> pasos,
  ) {
    return Container(
      key: const Key('seccionHistorialGestionCita'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List<Widget>.generate(pasos.length, (indice) {
          final paso = pasos[indice];
          final esUltimo = indice == pasos.length - 1;
          final esEstadoActual = esUltimo;

          final Color colorFondoCirculo = esEstadoActual
              ? paleta.colorLavanda
              : paleta.colorFondoExito;
          final Color colorBordeCirculo = esEstadoActual
              ? paleta.colorPrincipal.withValues(alpha: 0.45)
              : paleta.colorExito.withValues(alpha: 0.4);
          final Color colorIconoCirculo = esEstadoActual
              ? paleta.colorPrincipal
              : paleta.colorExito;

          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 32,
                  child: Column(
                    children: [
                      Container(
                        key: Key('iconoPasoHistorialReserva_$indice'),
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: colorFondoCirculo,
                          shape: BoxShape.circle,
                          border: Border.all(color: colorBordeCirculo),
                        ),
                        child: Icon(
                          paso.icono,
                          size: 15.5,
                          color: colorIconoCirculo,
                        ),
                      ),
                      if (!esUltimo)
                        Expanded(
                          child: Container(
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            color: paleta.colorExito.withValues(alpha: 0.42),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: esUltimo ? 0 : 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          paso.titulo,
                          style: TextStyle(
                            fontSize: 13.8,
                            fontWeight: FontWeight.w800,
                            color: paleta.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          paso.descripcion,
                          style: TextStyle(
                            fontSize: 12.8,
                            color: paleta.colorTextoSecundario,
                            height: 1.35,
                          ),
                        ),
                        if (paso.fechaHoraTexto != null &&
                            paso.fechaHoraTexto!.trim().isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.calendar_today_outlined,
                                size: 12,
                                color: paleta.colorTextoSecundario,
                              ),
                              const SizedBox(width: 4.5),
                              Flexible(
                                child: Text(
                                  paso.fechaHoraTexto!,
                                  softWrap: true,
                                  style: TextStyle(
                                    fontSize: 11.8,
                                    fontWeight: FontWeight.w600,
                                    color: paleta.colorTextoSecundario,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _construirTarjetaComprobanteDevolucion(PaletaPsicobloom paleta) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: paleta.colorFondo,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr(
              'Comprobante privado de devolución',
              'Private refund receipt',
            ),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 8),
          if (_urlComprobanteDevolucion != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                _urlComprobanteDevolucion!,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stack) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    context.tr(
                      'No se pudo mostrar la imagen. Vuelve a abrir el historial para renovar el acceso.',
                      'Could not load the image. Reopen history to refresh access.',
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      color: paleta.colorTextoSecundario,
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 6),
          Text(
            context.tr(
              'Declaración registrada por el profesional (no constituye confirmación bancaria automática).',
              'Statement recorded by the professional (does not constitute automatic bank confirmation).',
            ),
            style: TextStyle(
              fontSize: 11.5,
              color: paleta.colorTextoSecundario,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirBannerMensaje(
    PaletaPsicobloom paleta,
    String texto, {
    required bool esError,
  }) {
    final colorBase = esError ? paleta.colorError : paleta.colorAdvertencia;
    final colorFondo = esError
        ? paleta.colorFondoError
        : paleta.colorFondoAdvertencia;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorFondo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorBase.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                esError
                    ? Icons.error_outline_rounded
                    : Icons.info_outline_rounded,
                size: 18,
                color: colorBase,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  texto,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: colorBase,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          if (esError) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const Key('botonReintentarHistorialReservaPaciente'),
                onPressed: _estaCargando ? null : _cargarHistorial,
                style: TextButton.styleFrom(
                  foregroundColor: colorBase,
                  minimumSize: const Size(0, 34),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.refresh_rounded, size: 15),
                label: Text(context.tr('Reintentar', 'Retry')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PasoHistorialReserva {
  const _PasoHistorialReserva({
    required this.icono,
    required this.titulo,
    required this.descripcion,
    this.fechaHoraTexto,
  });

  final IconData icono;
  final String titulo;
  final String descripcion;
  final String? fechaHoraTexto;
}
