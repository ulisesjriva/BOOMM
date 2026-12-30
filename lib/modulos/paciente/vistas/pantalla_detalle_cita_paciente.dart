import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/modelos/adelanto_cita.dart';
import 'package:boom/modelos/gestion_cancelacion_cita.dart';
import 'package:boom/modelos/pago_completo_cita.dart';
import 'package:boom/modulos/paciente/componentes/hoja_historial_reserva_paciente.dart';
import 'package:boom/modulos/paciente/componentes/tarjeta_profesional.dart';
import 'package:boom/modulos/paciente/modelos/calificacion_profesional.dart';
import 'package:boom/modulos/paciente/modelos/cita_paciente.dart';
import 'package:boom/nucleo/componentes/pantalla_gestion_cancelacion_cita.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_cancelaciones_citas.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Vista dedicada de detalle completo de una cita del paciente al tocar
/// "Ver más →" desde Mis citas.
/// Conserva toda la logica de negocio de Etapa 1 y Etapa 2 sin mostrar boton
/// redundante de "Ver menos información".
class PantallaDetalleCitaPaciente extends StatefulWidget {
  const PantallaDetalleCitaPaciente({
    super.key,
    required this.idCita,
    required this.citaInicial,
    required this.obtenerCitaActual,
    required this.obtenerReferenciaUtc,
    required this.obtenerAdelantoActual,
    required this.obtenerErrorAdelantos,
    required this.estaCargandoAdelantos,
    required this.obtenerPagoCompletoActual,
    required this.obtenerFotoProfesional,
    required this.puedeCancelarCita,
    required this.construirResumenCita,
    required this.servicioAdelantos,
    required this.alRecargar,
    required this.alAbrirDetalleAdelanto,
    required this.alAbrirPagoCompleto,
    this.alDescargarCitas,
    this.alAbrirNotificaciones,
    this.obtenerCalificacionProfesional,
    this.esCitaCalificable,
    this.alCalificarCita,
  });

  final String idCita;
  final CitaPaciente citaInicial;
  final CitaPaciente? Function() obtenerCitaActual;
  final DateTime Function() obtenerReferenciaUtc;
  final ResumenAdelantoCita? Function() obtenerAdelantoActual;
  final String? Function() obtenerErrorAdelantos;
  final bool Function() estaCargandoAdelantos;
  final PagoCompletoCita? Function() obtenerPagoCompletoActual;
  final String? Function(String idProfesional) obtenerFotoProfesional;
  final bool Function(CitaPaciente cita, DateTime referenciaUtc)
  puedeCancelarCita;
  final ResumenCitaParaHistorial Function(CitaPaciente cita)
  construirResumenCita;
  final ServicioAdelantosCitas servicioAdelantos;
  final Future<void> Function() alRecargar;
  final Future<void> Function(
    CitaPaciente cita, {
    required bool permiteCancelar,
  })
  alAbrirDetalleAdelanto;
  final Future<void> Function(CitaPaciente cita, PagoCompletoCita pago)
  alAbrirPagoCompleto;
  final VoidCallback? alDescargarCitas;
  final VoidCallback? alAbrirNotificaciones;
  final CalificacionProfesionalPaciente? Function(String idProfesional)?
  obtenerCalificacionProfesional;
  final bool Function(CitaPaciente cita)? esCitaCalificable;
  final Future<void> Function(CitaPaciente cita)? alCalificarCita;

  @override
  State<PantallaDetalleCitaPaciente> createState() =>
      _PantallaDetalleCitaPacienteState();
}

class _PantallaDetalleCitaPacienteState
    extends State<PantallaDetalleCitaPaciente> {
  Future<void> _ejecutarYRefrescar(Future<void> Function() accion) async {
    await accion();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _abrirHistorialReservaFlotante(CitaPaciente cita) async {
    await HojaHistorialReservaPaciente.mostrar(
      context,
      cita: cita,
      resumenCita: widget.construirResumenCita(cita),
      servicio: ServicioCancelacionesCitas(
        ejecutorRpc: widget.servicioAdelantos.ejecutorRpc,
        lectorUsuarioActualId: widget.servicioAdelantos.lectorUsuarioActualId,
      ),
    );
  }

  Future<void> _abrirGestionReserva(
    CitaPaciente cita, {
    required ModoGestionReserva modo,
  }) async {
    if (modo == ModoGestionReserva.historial) {
      await _abrirHistorialReservaFlotante(cita);
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PantallaGestionCancelacionCita(
          idCita: cita.idCita,
          resumenCita: widget.construirResumenCita(cita),
          modo: modo,
          servicio: ServicioCancelacionesCitas(
            ejecutorRpc: widget.servicioAdelantos.ejecutorRpc,
            lectorUsuarioActualId:
                widget.servicioAdelantos.lectorUsuarioActualId,
          ),
        ),
      ),
    );
    if (!mounted) return;
    await widget.alRecargar();
    if (mounted) {
      setState(() {});
    }
  }

  String _subtituloSeccion(CitaPaciente cita, DateTime referenciaUtc) {
    final seccion = cita.clasificarSeccion(referenciaUtc: referenciaUtc);
    switch (seccion) {
      case SeccionMisCitas.proximas:
        return context.tr(
          'Citas Próximas • Detalle completo',
          'Upcoming Appointments • Full details',
        );
      case SeccionMisCitas.pendientes:
        return context.tr(
          'Citas Pendientes • Detalle completo',
          'Pending Appointments • Full details',
        );
      case SeccionMisCitas.historial:
        return context.tr(
          'Historial • Detalle completo',
          'History • Full details',
        );
    }
  }

  String _formatearFechaDetalle(DateTime fecha) {
    final enIngles = context.esIngles;
    final diaSemana = TraduccionesPsicobloom.nombreDiaSemanaLargo(
      fecha.weekday,
      enIngles: enIngles,
    );
    final mesLargo = TraduccionesPsicobloom.nombreMesLargo(
      fecha.month,
      enIngles: enIngles,
    );
    final dia = fecha.day.toString().padLeft(2, '0');
    return enIngles
        ? '$diaSemana, $mesLargo $dia, ${fecha.year}'
        : '$diaSemana $dia $mesLargo ${fecha.year}';
  }

  (String, Color, Color, IconData) _resolverInsigniaEstadoDetalle(
    CitaPaciente cita,
    DateTime referenciaUtc,
    ResumenAdelantoCita? adelanto,
  ) {
    final paleta = context.paleta;
    final esVencida = cita.esSolicitudPendienteVencida(
      referenciaUtc: referenciaUtc,
    );
    if (esVencida) {
      return (
        context.tr('Vencida', 'Expired'),
        paleta.colorSuperficieElevada,
        paleta.colorTextoSecundario,
        Icons.event_busy_rounded,
      );
    }
    if (cita.esPendiente) {
      if (adelanto != null && adelanto.requiereAccionPaciente) {
        return (
          context.tr('Pendiente de adelanto', 'Pending deposit'),
          paleta.colorFondoError,
          paleta.colorError,
          Icons.schedule_rounded,
        );
      }
      return (
        context.tr('Pendiente de confirmación', 'Pending confirmation'),
        paleta.colorFondoAdvertencia,
        paleta.colorAdvertencia,
        Icons.hourglass_top_rounded,
      );
    }
    if (cita.esFinalizada) {
      return (
        context.tr('Atendida', 'Attended'),
        paleta.colorFondoExito,
        paleta.colorExito,
        Icons.task_alt_rounded,
      );
    }
    if (cita.esConfirmada) {
      return (
        context.tr('Confirmada', 'Confirmed'),
        paleta.colorFondoExito,
        paleta.colorExito,
        Icons.check_circle_outline_rounded,
      );
    }
    if (cita.esCancelada) {
      return (
        context.tr('Cancelada', 'Cancelled'),
        paleta.colorFondoError,
        paleta.colorError,
        Icons.cancel_outlined,
      );
    }
    return (
      context.tr('Rechazada', 'Declined'),
      paleta.colorSuperficieElevada,
      paleta.colorTextoSecundario,
      Icons.highlight_off_rounded,
    );
  }

  (String, Color, Color) _resolverEstadoAdelantoVisible(
    ResumenAdelantoCita adelanto,
  ) {
    final paleta = context.paleta;
    switch (adelanto.estadoAdelanto) {
      case 'verificado':
        return (
          context.tr('Verificado', 'Verified'),
          paleta.colorFondoExito,
          paleta.colorExito,
        );
      case 'comprobante_en_revision':
      case 'incidencia_pago':
        return (
          context.tr(
            'Enviado • Pendiente de verificación',
            'Sent • Pending verification',
          ),
          paleta.colorFondoAdvertencia,
          paleta.colorAdvertencia,
        );
      case 'pendiente_adelanto':
      case 'pendiente_aceptacion':
      case 'observado':
        return (
          context.tr('Aún no realizaste el pago', 'Payment not made yet'),
          paleta.colorFondoError,
          paleta.colorError,
        );
      default:
        return (
          adelanto.etiquetaEstado,
          paleta.colorSuperficieElevada,
          paleta.colorTextoSecundario,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final cita = widget.obtenerCitaActual() ?? widget.citaInicial;
    final referenciaUtc = widget.obtenerReferenciaUtc();
    final adelanto = widget.obtenerAdelantoActual();
    final errorAdelantos = widget.obtenerErrorAdelantos();
    final pagoCompleto = adelanto == null
        ? widget.obtenerPagoCompletoActual()
        : null;
    final permiteCancelar = widget.puedeCancelarCita(cita, referenciaUtc);

    final (etiquetaEstado, colorFondoEstado, colorTextoEstado, iconoEstado) =
        _resolverInsigniaEstadoDetalle(cita, referenciaUtc, adelanto);

    final horarioConDuracion = cita.duracionMinutos > 0
        ? '${cita.rangoHorarioTexto} (${cita.duracionMinutos} min)'
        : cita.rangoHorarioTexto;

    final mostrarBotonVerdeAdelanto = adelanto != null;
    final mostrarBotonVerdePagoCompleto =
        adelanto == null &&
        pagoCompleto != null &&
        (pagoCompleto.tieneComprobante ||
            (cita.esFinalizada && pagoCompleto.puedeAdjuntar));

    return Scaffold(
      key: Key('pantallaDetalleCitaPaciente_${cita.idCita}'),
      backgroundColor: paleta.colorFondo,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              children: [
                _construirCabeceraSuperior(paleta, cita, referenciaUtc),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: paleta.colorSuperficie,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: paleta.colorBorde),
                    boxShadow: [
                      BoxShadow(
                        color: paleta.colorPrincipal.withValues(alpha: 0.05),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          AvatarProfesional(
                            nombre: cita.nombreProfesional,
                            fotoUrl: widget.obtenerFotoProfesional(
                              cita.idProfesional.trim(),
                            ),
                            tamano: 54,
                            radio: 14,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cita.nombreProfesional,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: paleta.colorTexto,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  cita.especialidadProfesional,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: paleta.colorPrincipal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            key: Key('chipEstadoDetalleCita_${cita.idCita}'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: colorFondoEstado,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  iconoEstado,
                                  size: 13.5,
                                  color: colorTextoEstado,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  etiquetaEstado,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: colorTextoEstado,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Divider(color: paleta.colorBorde, height: 1),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Icon(
                            Icons.description_outlined,
                            size: 18,
                            color: paleta.colorPrincipal,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              context.tr(
                                'Información General',
                                'General Information',
                              ),
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: paleta.colorTexto,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _construirLineaEtiquetaNegrita(
                        etiqueta: context.tr('Profesional:', 'Professional:'),
                        valor: cita.nombreProfesional,
                      ),
                      const SizedBox(height: 8),
                      _construirLineaEtiquetaNegrita(
                        etiqueta: context.tr('Especialidad:', 'Specialty:'),
                        valor: cita.especialidadProfesional,
                      ),
                      const SizedBox(height: 8),
                      _construirLineaEtiquetaNegrita(
                        etiqueta: context.tr('Fecha:', 'Date:'),
                        valor: _formatearFechaDetalle(cita.fecha),
                      ),
                      const SizedBox(height: 8),
                      _construirLineaEtiquetaNegrita(
                        etiqueta: context.tr('Horario:', 'Time:'),
                        valor: horarioConDuracion,
                      ),
                      const SizedBox(height: 8),
                      _construirLineaEtiquetaNegrita(
                        etiqueta: context.tr('Modalidad:', 'Format:'),
                        valor: TraduccionesPsicobloom.etiquetaModalidad(
                          cita.modalidadProfesional,
                        ),
                      ),
                      if (cita.debeMostrarDireccionConsultorio) ...[
                        const SizedBox(height: 8),
                        _construirLineaEtiquetaNegrita(
                          etiqueta: cita.esModalidadHibrida
                              ? context.tr(
                                  'Consultorio (si es presencial):',
                                  'Office (if in-person):',
                                )
                              : context.tr('Consultorio:', 'Office:'),
                          valor: cita.direccionConsultorio,
                        ),
                      ],
                      if (errorAdelantos != null) ...[
                        const SizedBox(height: 14),
                        Divider(color: paleta.colorBorde, height: 1),
                        const SizedBox(height: 14),
                        _construirErrorAdelanto(cita),
                      ] else if (adelanto != null) ...[
                        const SizedBox(height: 14),
                        Divider(color: paleta.colorBorde, height: 1),
                        const SizedBox(height: 14),
                        _construirResumenAdelantoDetalle(
                          cita,
                          adelanto,
                          permiteCancelar: permiteCancelar,
                        ),
                      ] else if (pagoCompleto != null) ...[
                        const SizedBox(height: 14),
                        Divider(color: paleta.colorBorde, height: 1),
                        const SizedBox(height: 14),
                        _construirResumenPagoCompletoDetalle(
                          cita,
                          pagoCompleto,
                        ),
                      ],
                      const SizedBox(height: 16),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (mostrarBotonVerdeAdelanto) ...[
                              Expanded(
                                child: _construirBotonAccionInferior(
                                  clave: Key(
                                    'botonVerAdelantoPaciente_${cita.idCita}',
                                  ),
                                  icono: Icons.payments_outlined,
                                  etiqueta: context.tr(
                                    'Ver Adelanto',
                                    'View Deposit',
                                  ),
                                  colorFondo: paleta.colorFondoExito,
                                  colorBorde: paleta.colorExito.withValues(
                                    alpha: 0.42,
                                  ),
                                  colorContenido: paleta.colorExito,
                                  alPresionar: () => unawaited(
                                    _ejecutarYRefrescar(
                                      () => widget.alAbrirDetalleAdelanto(
                                        cita,
                                        permiteCancelar: permiteCancelar,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                            ] else if (mostrarBotonVerdePagoCompleto) ...[
                              Expanded(
                                child: _construirBotonAccionInferior(
                                  clave: Key(
                                    'botonVerComprobantePagoCompleto_${cita.idCita}',
                                  ),
                                  icono: pagoCompleto.tieneComprobante
                                      ? Icons.receipt_long_outlined
                                      : Icons.qr_code_2_rounded,
                                  etiqueta: context.tr(
                                    'Ver comprobante',
                                    'View receipt',
                                  ),
                                  colorFondo: paleta.colorFondoExito,
                                  colorBorde: paleta.colorExito.withValues(
                                    alpha: 0.42,
                                  ),
                                  colorContenido: paleta.colorExito,
                                  alPresionar: () => unawaited(
                                    _ejecutarYRefrescar(
                                      () => widget.alAbrirPagoCompleto(
                                        cita,
                                        pagoCompleto,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                            ],
                            Expanded(
                              child: _construirBotonAccionInferior(
                                clave: Key(
                                  'botonVerHistorialCita_${cita.idCita}',
                                ),
                                icono: Icons.history_rounded,
                                etiqueta: context.tr('Historial', 'History'),
                                colorFondo: paleta.colorLavanda.withValues(
                                  alpha: 0.72,
                                ),
                                colorBorde: paleta.colorPrincipal.withValues(
                                  alpha: 0.35,
                                ),
                                colorContenido: paleta.colorPrincipalOscuro,
                                alPresionar: () => unawaited(
                                  _abrirGestionReserva(
                                    cita,
                                    modo: ModoGestionReserva.historial,
                                  ),
                                ),
                              ),
                            ),
                            if (permiteCancelar) ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: _construirBotonAccionInferior(
                                  clave: Key(
                                    'botonCancelarCita_${cita.idCita}',
                                  ),
                                  icono: Icons.event_busy_outlined,
                                  etiqueta: context.tr(
                                    'Cancelar cita',
                                    'Cancel appointment',
                                  ),
                                  colorFondo: paleta.colorFondoError,
                                  colorBorde: paleta.colorError.withValues(
                                    alpha: 0.4,
                                  ),
                                  colorContenido: paleta.colorError,
                                  alPresionar: () => unawaited(
                                    _abrirGestionReserva(
                                      cita,
                                      modo: ModoGestionReserva.cancelar,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _construirCabeceraSuperior(
    PaletaPsicobloom paleta,
    CitaPaciente cita,
    DateTime referenciaUtc,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            BackButton(
              key: const Key('botonVolverDetalleCitaPaciente'),
              color: paleta.colorTexto,
              style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
              onPressed: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  context.tr('Detalle de la cita', 'Appointment details'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: paleta.colorTexto,
                  ),
                ),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Text(
            _subtituloSeccion(cita, referenciaUtc),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: paleta.colorTextoSecundario,
            ),
          ),
        ),
      ],
    );
  }

  /// Renderiza unicamente la etiqueta en negrita y el valor en peso regular.
  Widget _construirLineaEtiquetaNegrita({
    required String etiqueta,
    required String valor,
  }) {
    final paleta = context.paleta;
    return Text.rich(
      TextSpan(
        style: TextStyle(fontSize: 13.5, color: paleta.colorTexto, height: 1.3),
        children: [
          TextSpan(
            text: '$etiqueta ',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          TextSpan(
            text: valor,
            style: const TextStyle(fontWeight: FontWeight.w400),
          ),
        ],
      ),
    );
  }

  Widget _construirResumenAdelantoDetalle(
    CitaPaciente cita,
    ResumenAdelantoCita adelanto, {
    required bool permiteCancelar,
  }) {
    final paleta = context.paleta;
    final (etiqueta, fondo, colorTexto) = _resolverEstadoAdelantoVisible(
      adelanto,
    );

    return Container(
      key: Key('resumenAdelantoPaciente_${adelanto.idCita}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr(
                    'Adelanto: ${adelanto.textoMontoAdelanto}',
                    'Deposit: ${adelanto.textoMontoAdelanto}',
                  ),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: paleta.colorTexto,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: fondo,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    etiqueta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: colorTexto,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (adelanto.requiereAccionPaciente &&
              cita.esPendiente &&
              permiteCancelar) ...[
            const SizedBox(height: 12),
            ElevatedButton.icon(
              key: Key('botonRealizarAdelantoDetalle_${cita.idCita}'),
              onPressed: () => unawaited(
                _ejecutarYRefrescar(
                  () => widget.alAbrirDetalleAdelanto(
                    cita,
                    permiteCancelar: permiteCancelar,
                  ),
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: paleta.colorPrincipal,
                foregroundColor: paleta.colorSobrePrincipal,
                minimumSize: const Size(double.infinity, 46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.payments_outlined, size: 18),
              label: Text(
                context.tr('Realizar adelanto', 'Pay deposit'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirResumenPagoCompletoDetalle(
    CitaPaciente cita,
    PagoCompletoCita pago,
  ) {
    final paleta = context.paleta;
    final mostrarBotonPagar =
        cita.esFinalizada && !pago.tieneComprobante && pago.puedeAdjuntar;

    return Container(
      key: Key('resumenPagoCompletoPaciente_${cita.idCita}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr(
                    'Valor de la consulta: ${pago.textoPrecioConsulta}',
                    'Consultation fee: ${pago.textoPrecioConsulta}',
                  ),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: paleta.colorTexto,
                  ),
                ),
              ),
              if (pago.tieneComprobante)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: paleta.colorFondoInformacion,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    context.tr('Comprobante adjuntado', 'Receipt attached'),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: paleta.colorInformacion,
                    ),
                  ),
                ),
            ],
          ),
          if (cita.esPendiente || cita.esConfirmada) ...[
            const SizedBox(height: 4),
            Text(
              context.tr(
                'El pago completo se habilita al finalizar la atención.',
                'Full payment becomes available once the session is completed.',
              ),
              style: TextStyle(
                fontSize: 12,
                color: paleta.colorTextoSecundario,
              ),
            ),
          ],
          if (mostrarBotonPagar) ...[
            const SizedBox(height: 12),
            ElevatedButton.icon(
              key: Key('botonRealizarPagoCompletoDetalle_${cita.idCita}'),
              onPressed: () => unawaited(
                _ejecutarYRefrescar(
                  () => widget.alAbrirPagoCompleto(cita, pago),
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: paleta.colorExito,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.qr_code_2_rounded, size: 18),
              label: Text(
                context.tr('Realizar pago', 'Make payment'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirErrorAdelanto(CitaPaciente cita) {
    final paleta = context.paleta;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: paleta.colorFondoAdvertencia,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              context.tr(
                'No se pudo comprobar el estado de adelanto de esta cita.',
                'Could not check the deposit status for this appointment.',
              ),
              style: TextStyle(
                fontSize: 12,
                color: paleta.colorAdvertencia,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: widget.estaCargandoAdelantos()
                ? null
                : () => unawaited(_ejecutarYRefrescar(widget.alRecargar)),
            icon: const Icon(Icons.refresh_rounded, size: 17),
            label: Text(context.tr('Reintentar', 'Retry')),
          ),
        ],
      ),
    );
  }

  Widget _construirBotonAccionInferior({
    required Key clave,
    required IconData icono,
    required String etiqueta,
    required Color colorFondo,
    required Color colorBorde,
    required Color colorContenido,
    required VoidCallback alPresionar,
  }) {
    return Semantics(
      button: true,
      label: etiqueta,
      child: Material(
        color: colorFondo,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: clave,
          borderRadius: BorderRadius.circular(14),
          onTap: alPresionar,
          child: Container(
            constraints: const BoxConstraints(minHeight: 72, minWidth: 44),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colorBorde),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icono, size: 22, color: colorContenido),
                const SizedBox(height: 6),
                Text(
                  etiqueta,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colorContenido,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
