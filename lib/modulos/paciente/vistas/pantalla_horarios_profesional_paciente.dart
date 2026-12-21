import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/componentes/tarjeta_info_economica_profesional.dart';
import 'package:boom/modulos/paciente/controladores/controlador_citas_paciente.dart';
import 'package:boom/modulos/paciente/controladores/controlador_info_economica_profesional.dart';
import 'package:boom/modulos/paciente/modelos/cita_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_info_economica_profesional.dart';
import 'package:boom/modulos/profesional/modelos/horario_disponibilidad.dart';
import 'package:boom/nucleo/componentes/calendario_mensual_bloom.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/componentes/notificacion_flotante_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

import 'pantalla_mis_citas_paciente.dart';

class PantallaHorariosProfesionalPaciente extends StatefulWidget {
  const PantallaHorariosProfesionalPaciente({
    super.key,
    required this.profesional,
    this.servicioCitas,
    this.servicioInfoEconomica,
  });

  final Profesional profesional;
  final ServicioCitasPaciente? servicioCitas;
  final ServicioInfoEconomicaProfesional? servicioInfoEconomica;

  @override
  State<PantallaHorariosProfesionalPaciente> createState() =>
      _PantallaHorariosProfesionalPacienteState();
}

class _PantallaHorariosProfesionalPacienteState
    extends State<PantallaHorariosProfesionalPaciente>
    with WidgetsBindingObserver {
  late final ControladorCitasPaciente _controlador;
  late final ControladorInfoEconomicaProfesional _controladorInfoEconomica;
  bool _aceptaCondicionesAdelanto = false;
  String? _ultimaVersionOfertaVista;
  late DateTime _mesVisibleCalendario;
  DateTime? _fechaFiltroCalendario;
  bool _mesInicialSincronizado = false;
  bool? _calendarioExpandidoManual;

  String get _idProfesionalEfectivo => widget.profesional.idProfesionalEfectivo;

  bool get _debeConsultarInfoEconomica =>
      ConfiguracionSupabase.estaConfigurado ||
      widget.servicioInfoEconomica != null;

  bool get _puedeEnviarSegunInfoEconomica {
    if (!_debeConsultarInfoEconomica) {
      return true;
    }
    if (_controladorInfoEconomica.estaCargando ||
        _controladorInfoEconomica.mensajeError != null) {
      return false;
    }
    final info = _controladorInfoEconomica.info;
    if (info == null || !info.profesionalVisible) {
      return false;
    }
    if (info.exigeAdelanto && !_aceptaCondicionesAdelanto) {
      return false;
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controlador = ControladorCitasPaciente(servicio: widget.servicioCitas)
      ..addListener(_actualizarVista);
    _mesVisibleCalendario = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
      HorarioDisponibilidad.obtenerAhoraEnEcuador(
        referenciaUtc: _controlador.obtenerAhoraUtc(),
      ),
    );
    _controladorInfoEconomica = ControladorInfoEconomicaProfesional(
      servicio: widget.servicioInfoEconomica,
    )..addListener(_actualizarVista);
    unawaited(_controlador.cargarHorariosDisponibles(_idProfesionalEfectivo));
    if (_debeConsultarInfoEconomica) {
      unawaited(_controladorInfoEconomica.cargar(_idProfesionalEfectivo));
    }
  }

  @override
  void didUpdateWidget(
    covariant PantallaHorariosProfesionalPaciente oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profesional.idProfesionalEfectivo != _idProfesionalEfectivo) {
      unawaited(_controlador.cargarHorariosDisponibles(_idProfesionalEfectivo));
      if (_debeConsultarInfoEconomica) {
        unawaited(_controladorInfoEconomica.cargar(_idProfesionalEfectivo));
      }
    }
  }

  void _actualizarVista() {
    if (!mounted) return;
    final versionActual = _controladorInfoEconomica.info?.versionOferta;
    if (versionActual != _ultimaVersionOfertaVista) {
      _ultimaVersionOfertaVista = versionActual;
      _aceptaCondicionesAdelanto = false;
    }
    if (!_mesInicialSincronizado &&
        _controlador.horariosDisponibles.isNotEmpty) {
      _mesInicialSincronizado = true;
      _mesVisibleCalendario = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
        _controlador.horariosDisponibles.first.fecha,
      );
    }
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(_recargarPantalla());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controlador.removeListener(_actualizarVista);
    _controlador.dispose();
    _controladorInfoEconomica.removeListener(_actualizarVista);
    _controladorInfoEconomica.dispose();
    super.dispose();
  }

  Future<void> _enviarSolicitud() async {
    if (!_puedeEnviarSegunInfoEconomica) {
      return;
    }
    final info = _controladorInfoEconomica.info;
    final exigeAdelanto = info != null && info.exigeAdelanto;
    final enviada = await _controlador.enviarSolicitudCita(
      idProfesional: _idProfesionalEfectivo,
      aceptaCondicionesAdelanto: exigeAdelanto
          ? _aceptaCondicionesAdelanto
          : null,
      versionOfertaAdelanto: exigeAdelanto ? info.versionOferta : null,
    );
    if (!mounted) return;
    if (enviada) {
      setState(() => _aceptaCondicionesAdelanto = false);
      NotificacionFlotanteBloom.mostrar(
        context,
        clave: const Key('avisoSolicitudCitaEnviadaPaciente'),
        mensaje: context.tr(
          'Solicitud de cita enviada. Quedó pendiente de confirmación.',
          'Appointment request sent. It is pending confirmation.',
        ),
        tipo: TipoNotificacionFlotante.exito,
        icono: Icons.event_available_rounded,
      );
    } else if (_controlador.ofertaDesactualizada) {
      setState(() => _aceptaCondicionesAdelanto = false);
      NotificacionFlotanteBloom.mostrar(
        context,
        mensaje: context.tr(
          'Las condiciones de la consulta cambiaron. Revisa la información actualizada.',
          'Consultation terms changed. Please review the updated information.',
        ),
        tipo: TipoNotificacionFlotante.advertencia,
      );
      if (_debeConsultarInfoEconomica) {
        await _controladorInfoEconomica.cargar(_idProfesionalEfectivo);
      }
    } else if (_controlador.mensajeErrorSolicitud != null) {
      NotificacionFlotanteBloom.mostrar(
        context,
        mensaje: _controlador.mensajeErrorSolicitud!,
        tipo: TipoNotificacionFlotante.error,
      );
    }
  }

  Future<void> _abrirMisCitas() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            PantallaMisCitasPaciente(servicioCitas: widget.servicioCitas),
      ),
    );
    if (mounted) {
      unawaited(_recargarPantalla());
    }
  }

  Future<void> _recargarPantalla() async {
    await Future.wait([
      _controlador.cargarHorariosDisponibles(_idProfesionalEfectivo),
      if (_debeConsultarInfoEconomica)
        _controladorInfoEconomica.cargar(_idProfesionalEfectivo),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final prof = widget.profesional;
    final horarioSeleccionado = _controlador.horarioSeleccionado;
    final citaSolicitada = _controlador.ultimaCitaSolicitada;

    return Scaffold(
      backgroundColor: context.paleta.colorFondo,
      appBar: AppBar(
        title: Text(context.tr('Consultar horarios', 'View schedule')),
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: ContenedorRecargaBloom(
            alRecargar: _recargarPantalla,
            child: ListView(
              physics: ContenedorRecargaBloom.fisicaDesplazamiento,
              padding: const EdgeInsets.all(20),
              children: [
                _construirTarjetaProfesional(prof),
                const SizedBox(height: 16),
                if (citaSolicitada != null) ...[
                  _construirConfirmacionSolicitud(citaSolicitada),
                  const SizedBox(height: 16),
                ],
                if (_controlador.mensajeErrorSolicitud != null) ...[
                  _construirBannerErrorSolicitud(
                    _controlador.mensajeErrorSolicitud!,
                  ),
                  const SizedBox(height: 16),
                ],
                if (horarioSeleccionado != null) ...[
                  _construirResumenSolicitud(prof, horarioSeleccionado),
                  const SizedBox(height: 16),
                ],
                _construirSeccionListaHorarios(),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _construirTarjetaProfesional(Profesional prof) {
    final nombre = prof.nombre.trim().isNotEmpty
        ? prof.nombre.trim()
        : 'Profesional de PsicoBloom';
    final especialidad = prof.especialidad.trim().isNotEmpty
        ? prof.especialidad.trim()
        : 'Psicología General';
    final modalidad = prof.modalidad.trim().isNotEmpty
        ? prof.modalidad.trim()
        : 'Presencial';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            nombre,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: context.paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            context.tr(
              '$especialidad • Modalidad: $modalidad',
              '$especialidad • Format: ${TraduccionesPsicobloom.etiquetaModalidad(modalidad)}',
            ),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: context.paleta.colorPrincipal,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr(
              'Selecciona un intervalo completo disponible en hora de Ecuador continental (America/Guayaquil, UTC-05:00) para revisar el resumen y enviar tu solicitud de cita.',
              'Select an available time slot in Ecuador time (America/Guayaquil, UTC-05:00) to review the summary and send your appointment request.',
            ),
            style: TextStyle(
              fontSize: 12.5,
              color: context.paleta.colorTextoSecundario,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirBannerErrorSolicitud(String mensaje) {
    return Container(
      key: const Key('bannerErrorSolicitudCita'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.paleta.colorFondoError,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: context.paleta.colorError.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.error_outline_rounded,
            color: context.paleta.colorError,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              mensaje,
              style: TextStyle(
                color: context.paleta.colorError,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirConfirmacionSolicitud(CitaPaciente cita) {
    return Container(
      key: const Key('confirmacionSolicitudEnviada'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: context.paleta.colorSecundario.withValues(alpha: 0.5),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: context.paleta.colorMenta,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.mark_email_read_outlined,
                  color: context.paleta.colorSecundario,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.tr(
                    'Solicitud de cita enviada',
                    'Appointment request sent',
                  ),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorTexto,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF4E5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  cita.etiquetaEstado,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF9A5B13),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _controlador.mensajeExitoSolicitud ?? 'Tu solicitud fue registrada en estado pendiente de confirmación por el profesional.',
            style: TextStyle(
              fontSize: 13,
              color: context.paleta.colorTextoSecundario,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Profesional: ${cita.nombreProfesional}\nFecha: ${cita.fechaLegible}\nHorario: ${cita.rangoHorarioTexto} (${cita.duracionMinutos} minutos)',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: context.paleta.colorTexto,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: const Key('botonIrAMisCitasDesdeConfirmacion'),
              onPressed: _abrirMisCitas,
              icon: const Icon(Icons.calendar_month_outlined, size: 19),
              label: Text(context.tr('Mis citas', 'My appointments')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirResumenSolicitud(
    Profesional prof,
    HorarioDisponibilidad horario,
  ) {
    final nombreProfesional = prof.nombre.trim().isNotEmpty
        ? prof.nombre.trim()
        : 'Profesional de PsicoBloom';

    return Container(
      key: const Key('resumenSolicitudCita'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: context.paleta.colorPrincipal.withValues(alpha: 0.55),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.fact_check_outlined,
                color: context.paleta.colorPrincipal,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                context.tr(
                  'Resumen de solicitud de cita',
                  'Appointment request summary',
                ),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: context.paleta.colorTexto,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _construirFilaResumen(
            context.tr('Profesional', 'Professional'),
            nombreProfesional,
          ),
          const SizedBox(height: 6),
          _construirFilaResumen(
            context.tr('Fecha', 'Date'),
            horario.fechaLegible,
          ),
          const SizedBox(height: 6),
          _construirFilaResumen(
            context.tr('Hora de inicio', 'Start time'),
            horario.horaInicioNormalizada,
          ),
          const SizedBox(height: 6),
          _construirFilaResumen(
            context.tr('Hora de fin', 'End time'),
            horario.horaFinNormalizada,
          ),
          const SizedBox(height: 6),
          _construirFilaResumen(
            context.tr('Duración', 'Duration'),
            '${horario.duracionMinutos} min',
          ),
          if (_debeConsultarInfoEconomica) ...[
            const SizedBox(height: 12),
            TarjetaInfoEconomicaProfesional(
              controlador: _controladorInfoEconomica,
              alReintentar: () =>
                  unawaited(_controladorInfoEconomica.reintentar()),
              mostrarAvisoResumenSolicitud: true,
            ),
          ],
          if (_controladorInfoEconomica.info?.exigeAdelanto == true) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: _controlador.estaEnviandoSolicitud
                  ? null
                  : () => setState(
                      () => _aceptaCondicionesAdelanto =
                          !_aceptaCondicionesAdelanto,
                    ),
              borderRadius: BorderRadius.circular(10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    key: const Key('casillaAceptarCondicionesAdelanto'),
                    value: _aceptaCondicionesAdelanto,
                    activeColor: context.paleta.colorPrincipal,
                    onChanged: _controlador.estaEnviandoSolicitud
                        ? null
                        : (valor) => setState(
                            () => _aceptaCondicionesAdelanto = valor ?? false,
                          ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text(
                        context.tr(
                          'Acepto las condiciones de adelanto: límite hasta 24 horas antes de la cita para transferir y adjuntar comprobante privado, y revisión del profesional en hasta 12 horas.',
                          'I accept the deposit terms: transfer and upload the private receipt up to 24 hours before the appointment, with professional review within 12 hours.',
                        ),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: context.paleta.colorTexto,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: context.paleta.colorFondo,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: context.paleta.colorBorde),
            ),
            child: Text(
              context.tr(
                'Al enviar la solicitud, la cita quedará en estado pendiente y el horario se reservará para revisión del profesional.',
                'Once sent, the appointment will stay pending while the slot is reserved for the professional to review.',
              ),
              style: TextStyle(
                fontSize: 12.5,
                color: context.paleta.colorTextoSecundario,
                height: 1.3,
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: const Key('botonEnviarSolicitudCita'),
              onPressed:
                  (_controlador.estaEnviandoSolicitud ||
                      !_puedeEnviarSegunInfoEconomica)
                  ? null
                  : () => unawaited(_enviarSolicitud()),
              icon: _controlador.estaEnviandoSolicitud
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 18),
              label: Text(
                _controlador.estaEnviandoSolicitud
                    ? context.tr('Enviando solicitud...', 'Sending request...')
                    : context.tr('Enviar solicitud', 'Send request'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirFilaResumen(String etiqueta, String valor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 118,
          child: Text(
            '$etiqueta:',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: context.paleta.colorTextoSecundario,
            ),
          ),
        ),
        Expanded(
          child: Text(
            valor,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: context.paleta.colorTexto,
            ),
          ),
        ),
      ],
    );
  }

  Widget _construirSeccionListaHorarios() {
    if (_controlador.estaCargandoHorarios) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 38),
        child: Center(
          child: CircularProgressIndicator(
            color: context.paleta.colorPrincipal,
          ),
        ),
      );
    }

    if (_controlador.mensajeErrorHorarios != null) {
      return Container(
        key: const Key('estadoErrorHorariosPaciente'),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: context.paleta.colorFondoError,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: context.paleta.colorError.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          children: [
            Icon(
              Icons.error_outline_rounded,
              color: context.paleta.colorError,
              size: 28,
            ),
            const SizedBox(height: 10),
            Text(
              _controlador.mensajeErrorHorarios!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.paleta.colorError,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('botonReintentarHorariosPaciente'),
              onPressed: () => unawaited(
                _controlador.cargarHorariosDisponibles(_idProfesionalEfectivo),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(context.tr('Reintentar', 'Retry')),
            ),
          ],
        ),
      );
    }

    final horarios = _controlador.horariosDisponibles;
    if (horarios.isEmpty) {
      return Container(
        key: const Key('estadoSinHorariosDisponiblesPaciente'),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: context.paleta.colorSuperficie,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.paleta.colorBorde),
        ),
        child: Column(
          children: [
            Icon(
              Icons.event_busy_outlined,
              size: 36,
              color: context.paleta.colorPrincipal,
            ),
            SizedBox(height: 10),
            Text(
              'No hay horarios disponibles en este momento',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: context.paleta.colorTexto,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'El profesional aún no tiene intervalos futuros disponibles para reservar. Puedes consultar nuevamente más tarde o revisar otros profesionales del directorio.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: context.paleta.colorTextoSecundario,
                height: 1.35,
              ),
            ),
          ],
        ),
      );
    }

    final hoyEcuador = HorarioDisponibilidad.normalizarFechaSoloDia(
      HorarioDisponibilidad.obtenerAhoraEnEcuador(
        referenciaUtc: _controlador.obtenerAhoraUtc(),
      ),
    );
    final primerDiaMesActual = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
      hoyEcuador,
    );
    final conteoPorFechaIso = <String, int>{};
    for (final horario in horarios) {
      conteoPorFechaIso[horario.fechaIso] =
          (conteoPorFechaIso[horario.fechaIso] ?? 0) + 1;
    }

    final fechaFiltroIso = _fechaFiltroCalendario != null
        ? HorarioDisponibilidad.formatearFechaIso(_fechaFiltroCalendario!)
        : null;
    final horariosFiltrados = fechaFiltroIso == null
        ? horarios
        : horarios
              .where((horario) => horario.fechaIso == fechaFiltroIso)
              .toList(growable: false);
    final mostrarCalendarioExpandido =
        _calendarioExpandidoManual ?? conteoPorFechaIso.length > 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: context.paleta.colorSuperficie,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.paleta.colorBorde),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.calendar_month_rounded,
                    size: 18,
                    color: context.paleta.colorPrincipal,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Calendario de disponibilidad',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const Key('botonAlternarCalendarioHorariosPaciente'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () {
                      setState(() {
                        _calendarioExpandidoManual =
                            !mostrarCalendarioExpandido;
                      });
                    },
                    child: Text(
                      mostrarCalendarioExpandido ? 'Ocultar' : 'Ver mes',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
              if (mostrarCalendarioExpandido) ...[
                const SizedBox(height: 8),
                CalendarioMensualBloom(
                  claveContenedor: const Key(
                    'calendarioMensualHorariosPaciente',
                  ),
                  claveBotonMesAnterior: const Key(
                    'botonMesAnteriorHorariosPaciente',
                  ),
                  claveBotonMesSiguiente: const Key(
                    'botonMesSiguienteHorariosPaciente',
                  ),
                  claveBotonHoy: const Key('botonHoyHorariosPaciente'),
                  claveTextoMes: const Key('textoMesVisibleHorariosPaciente'),
                  prefijoClaveDia: 'celdaDiaHorariosPaciente',
                  mesVisible: _mesVisibleCalendario,
                  fechaSeleccionada: _fechaFiltroCalendario,
                  fechaHoy: hoyEcuador,
                  compacto: true,
                  puedeRetrocederMes: _mesVisibleCalendario.isAfter(
                    primerDiaMesActual,
                  ),
                  alCambiarMes: (nuevoMes) {
                    setState(() {
                      _mesVisibleCalendario = nuevoMes;
                    });
                  },
                  alIrAHoy: () {
                    setState(() {
                      _mesVisibleCalendario = primerDiaMesActual;
                      _fechaFiltroCalendario = null;
                    });
                  },
                  alSeleccionarFecha: (fecha) {
                    final normalizada =
                        HorarioDisponibilidad.normalizarFechaSoloDia(fecha);
                    setState(() {
                      if (_fechaFiltroCalendario != null &&
                          HorarioDisponibilidad.formatearFechaIso(
                                _fechaFiltroCalendario!,
                              ) ==
                              HorarioDisponibilidad.formatearFechaIso(
                                normalizada,
                              )) {
                        _fechaFiltroCalendario = null;
                      } else {
                        _fechaFiltroCalendario = normalizada;
                        _mesVisibleCalendario =
                            CalendarioMensualBloom.obtenerPrimerDiaDelMes(
                              normalizada,
                            );
                      }
                    });
                  },
                  constructorEstadoDia: (fechaDia) {
                    final iso = HorarioDisponibilidad.formatearFechaIso(
                      fechaDia,
                    );
                    final total = conteoPorFechaIso[iso] ?? 0;
                    final esPasado = fechaDia.isBefore(hoyEcuador);
                    return EstadoCeldaCalendario(
                      habilitado: !esPasado,
                      destacado: total > 0,
                      contadorPrincipal: total > 0 ? total : null,
                      indicadores: total > 0
                          ? <IndicadorDiaCalendario>[
                              IndicadorDiaCalendario(
                                color: context.paleta.colorExito,
                                etiquetaSemantica: total == 1
                                    ? '1 horario disponible'
                                    : '$total horarios disponibles',
                                cantidad: total,
                              ),
                            ]
                          : const <IndicadorDiaCalendario>[],
                    );
                  },
                  itemsLeyenda: <ItemLeyendaCalendario>[
                    ItemLeyendaCalendario(
                      color: context.paleta.colorExito,
                      etiqueta: 'Días con horarios disponibles',
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                _fechaFiltroCalendario == null
                    ? 'Horarios disponibles (${horarios.length})'
                    : 'Horarios del ${HorarioDisponibilidad.formatearFechaLegible(_fechaFiltroCalendario!)}',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: context.paleta.colorTexto,
                ),
              ),
            ),
            if (_fechaFiltroCalendario != null)
              TextButton(
                key: const Key('chipVerTodasFechasHorariosPaciente'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => setState(() => _fechaFiltroCalendario = null),
                child: Text(context.tr('Ver todas', 'View all')),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (horariosFiltrados.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.paleta.colorSuperficie,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.paleta.colorBorde),
            ),
            child: Text(
              'No hay turnos disponibles en esta fecha. Toca otro día resaltado en verde o pulsa "Ver todas".',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: context.paleta.colorTextoSecundario,
              ),
            ),
          )
        else
          ...horariosFiltrados.map((horario) {
            final seleccionado =
                _controlador.horarioSeleccionado?.idDisponibilidad ==
                horario.idDisponibilidad;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _construirTarjetaHorarioDisponible(horario, seleccionado),
            );
          }),
      ],
    );
  }

  Widget _construirTarjetaHorarioDisponible(
    HorarioDisponibilidad horario,
    bool seleccionado,
  ) {
    return Material(
      color: seleccionado
          ? context.paleta.colorLavanda.withValues(alpha: 0.45)
          : context.paleta.colorSuperficie,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: Key('opcionHorarioDisponible_${horario.idDisponibilidad}'),
        onTap: _controlador.estaEnviandoSolicitud
            ? null
            : () => _controlador.seleccionarHorario(horario),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: seleccionado
                  ? context.paleta.colorPrincipal
                  : context.paleta.colorBorde,
              width: seleccionado ? 1.6 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Icon(
                seleccionado
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: seleccionado
                    ? context.paleta.colorPrincipal
                    : context.paleta.colorTextoSecundario,
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      horario.fechaLegible,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${horario.rangoHorarioTexto} • ${horario.duracionMinutos} minutos',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: context.paleta.colorPrincipalOscuro,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: context.paleta.colorMenta,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  seleccionado ? 'Seleccionado' : 'Disponible',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorSecundario,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
