import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/adelanto_cita.dart';
import 'package:boom/modelos/gestion_cancelacion_cita.dart';
import 'package:boom/modelos/pago_completo_cita.dart';
import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/paciente/componentes/barra_navegacion_paciente.dart';
import 'package:boom/modulos/paciente/componentes/navegacion_lateral_paciente.dart';
import 'package:boom/modulos/paciente/componentes/tarjeta_profesional.dart';
import 'package:boom/modulos/paciente/controladores/controlador_calificaciones_paciente.dart';
import 'package:boom/modulos/paciente/controladores/controlador_citas_paciente.dart';
import 'package:boom/modulos/paciente/modelos/calificacion_profesional.dart';
import 'package:boom/modulos/paciente/modelos/cita_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_calificaciones_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/profesional/modelos/horario_disponibilidad.dart';
import 'package:boom/nucleo/componentes/calendario_mensual_bloom.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/componentes/hoja_detalle_adelanto_cita.dart';
import 'package:boom/nucleo/componentes/hoja_exportacion_horarios_citas.dart';
import 'package:boom/nucleo/componentes/hoja_pago_completo_cita.dart';
import 'package:boom/nucleo/controladores/controlador_pagos_completos_citas.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/ilustracion_adaptativa_bloom.dart';
import 'package:boom/nucleo/componentes/notificacion_flotante_bloom.dart';
import 'package:boom/nucleo/componentes/pantalla_gestion_cancelacion_cita.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_exportacion_agenda_citas.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_pagos_completos_citas.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/repositorios/repositorio_profesionales.dart';
import 'package:boom/repositorios/repositorio_profesionales_supabase.dart';

import 'pantalla_buscar_profesionales.dart';

enum FiltroHistorialPaciente { todas, porCalificar }

class PantallaMisCitasPaciente extends StatefulWidget {
  const PantallaMisCitasPaciente({
    super.key,
    this.servicioCitas,
    this.servicioAdelantos = const ServicioAdelantosCitas(),
    this.servicioPagosCompletos = const ServicioPagosCompletosCitas(),
    this.servicioCalificaciones,
    this.perfilInicial,
    this.servicioSesion = const ServicioSesion(),
    this.repositorio,
    this.seccionInicial,
    this.fechaInicialSeleccionada,
    this.idCitaCalificarInicial,
    this.guardadorArchivo =
        ServicioExportacionAgendaCitas.guardarArchivoEnDispositivo,
    this.servicioNotificaciones = const ServicioNotificacionesSistema(),
  });

  final ServicioCitasPaciente? servicioCitas;
  final ServicioAdelantosCitas servicioAdelantos;
  final ServicioPagosCompletosCitas servicioPagosCompletos;
  final ServicioCalificacionesPaciente? servicioCalificaciones;
  final PerfilUsuario? perfilInicial;
  final ServicioSesion servicioSesion;
  final RepositorioProfesionales? repositorio;
  final SeccionMisCitas? seccionInicial;
  final DateTime? fechaInicialSeleccionada;
  final String? idCitaCalificarInicial;
  final GuardadorArchivoExportacion guardadorArchivo;
  final ServicioNotificacionesSistema servicioNotificaciones;

  @override
  State<PantallaMisCitasPaciente> createState() =>
      _PantallaMisCitasPacienteState();
}

class _PantallaMisCitasPacienteState extends State<PantallaMisCitasPaciente>
    with WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _claveScaffold = GlobalKey<ScaffoldState>();
  late final ControladorCitasPaciente _controlador;
  late final ControladorCalificacionesPaciente _controladorCalificaciones;
  late final ControladorPagosCompletosCitas _controladorPagosCompletos;
  Timer? _temporizadorCambioEstado;
  Map<String, ResumenAdelantoCita> _adelantosPorCita = const {};
  Map<String, String> _fotosPorProfesional = const {};
  bool _cargandoAdelantos = false;
  String? _errorAdelantos;
  late DateTime _mesVisibleCalendario;
  DateTime? _fechaFiltroCalendario;
  bool _mostrarCalendarioMensual = true;
  bool _estaExportando = false;
  FiltroHistorialPaciente _filtroHistorial = FiltroHistorialPaciente.todas;
  bool _aperturaNotificacionProcesada = false;

  bool get _debeConsultarAdelantos =>
      ConfiguracionSupabase.estaConfigurado ||
      widget.servicioAdelantos.ejecutorRpc != null ||
      widget.servicioAdelantos.lectorUsuarioActualId != null ||
      widget.servicioAdelantos.runtimeType != ServicioAdelantosCitas;

  bool get _debeConsultarPagosCompletos =>
      ConfiguracionSupabase.estaConfigurado ||
      widget.servicioPagosCompletos.ejecutorRpc != null ||
      widget.servicioPagosCompletos.lectorUsuarioActualId != null ||
      widget.servicioPagosCompletos.subidorComprobantePrivado != null ||
      widget.servicioPagosCompletos.runtimeType != ServicioPagosCompletosCitas;

  bool get _debeConsultarFotosProfesionales =>
      widget.repositorio != null || ConfiguracionSupabase.estaConfigurado;

  bool get _debeConsultarCalificaciones =>
      ConfiguracionSupabase.estaConfigurado ||
      widget.servicioCalificaciones?.ejecutorRpc != null ||
      widget.servicioCalificaciones?.lectorUsuarioActualId != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controlador = ControladorCitasPaciente(
      servicio: widget.servicioCitas,
      seccionInicial: widget.seccionInicial,
    )..addListener(_alCambiarControlador);
    _controladorCalificaciones = ControladorCalificacionesPaciente(
      servicio: widget.servicioCalificaciones,
    )..addListener(_alCambiarCalificaciones);
    _controladorPagosCompletos = ControladorPagosCompletosCitas(
      servicio: widget.servicioPagosCompletos,
    )..addListener(_alCambiarPagosCompletos);
    final hoyEcuador = HorarioDisponibilidad.normalizarFechaSoloDia(
      HorarioDisponibilidad.obtenerAhoraEnEcuador(
        referenciaUtc: _controlador.obtenerAhoraUtc(),
      ),
    );
    _fechaFiltroCalendario = widget.fechaInicialSeleccionada != null
        ? HorarioDisponibilidad.normalizarFechaSoloDia(
            widget.fechaInicialSeleccionada!,
          )
        : null;
    _mostrarCalendarioMensual = widget.fechaInicialSeleccionada != null;
    _mesVisibleCalendario = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
      _fechaFiltroCalendario ?? hoyEcuador,
    );
    unawaited(_recargarTodo());
    unawaited(
      NavegacionLateralPaciente.refrescarConteoNotificaciones(
        widget.servicioNotificaciones,
      ),
    );
  }

  Future<void> _recargarTodo() async {
    await Future.wait([
      _controlador.cargarCitasPropias(),
      _cargarAdelantos(),
      if (_debeConsultarPagosCompletos)
        _controladorPagosCompletos.cargarPagosPropios(),
      _cargarFotosProfesionales(),
      if (_debeConsultarCalificaciones)
        _controladorCalificaciones.cargarCalificacionesPropias(),
    ]);
    if (mounted &&
        widget.idCitaCalificarInicial != null &&
        !_aperturaNotificacionProcesada) {
      unawaited(
        _procesarAperturaNotificacionCalificar(widget.idCitaCalificarInicial!),
      );
    }
  }

  Future<void> _procesarAperturaNotificacionCalificar(String idCita) async {
    if (_aperturaNotificacionProcesada || !mounted) {
      return;
    }
    _aperturaNotificacionProcesada = true;

    final idLimpio = idCita.trim();
    if (idLimpio.isEmpty) {
      return;
    }

    if (_controlador.mensajeErrorCitasPropias != null ||
        (_debeConsultarCalificaciones &&
            _controladorCalificaciones.errorCarga != null)) {
      AvisoTemporalBloom.mostrarError(
        context,
        mensaje: 'No pudimos verificar esa atención en este momento. Inténtalo de nuevo.',
      );
      return;
    }

    CitaPaciente? citaObjetivo;
    for (final cita in _controlador.citasPropias) {
      if (cita.idCita == idLimpio) {
        citaObjetivo = cita;
        break;
      }
    }

    if (citaObjetivo == null) {
      AvisoTemporalBloom.mostrarInformacion(
        context,
        mensaje: 'No encontramos esa atención en tu cuenta.',
      );
      return;
    }

    final califProf = _controladorCalificaciones.calificacionDeProfesional(
      citaObjetivo.idProfesional,
    );
    if (_controladorCalificaciones.esCitaCalificable(citaObjetivo)) {
      await _abrirDialogoCalificacion(
        citaObjetivo,
        tieneValoracionPrevia: califProf?.tieneValoracion == true,
      );
      return;
    }

    if (califProf != null && califProf.idUltimaCita == citaObjetivo.idCita) {
      AvisoTemporalBloom.mostrarInformacion(
        context,
        mensaje: 'Esta atención ya fue calificada',
      );
    } else {
      AvisoTemporalBloom.mostrarInformacion(
        context,
        mensaje: 'Esta atención ya no está disponible para calificar porque ya existe una valoración posterior o no cumple las condiciones.',
      );
    }
  }

  void _alCambiarCalificaciones() {
    if (mounted) {
      setState(() {});
    }
  }

  void _alCambiarPagosCompletos() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _cargarFotosProfesionales() async {
    if (!_debeConsultarFotosProfesionales) return;
    try {
      final repositorio =
          widget.repositorio ?? RepositorioProfesionalesSupabase();
      final profesionales = await repositorio.obtenerProfesionales();
      final mapa = <String, String>{};
      for (final prof in profesionales) {
        final url = prof.fotoUrl?.trim();
        if (url != null && url.isNotEmpty) {
          final idEfectivo = prof.idProfesionalEfectivo.trim();
          if (idEfectivo.isNotEmpty) {
            mapa[idEfectivo] = url;
          }
          final idBase = prof.id.trim();
          if (idBase.isNotEmpty) {
            mapa[idBase] = url;
          }
        }
      }
      if (mounted) {
        setState(() {
          _fotosPorProfesional = Map<String, String>.unmodifiable(mapa);
        });
      }
    } catch (_) {
      // Si no se puede consultar el directorio de fotos, la tarjeta muestra iniciales.
    }
  }

  Future<void> _cargarAdelantos() async {
    if (!_debeConsultarAdelantos) return;
    if (mounted) {
      setState(() {
        _cargandoAdelantos = true;
        _errorAdelantos = null;
      });
    }
    try {
      final mapa = await widget.servicioAdelantos
          .listarResumenAdelantosVisibles();
      if (mounted) {
        setState(() {
          _adelantosPorCita = mapa;
          _errorAdelantos = null;
          _cargandoAdelantos = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorAdelantos = ServicioAdelantosCitas.explicarError(error);
          _cargandoAdelantos = false;
        });
      }
    }
  }

  bool _puedeCancelarCita(CitaPaciente cita, DateTime referenciaUtc) {
    final esVencida = cita.esSolicitudPendienteVencida(
      referenciaUtc: referenciaUtc,
    );
    final estaEnCurso = cita.estaEnCursoEnEcuador(referenciaUtc: referenciaUtc);
    return (cita.esPendiente || cita.esConfirmada) &&
        !esVencida &&
        !estaEnCurso &&
        !cita.haFinalizadoEnEcuador(referenciaUtc: referenciaUtc);
  }

  ResumenCitaParaHistorial _construirResumenCita(CitaPaciente cita) {
    return ResumenCitaParaHistorial(
      nombrePersona: cita.nombreProfesional,
      rolPersona: context.tr('Profesional', 'Professional'),
      fechaLegible: cita.fechaLegible,
      rangoHorario: cita.duracionMinutos > 0
          ? '${cita.rangoHorarioTexto} (${cita.duracionMinutos} min)'
          : cita.rangoHorarioTexto,
      modalidad: TraduccionesPsicobloom.etiquetaModalidad(
        cita.modalidadProfesional,
      ),
      fechaSolicitudUtc: cita.fechaSolicitud,
    );
  }

  void _abrirDetalleAdelanto(
    String idCita, {
    bool? permiteCancelarReserva,
    ResumenCitaParaHistorial? resumenCita,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => HojaDetalleAdelantoCita(
          idCita: idCita,
          esProfesional: false,
          servicio: widget.servicioAdelantos,
          permiteCancelarReserva: permiteCancelarReserva,
          resumenCita: resumenCita,
          alActualizar: () => unawaited(_recargarTodo()),
        ),
      ),
    );
  }

  void _alCambiarControlador() {
    _programarProximoCambioTemporal();
    if (mounted) {
      setState(() {});
    }
  }

  /// Programa un unico temporizador exacto hasta el siguiente cambio real de
  /// estado (inicio/fin de cita o vencimiento de solicitud) sin polling continuo.
  void _programarProximoCambioTemporal() {
    _temporizadorCambioEstado?.cancel();
    _temporizadorCambioEstado = null;

    if (!mounted || _controlador.estaCargandoCitasPropias) {
      return;
    }

    final espera = _controlador.calcularTiempoHastaProximoCambioEstado();
    if (espera == null) {
      return;
    }

    _temporizadorCambioEstado = Timer(espera, () {
      if (!mounted) {
        return;
      }
      final huboCambio = _controlador.recalcularClasificacionTemporal();
      if (!huboCambio) {
        _programarProximoCambioTemporal();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controladorCalificaciones.sincronizarSesion();
      final huboCambio = _controlador.recalcularClasificacionTemporal();
      if (!huboCambio) {
        _programarProximoCambioTemporal();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _temporizadorCambioEstado?.cancel();
    _controlador.removeListener(_alCambiarControlador);
    _controlador.dispose();
    _controladorCalificaciones.removeListener(_alCambiarCalificaciones);
    _controladorCalificaciones.dispose();
    _controladorPagosCompletos.removeListener(_alCambiarPagosCompletos);
    _controladorPagosCompletos.dispose();
    super.dispose();
  }

  void _gestionarCambioPestana(int nuevoIndice) {
    NavegacionLateralPaciente.navegarAPestana(
      context,
      indiceActual: 3,
      nuevoIndice: nuevoIndice,
      perfil: widget.perfilInicial,
      servicioSesion: widget.servicioSesion,
      servicioNotificaciones: widget.servicioNotificaciones,
      repositorio: widget.repositorio,
    );
  }

  Future<void> _exportarMisCitasPaciente() async {
    if (_estaExportando) return;
    final formato =
        await DialogosArchivosAgendaBloom.mostrarSelectorFormatoExportacion(
          context: context,
          titulo: context.tr('Descargar mis citas', 'Download my appointments'),
          subtitulo: context.tr(
            'Guarda tus horarios agendados actualizados en Excel, CSV o PDF.',
            'Save your updated scheduled appointments as Excel, CSV, or PDF.',
          ),
          totalRegistros: _controlador.citasPropias.length,
          prefijoClaveOpcion: 'opcionExportarPaciente',
        );
    if (formato == null || !mounted) return;

    setState(() => _estaExportando = true);
    try {
      final archivo = ServicioExportacionAgendaCitas.generarReportePaciente(
        formato: formato,
        citas: _controlador.citasPropias,
        nombrePaciente:
            widget.perfilInicial?.nombreCompleto ??
            context.tr('Paciente PsicoBloom', 'PsicoBloom Patient'),
        referenciaUtc: _controlador.obtenerAhoraUtc(),
      );
      final ruta = await widget.guardadorArchivo(
        nombreArchivo: archivo.nombreArchivo,
        bytes: archivo.bytes,
        tipoMime: archivo.formato.tipoMime,
        tituloDialogo: context.tr(
          'Guardar mis citas agendadas',
          'Save my scheduled appointments',
        ),
      );
      if (!mounted || ruta == null) return;
      NotificacionFlotanteBloom.mostrar(
        context,
        mensaje: context.tr(
          'Citas descargadas en ${archivo.formato.nombreCorto} (${archivo.nombreArchivo}).',
          'Appointments downloaded as ${archivo.formato.nombreCorto} (${archivo.nombreArchivo}).',
        ),
        tipo: TipoNotificacionFlotante.exito,
      );
    } catch (_) {
      if (!mounted) return;
      NotificacionFlotanteBloom.mostrar(
        context,
        mensaje: context.tr(
          'No se pudo guardar el archivo de tus citas. Inténtalo nuevamente.',
          'Could not save your appointments file. Please try again.',
        ),
        tipo: TipoNotificacionFlotante.error,
      );
    } finally {
      if (mounted) {
        setState(() => _estaExportando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);

    return Scaffold(
      key: _claveScaffold,
      backgroundColor: paleta.colorFondo,
      drawer: NavegacionLateralPaciente.construirDrawerEstandar(
        context,
        perfil: widget.perfilInicial,
        servicioSesion: widget.servicioSesion,
        servicioNotificaciones: widget.servicioNotificaciones,
        repositorio: widget.repositorio,
        servicioCitas: widget.servicioCitas,
        citasIniciales: _controlador.citasPropias,
      ),
      bottomNavigationBar: BarraNavegacionPaciente(
        indiceSeleccionado: 3,
        alCambiarPestana: _gestionarCambioPestana,
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ContenedorRecargaBloom(
                alRecargar: _recargarTodo,
                child: ListView(
                  physics: ContenedorRecargaBloom.fisicaDesplazamiento,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  children: [
                    _construirEncabezado(),
                    const SizedBox(height: 14),
                    _construirSelectorSecciones(),
                    const SizedBox(height: 12),
                    _construirPanelCalendarioMensualPaciente(),
                    const SizedBox(height: 14),
                    _construirContenidoPrincipal(),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _construirEncabezado() {
    final paleta = TemaPsicobloom.paleta(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            BotonMenuIzquierdoPaciente(
              alPresionar: () => _claveScaffold.currentState?.openDrawer(),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  context.tr('Mis citas', 'My appointments'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    color: paleta.colorTexto,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ),
            IconButton(
              key: const Key('botonDescargarCitasPaciente'),
              tooltip: context.tr(
                'Descargar mis citas (Excel, CSV o PDF)',
                'Download my appointments (Excel, CSV, or PDF)',
              ),
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              onPressed:
                  (_estaExportando || _controlador.estaCargandoCitasPropias)
                  ? null
                  : _exportarMisCitasPaciente,
              icon: Icon(Icons.download_rounded, color: paleta.colorPrincipal),
            ),
            ValueListenableBuilder<int>(
              valueListenable: NavegacionLateralPaciente.contadorNoLeidas,
              builder: (context, noLeidas, _) {
                return BotonNotificacionesPaciente(
                  noLeidas: noLeidas,
                  alPresionar: () => unawaited(
                    NavegacionLateralPaciente.abrirCentroNotificaciones(
                      context,
                      servicioNotificaciones: widget.servicioNotificaciones,
                      perfilActual: widget.perfilInicial,
                      servicioSesion: widget.servicioSesion,
                      repositorio: widget.repositorio,
                      servicioCitas: widget.servicioCitas,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          context.tr(
            'Consulta y organiza tus solicitudes.',
            'Review and organize your appointment requests.',
          ),
          style: TextStyle(fontSize: 13.5, color: paleta.colorTextoSecundario),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: paleta.colorLavanda.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: paleta.colorBorde.withValues(alpha: 0.8)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _BanderaEcuadorPaciente(),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  context.tr(
                    'Horario de Ecuador (América/Guayaquil)',
                    'Ecuador time (America/Guayaquil)',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: paleta.colorPrincipalOscuro,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _construirPanelCalendarioMensualPaciente() {
    final referenciaUtc = _controlador.obtenerAhoraUtc();
    final hoyEcuador = HorarioDisponibilidad.normalizarFechaSoloDia(
      HorarioDisponibilidad.obtenerAhoraEnEcuador(referenciaUtc: referenciaUtc),
    );
    final todasLasCitas = _controlador.citasPropias;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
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
                  context.tr('Calendario mensual', 'Monthly calendar'),
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorPrincipalOscuro,
                  ),
                ),
              ),
              if (_fechaFiltroCalendario != null)
                TextButton.icon(
                  key: const Key('botonLimpiarFechaMisCitasPaciente'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  onPressed: () =>
                      setState(() => _fechaFiltroCalendario = null),
                  icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
                  label: Text(
                    context.tr('Ver todas', 'View all'),
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              IconButton(
                key: const Key('botonAlternarCalendarioMisCitas'),
                tooltip: _mostrarCalendarioMensual
                    ? context.tr('Ocultar calendario', 'Hide calendar')
                    : context.tr('Mostrar calendario', 'Show calendar'),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                onPressed: () => setState(
                  () => _mostrarCalendarioMensual = !_mostrarCalendarioMensual,
                ),
                icon: Icon(
                  _mostrarCalendarioMensual
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: context.paleta.colorPrincipalOscuro,
                ),
              ),
            ],
          ),
          if (_mostrarCalendarioMensual) ...[
            const SizedBox(height: 8),
            CalendarioMensualBloom(
              claveContenedor: const Key('calendarioMensualMisCitasPaciente'),
              claveBotonMesAnterior: const Key(
                'botonMesAnteriorMisCitasPaciente',
              ),
              claveBotonMesSiguiente: const Key(
                'botonMesSiguienteMisCitasPaciente',
              ),
              claveBotonHoy: const Key('botonHoyMisCitasPaciente'),
              claveTextoMes: const Key('textoMesVisibleMisCitasPaciente'),
              prefijoClaveDia: 'celdaDiaMisCitasPaciente',
              mesVisible: _mesVisibleCalendario,
              fechaSeleccionada: _fechaFiltroCalendario,
              fechaHoy: hoyEcuador,
              compacto: true,
              alCambiarMes: (nuevoMes) {
                setState(() => _mesVisibleCalendario = nuevoMes);
              },
              alIrAHoy: () {
                setState(() {
                  _mesVisibleCalendario =
                      CalendarioMensualBloom.obtenerPrimerDiaDelMes(hoyEcuador);
                  _fechaFiltroCalendario = null;
                });
              },
              alSeleccionarFecha: (fecha) {
                final normalizada =
                    HorarioDisponibilidad.normalizarFechaSoloDia(fecha);
                final iso = HorarioDisponibilidad.formatearFechaIso(
                  normalizada,
                );
                setState(() {
                  if (_fechaFiltroCalendario != null &&
                      HorarioDisponibilidad.formatearFechaIso(
                            _fechaFiltroCalendario!,
                          ) ==
                          iso) {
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
                final iso = HorarioDisponibilidad.formatearFechaIso(fechaDia);
                final citasDia = todasLasCitas
                    .where((c) => c.fechaIso == iso)
                    .toList(growable: false);
                final proximas = citasDia
                    .where(
                      (c) =>
                          c.clasificarSeccion(referenciaUtc: referenciaUtc) ==
                          SeccionMisCitas.proximas,
                    )
                    .length;
                final pendientes = citasDia
                    .where(
                      (c) =>
                          c.clasificarSeccion(referenciaUtc: referenciaUtc) ==
                          SeccionMisCitas.pendientes,
                    )
                    .length;
                final historial = citasDia.length - proximas - pendientes;
                return EstadoCeldaCalendario(
                  destacado: proximas > 0,
                  indicadores: <IndicadorDiaCalendario>[
                    if (proximas > 0)
                      IndicadorDiaCalendario(
                        color: context.paleta.colorExito,
                        etiquetaSemantica: proximas == 1
                            ? context.tr(
                                '1 cita próxima',
                                '1 upcoming appointment',
                              )
                            : context.tr(
                                '$proximas citas próximas',
                                '$proximas upcoming appointments',
                              ),
                        cantidad: proximas,
                      ),
                    if (pendientes > 0)
                      IndicadorDiaCalendario(
                        color: context.paleta.colorAdvertencia,
                        etiquetaSemantica: pendientes == 1
                            ? context.tr(
                                '1 solicitud pendiente',
                                '1 pending request',
                              )
                            : context.tr(
                                '$pendientes solicitudes pendientes',
                                '$pendientes pending requests',
                              ),
                        cantidad: pendientes,
                      ),
                    if (historial > 0)
                      IndicadorDiaCalendario(
                        color: context.paleta.colorTextoSecundario,
                        etiquetaSemantica: historial == 1
                            ? context.tr(
                                '1 registro en historial',
                                '1 history entry',
                              )
                            : context.tr(
                                '$historial registros en historial',
                                '$historial history entries',
                              ),
                        cantidad: historial,
                      ),
                  ],
                );
              },
              itemsLeyenda: <ItemLeyendaCalendario>[
                ItemLeyendaCalendario(
                  color: context.paleta.colorExito,
                  etiqueta: context.tr('Próximas', 'Upcoming'),
                ),
                ItemLeyendaCalendario(
                  color: context.paleta.colorAdvertencia,
                  etiqueta: context.tr('Pendientes', 'Pending'),
                ),
                ItemLeyendaCalendario(
                  color: context.paleta.colorTextoSecundario,
                  etiqueta: context.tr('Historial', 'History'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirSelectorSecciones() {
    final totalProximas = _controlador.citasProximas.length;
    final totalPendientes = _controlador.citasPendientes.length;
    final totalHistorial = _controlador.citasHistorial.length;

    return Container(
      key: const Key('selectorSeccionesMisCitas'),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.paleta.colorLavanda.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Row(
        children: [
          _construirOpcionSeccion(
            key: const Key('pestanaCitasProximas'),
            seccion: SeccionMisCitas.proximas,
            etiqueta: context.tr('Próximas', 'Upcoming'),
            cantidad: totalProximas,
          ),
          _construirOpcionSeccion(
            key: const Key('pestanaCitasPendientes'),
            seccion: SeccionMisCitas.pendientes,
            etiqueta: context.tr('Pendientes', 'Pending'),
            cantidad: totalPendientes,
          ),
          _construirOpcionSeccion(
            key: const Key('pestanaCitasHistorial'),
            seccion: SeccionMisCitas.historial,
            etiqueta: context.tr('Historial', 'History'),
            cantidad: totalHistorial,
          ),
        ],
      ),
    );
  }

  Widget _construirOpcionSeccion({
    required Key key,
    required SeccionMisCitas seccion,
    required String etiqueta,
    required int cantidad,
  }) {
    final seleccionada = _controlador.seccionSeleccionada == seccion;

    return Expanded(
      child: Semantics(
        button: true,
        selected: seleccionada,
        label: '$etiqueta ($cantidad)',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: key,
            borderRadius: BorderRadius.circular(12),
            onTap: () => _controlador.seleccionarSeccion(seccion),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              decoration: BoxDecoration(
                color: seleccionada
                    ? context.paleta.colorPrincipal
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                boxShadow: seleccionada
                    ? [
                        BoxShadow(
                          color: context.paleta.colorPrincipal.withValues(
                            alpha: 0.2,
                          ),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    seccion == SeccionMisCitas.proximas
                        ? Icons.event_available_rounded
                        : seccion == SeccionMisCitas.pendientes
                        ? Icons.hourglass_top_rounded
                        : Icons.history_rounded,
                    size: 14,
                    color: seleccionada
                        ? context.paleta.colorSobrePrincipal
                        : context.paleta.colorTextoSecundario,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      etiqueta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: seleccionada
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: seleccionada
                            ? context.paleta.colorSobrePrincipal
                            : context.paleta.colorTextoSecundario,
                      ),
                    ),
                  ),
                  if (cantidad > 0) ...[
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: seleccionada
                            ? Colors.white.withValues(alpha: 0.22)
                            : context.paleta.colorSuperficie,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$cantidad',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: seleccionada
                              ? context.paleta.colorSobrePrincipal
                              : context.paleta.colorPrincipalOscuro,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _construirContenidoPrincipal() {
    if (_controlador.estaCargandoCitasPropias) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 42),
        child: Center(
          child: CircularProgressIndicator(
            color: context.paleta.colorPrincipal,
          ),
        ),
      );
    }

    if (_controlador.mensajeErrorCitasPropias != null) {
      return Container(
        key: const Key('estadoErrorMisCitasPaciente'),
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
              _controlador.mensajeErrorCitasPropias!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.paleta.colorError,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('botonReintentarMisCitasPaciente'),
              onPressed: () => unawaited(_recargarTodo()),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(context.tr('Reintentar', 'Retry')),
            ),
          ],
        ),
      );
    }

    final fechaFiltroIso = _fechaFiltroCalendario != null
        ? HorarioDisponibilidad.formatearFechaIso(_fechaFiltroCalendario!)
        : null;
    final esHistorialSinFecha =
        _controlador.seccionSeleccionada == SeccionMisCitas.historial &&
        fechaFiltroIso == null;
    final filtroPorCalificarActivo =
        esHistorialSinFecha &&
        _debeConsultarCalificaciones &&
        _filtroHistorial == FiltroHistorialPaciente.porCalificar;

    final List<CitaPaciente> citasVisibles;
    if (fechaFiltroIso != null) {
      citasVisibles = _controlador.citasPropias
          .where((cita) => cita.fechaIso == fechaFiltroIso)
          .toList(growable: false);
    } else if (filtroPorCalificarActivo) {
      final elegibles = _controlador.citasHistorial
          .where(_controladorCalificaciones.esCitaCalificable)
          .toList();
      elegibles.sort((a, b) {
        final fechaFinA = a.finalizadaEn ?? a.fechaHoraFinEcuador;
        final fechaFinB = b.finalizadaEn ?? b.fechaHoraFinEcuador;
        final cmpFin = fechaFinB.compareTo(fechaFinA);
        if (cmpFin != 0) return cmpFin;
        final cmpInicio = b.fechaHoraInicioEcuador.compareTo(
          a.fechaHoraInicioEcuador,
        );
        if (cmpInicio != 0) return cmpInicio;
        return b.idCita.compareTo(a.idCita);
      });
      citasVisibles = List<CitaPaciente>.unmodifiable(elegibles);
    } else {
      citasVisibles = _controlador.citasVisiblesSeccionActual;
    }

    final paleta = context.paleta;
    Widget? barraFiltroHistorial;
    if (esHistorialSinFecha && _debeConsultarCalificaciones) {
      barraFiltroHistorial = Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              key: const Key('filtroHistorialTodas'),
              label: Text(context.tr('Todas', 'All')),
              selected: _filtroHistorial == FiltroHistorialPaciente.todas,
              backgroundColor: paleta.colorSuperficie,
              selectedColor: paleta.colorPrincipal,
              checkmarkColor: paleta.colorSobrePrincipal,
              side: BorderSide(
                color: _filtroHistorial == FiltroHistorialPaciente.todas
                    ? paleta.colorPrincipal
                    : paleta.colorBorde,
              ),
              labelStyle: TextStyle(
                color: _filtroHistorial == FiltroHistorialPaciente.todas
                    ? paleta.colorSobrePrincipal
                    : paleta.colorTexto,
                fontWeight: FontWeight.w600,
              ),
              onSelected: (_) {
                if (_filtroHistorial != FiltroHistorialPaciente.todas) {
                  setState(
                    () => _filtroHistorial = FiltroHistorialPaciente.todas,
                  );
                }
              },
            ),
            ChoiceChip(
              key: const Key('filtroHistorialPorCalificar'),
              label: Text(context.tr('Por calificar', 'To rate')),
              selected:
                  _filtroHistorial == FiltroHistorialPaciente.porCalificar,
              backgroundColor: paleta.colorSuperficie,
              selectedColor: paleta.colorPrincipal,
              checkmarkColor: paleta.colorSobrePrincipal,
              side: BorderSide(
                color: _filtroHistorial == FiltroHistorialPaciente.porCalificar
                    ? paleta.colorPrincipal
                    : paleta.colorBorde,
              ),
              labelStyle: TextStyle(
                color: _filtroHistorial == FiltroHistorialPaciente.porCalificar
                    ? paleta.colorSobrePrincipal
                    : paleta.colorTexto,
                fontWeight: FontWeight.w600,
              ),
              onSelected: (_) {
                if (_filtroHistorial != FiltroHistorialPaciente.porCalificar) {
                  setState(
                    () =>
                        _filtroHistorial = FiltroHistorialPaciente.porCalificar,
                  );
                }
              },
            ),
          ],
        ),
      );
    }

    if (filtroPorCalificarActivo &&
        _controladorCalificaciones.estaCargando &&
        _controladorCalificaciones.estado.porProfesional.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?barraFiltroHistorial,
          Padding(
            key: const Key('cargandoPorCalificarPaciente'),
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: CircularProgressIndicator(color: paleta.colorPrincipal),
            ),
          ),
        ],
      );
    }

    if (filtroPorCalificarActivo &&
        _controladorCalificaciones.errorCarga != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?barraFiltroHistorial,
          Container(
            key: const Key('avisoErrorCalificacionesPaciente'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: paleta.colorFondoAdvertencia,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: paleta.colorAdvertencia.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: paleta.colorAdvertencia,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _controladorCalificaciones.errorCarga!,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: paleta.colorAdvertencia,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const Key('botonReintentarCalificacionesPaciente'),
                  onPressed: _controladorCalificaciones.estaCargando
                      ? null
                      : () => unawaited(
                          _controladorCalificaciones
                              .cargarCalificacionesPropias(),
                        ),
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: Text(context.tr('Reintentar', 'Retry')),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (citasVisibles.isEmpty) {
      if (filtroPorCalificarActivo) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?barraFiltroHistorial,
            Container(
              key: const Key('estadoVacioPorCalificar'),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
              decoration: BoxDecoration(
                color: paleta.colorSuperficie,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: paleta.colorBorde),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.star_outline_rounded,
                    size: 36,
                    color: paleta.colorPrincipal,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    context.tr(
                      'No tienes atenciones por calificar',
                      'You have no appointments to rate',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: paleta.colorTexto,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      }
      if (fechaFiltroIso != null) {
        return Container(
          key: const Key('estadoSinCitasFechaSeleccionadaPaciente'),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          decoration: BoxDecoration(
            color: context.paleta.colorSuperficie,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.paleta.colorBorde),
          ),
          child: Column(
            children: [
              const IlustracionAdaptativaBloom(
                tipo: TipoIlustracionAdaptativa.pacienteProximasVacio,
                alto: 124,
              ),
              const SizedBox(height: 10),
              Text(
                context.tr(
                  'No tienes citas el ${HorarioDisponibilidad.formatearFechaLegible(_fechaFiltroCalendario!)}.',
                  'You have no appointments on ${TraduccionesPsicobloom.formatearFechaCortaConAnio(_fechaFiltroCalendario!, enIngles: true)}.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: context.paleta.colorTexto,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                context.tr(
                  'Elige otra fecha en el calendario o revisa todas tus reservas.',
                  'Pick another date on the calendar or view all your bookings.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: context.paleta.colorTextoSecundario,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => setState(() => _fechaFiltroCalendario = null),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                icon: const Icon(Icons.calendar_view_month_rounded, size: 18),
                label: Text(
                  context.tr(
                    'Mostrar todas mis citas',
                    'Show all my appointments',
                  ),
                ),
              ),
            ],
          ),
        );
      }
      if (_controlador.seccionSeleccionada == SeccionMisCitas.historial &&
          _debeConsultarCalificaciones &&
          _controladorCalificaciones.errorCarga == null) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?barraFiltroHistorial,
            _construirEstadoVacio(_controlador.seccionSeleccionada),
          ],
        );
      }
      return _construirEstadoVacio(_controlador.seccionSeleccionada);
    }

    final referenciaUtc = _controlador.obtenerAhoraUtc();

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?barraFiltroHistorial,
          if (fechaFiltroIso != null) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                context.tr(
                  'Mostrando citas del ${HorarioDisponibilidad.formatearFechaCompletaDia(_fechaFiltroCalendario!)}',
                  'Showing appointments for ${TraduccionesPsicobloom.formatearFechaCortaConAnio(_fechaFiltroCalendario!, enIngles: true)}',
                ),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.paleta.colorPrincipalOscuro,
                ),
              ),
            ),
          ],
          if (_controlador.seccionSeleccionada == SeccionMisCitas.historial &&
              _debeConsultarCalificaciones &&
              _controladorCalificaciones.errorCarga != null) ...[
            Container(
              key: const Key('avisoErrorCalificacionesPaciente'),
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: paleta.colorFondoAdvertencia,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: paleta.colorAdvertencia.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: paleta.colorAdvertencia,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _controladorCalificaciones.errorCarga!,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: paleta.colorAdvertencia,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    key: const Key('botonReintentarCalificacionesPaciente'),
                    onPressed: _controladorCalificaciones.estaCargando
                        ? null
                        : () => unawaited(
                            _controladorCalificaciones
                                .cargarCalificacionesPropias(),
                          ),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          ],
          ...citasVisibles.map(
            (cita) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _construirTarjetaCita(cita, referenciaUtc: referenciaUtc),
            ),
          ),
          if (fechaFiltroIso == null &&
              !filtroPorCalificarActivo &&
              _controlador.tieneMasCitasEnSeccionActual) ...[
            const SizedBox(height: 4),
            Center(
              child: OutlinedButton.icon(
                key: const Key('botonVerMasCitas'),
                onPressed: _controlador.mostrarMasCitas,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  tapTargetSize: MaterialTapTargetSize.padded,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  side: BorderSide(
                    color: context.paleta.colorBorde,
                    width: 1.2,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.expand_more_rounded, size: 18),
                label: Text(
                  _controlador.textoBotonVerMas,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirEstadoVacio(SeccionMisCitas seccion) {
    final String? rutaIlustracion;
    final TipoIlustracionAdaptativa? tipoVectorial;
    final Key claveIlustracion;
    final String mensaje;
    final String descripcion;
    final String textoBoton;
    final Key claveEstado;

    switch (seccion) {
      case SeccionMisCitas.proximas:
        rutaIlustracion = null;
        tipoVectorial = TipoIlustracionAdaptativa.pacienteProximasVacio;
        claveIlustracion = const Key('ilustracionPacienteProximasVacio');
        mensaje = context.tr(
          'No tienes citas próximas',
          'You have no upcoming appointments',
        );
        descripcion = context.tr(
          'Tu agenda está libre. Encuentra un profesional ideal para ti y agenda tu próxima sesión.',
          'Your schedule is open. Find the right professional for you and book your next session.',
        );
        textoBoton = context.tr('Buscar profesional', 'Find a specialist');
        claveEstado = const Key('estadoVacioCitas_proximas');
        break;
      case SeccionMisCitas.pendientes:
        rutaIlustracion = null;
        tipoVectorial = TipoIlustracionAdaptativa.pacientePendientesVacio;
        claveIlustracion = const Key('ilustracionPacientePendientesVacio');
        mensaje = context.tr(
          'No tienes solicitudes pendientes',
          'You have no pending requests',
        );
        descripcion = context.tr(
          'Estás al día. Cuando envíes una nueva solicitud de cita podrás seguir su confirmación aquí.',
          'You are all caught up. When you send a new appointment request, you can track its confirmation here.',
        );
        textoBoton = context.tr(
          'Explorar profesionales',
          'Explore professionals',
        );
        claveEstado = const Key('estadoVacioCitas_pendientes');
        break;
      case SeccionMisCitas.historial:
        rutaIlustracion =
            'assets/imagenes/ilustracion_paciente_historial_vacio.png';
        tipoVectorial = null;
        claveIlustracion = const Key('ilustracionPacienteHistorialVacio');
        mensaje = context.tr(
          'Todavía no tienes historial de citas',
          'You have no appointment history yet',
        );
        descripcion = context.tr(
          'Aquí guardaremos el resumen de tus sesiones pasadas, canceladas o rechazadas.',
          'We will keep a summary of your past, cancelled, or declined sessions here.',
        );
        textoBoton = context.tr('Comenzar ahora', 'Get started');
        claveEstado = const Key('estadoVacioCitas_historial');
        break;
    }

    return Container(
      key: claveEstado,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        children: [
          if (tipoVectorial != null)
            IlustracionAdaptativaBloom(
              key: claveIlustracion,
              tipo: tipoVectorial,
              alto: 158,
            )
          else
            ExcludeSemantics(
              child: Image.asset(
                rutaIlustracion!,
                key: claveIlustracion,
                height: 156,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: context.paleta.colorLavanda,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.spa_outlined,
                    size: 30,
                    color: context.paleta.colorPrincipal,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 14),
          Semantics(
            header: true,
            child: Text(
              mensaje,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
                color: context.paleta.colorTexto,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            descripcion,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              color: context.paleta.colorTextoSecundario,
              height: 1.38,
            ),
          ),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            key: Key('botonAccionEstadoVacio_${seccion.name}'),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => PantallaBuscarProfesionales(
                    repositorio: widget.repositorio,
                  ),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: context.paleta.colorPrincipal,
              foregroundColor: context.paleta.colorSobrePrincipal,
              minimumSize: const Size(200, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.search_rounded, size: 18),
            label: Text(
              textoBoton,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaCita(
    CitaPaciente cita, {
    required DateTime referenciaUtc,
  }) {
    final esVencida = cita.esSolicitudPendienteVencida(
      referenciaUtc: referenciaUtc,
    );
    final estaEnCurso = cita.estaEnCursoEnEcuador(referenciaUtc: referenciaUtc);
    final etiquetaEstado = cita.etiquetaEstadoEnEcuador(
      referenciaUtc: referenciaUtc,
    );

    final Color colorFondoEstado;
    final Color colorTextoEstado;
    final IconData iconoEstado;
    if (esVencida) {
      colorFondoEstado = context.paleta.colorSuperficieElevada;
      colorTextoEstado = context.paleta.colorTextoSecundario;
      iconoEstado = Icons.event_busy_rounded;
    } else if (cita.esPendiente) {
      colorFondoEstado = context.paleta.colorFondoAdvertencia;
      colorTextoEstado = context.paleta.colorAdvertencia;
      iconoEstado = Icons.hourglass_top_rounded;
    } else if (cita.esFinalizada) {
      colorFondoEstado = context.paleta.colorFondoExito;
      colorTextoEstado = context.paleta.colorExito;
      iconoEstado = Icons.task_alt_rounded;
    } else if (cita.esConfirmada) {
      colorFondoEstado = context.paleta.colorFondoExito;
      colorTextoEstado = context.paleta.colorExito;
      iconoEstado = Icons.check_circle_outline_rounded;
    } else {
      colorFondoEstado = context.paleta.colorFondoError;
      colorTextoEstado = context.paleta.colorError;
      iconoEstado = Icons.cancel_outlined;
    }

    final IconData iconoModalidad;
    if (cita.esModalidadVirtual) {
      iconoModalidad = Icons.videocam_outlined;
    } else if (cita.esModalidadHibrida) {
      iconoModalidad = Icons.devices_other_outlined;
    } else {
      iconoModalidad = Icons.person_pin_circle_outlined;
    }

    return Container(
      key: Key('tarjetaCitaPaciente_${cita.idCita}'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: estaEnCurso
              ? context.paleta.colorSecundario.withValues(alpha: 0.45)
              : context.paleta.colorBorde,
          width: estaEnCurso ? 1.3 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: context.paleta.colorPrincipal.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AvatarProfesional(
                key: Key('avatarProfesionalCita_${cita.idCita}'),
                nombre: cita.nombreProfesional,
                fotoUrl: _fotosPorProfesional[cita.idProfesional.trim()],
                tamano: 52,
                radio: 13,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cita.nombreProfesional,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      cita.especialidadProfesional,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: context.paleta.colorPrincipal,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (cita.puedeOcultarseEnEcuador(
                    referenciaUtc: referenciaUtc,
                  )) ...[
                    _construirBotonOcultarCita(cita),
                    const SizedBox(height: 4),
                  ],
                  Semantics(
                    label: context.tr(
                      'Estado de la cita: $etiquetaEstado',
                      'Appointment status: $etiquetaEstado',
                    ),
                    child: Container(
                      key: Key('chipEstadoCita_${cita.idCita}'),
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
                          Icon(iconoEstado, size: 14, color: colorTextoEstado),
                          const SizedBox(width: 4),
                          Text(
                            etiquetaEstado,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: colorTextoEstado,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (estaEnCurso) ...[
                    const SizedBox(height: 5),
                    Container(
                      key: Key('insigniaCitaEnCurso_${cita.idCita}'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: context.paleta.colorMenta,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.circle,
                            size: 7,
                            color: context.paleta.colorSecundario,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            context.tr('En curso', 'In progress'),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: context.paleta.colorSecundario,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: context.paleta.colorFondo,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: context.paleta.colorBorde.withValues(alpha: 0.7),
              ),
            ),
            child: Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [
                _construirDatoCompacto(
                  icono: Icons.event_outlined,
                  texto: cita.fechaLegible,
                  resaltado: true,
                ),
                _construirDatoCompacto(
                  icono: Icons.schedule_rounded,
                  texto: cita.duracionMinutos > 0
                      ? '${cita.rangoHorarioTexto} · ${cita.duracionMinutos} min'
                      : cita.rangoHorarioTexto,
                  resaltado: true,
                ),
                _construirDatoCompacto(
                  icono: iconoModalidad,
                  texto: TraduccionesPsicobloom.etiquetaModalidad(
                    cita.modalidadProfesional,
                  ),
                ),
              ],
            ),
          ),
          if (cita.debeMostrarDireccionConsultorio) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.location_on_outlined,
                    size: 16,
                    color: context.paleta.colorTextoSecundario,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    cita.esModalidadHibrida
                        ? context.tr(
                            'Consultorio (si es presencial): ${cita.direccionConsultorio}',
                            'Office (if in-person): ${cita.direccionConsultorio}',
                          )
                        : cita.direccionConsultorio,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: context.paleta.colorTextoSecundario,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (_errorAdelantos != null) ...[
            const SizedBox(height: 10),
            Container(
              key: Key('avisoErrorAdelantoPaciente_${cita.idCita}'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: context.paleta.colorFondoAdvertencia,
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
                        color: context.paleta.colorAdvertencia,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _cargandoAdelantos
                        ? null
                        : () => unawaited(_recargarTodo()),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: Text(context.tr('Reintentar', 'Retry')),
                  ),
                ],
              ),
            ),
          ] else if (_adelantosPorCita[cita.idCita] != null) ...[
            const SizedBox(height: 10),
            _construirResumenAdelantoPaciente(
              _adelantosPorCita[cita.idCita]!,
              permiteCancelarReserva: _puedeCancelarCita(cita, referenciaUtc),
              resumenCita: _construirResumenCita(cita),
            ),
          ] else if (_controladorPagosCompletos.pagoDeCita(cita.idCita) !=
              null) ...[
            const SizedBox(height: 10),
            _construirResumenPagoCompletoPaciente(
              cita,
              _controladorPagosCompletos.pagoDeCita(cita.idCita)!,
            ),
          ],
          if (cita.esPendiente ||
              cita.esConfirmada ||
              cita.esFinalizada ||
              cita.esCancelada ||
              cita.esRechazada)
            AccionesHistorialYCancelacion(
              idCita: cita.idCita,
              servicioAdelantos: widget.servicioAdelantos,
              permiteCancelar: _puedeCancelarCita(cita, referenciaUtc),
              resumenCita: _construirResumenCita(cita),
              alActualizar: () {
                if (mounted) unawaited(_recargarTodo());
              },
            ),
          if (_debeConsultarCalificaciones &&
              cita.clasificarSeccion(referenciaUtc: referenciaUtc) ==
                  SeccionMisCitas.historial)
            _construirBloqueCalificacionHistorial(cita),
          if (esVencida) ...[
            const SizedBox(height: 8),
            Text(
              context.tr(
                'El horario venció sin confirmación.',
                'This time slot expired without confirmation.',
              ),
              style: TextStyle(
                fontSize: 12,
                color: context.paleta.colorTextoSecundario,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirBotonOcultarCita(CitaPaciente cita) {
    final estaOcultando = _controlador.estaOcultandoCita(cita.idCita);
    final paleta = context.paleta;
    final etiqueta = context.tr(
      'Ocultar cita de mi vista',
      'Hide appointment from my view',
    );

    return Semantics(
      button: true,
      enabled: !estaOcultando,
      label: etiqueta,
      child: IconButton(
        key: Key('botonOcultarCitaPaciente_${cita.idCita}'),
        tooltip: etiqueta,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(
          backgroundColor: paleta.colorFondoError.withValues(alpha: 0.85),
          foregroundColor: paleta.colorError,
          side: BorderSide(color: paleta.colorError.withValues(alpha: 0.28)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        onPressed: estaOcultando ? null : () => unawaited(_ocultarCita(cita)),
        icon: estaOcultando
            ? SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: paleta.colorError,
                ),
              )
            : Icon(Icons.close_rounded, size: 17, color: paleta.colorError),
      ),
    );
  }

  Future<void> _ocultarCita(CitaPaciente cita) async {
    if (!cita.puedeOcultarseEnEcuador(
          referenciaUtc: _controlador.obtenerAhoraUtc(),
        ) ||
        _controlador.estaOcultandoCita(cita.idCita)) {
      return;
    }

    final ocultada = await _controlador.ocultarCitaPropia(cita.idCita);
    if (!mounted) {
      return;
    }

    if (!ocultada) {
      AvisoTemporalBloom.mostrarError(
        context,
        clave: const Key('avisoErrorOcultarCita'),
        mensaje:
            _controlador.mensajeErrorOcultarCita ??
            context.tr(
              'No se pudo ocultar la cita. Inténtalo nuevamente.',
              'Could not hide the appointment. Please try again.',
            ),
      );
    }
  }

  void _abrirPagoCompleto(CitaPaciente cita, PagoCompletoCita pago) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => HojaPagoCompletoCita(
          idCita: cita.idCita,
          esProfesional: false,
          controlador: _controladorPagosCompletos,
          pagoInicial: pago,
          alActualizar: () => unawaited(_recargarTodo()),
        ),
      ),
    );
  }

  Widget _construirResumenPagoCompletoPaciente(
    CitaPaciente cita,
    PagoCompletoCita pago,
  ) {
    final paleta = context.paleta;
    final esCanceladaORechazada = cita.esCancelada || cita.esRechazada;
    final mostrarBotonPagar =
        cita.esFinalizada && !pago.tieneComprobante && pago.puedeAdjuntar;
    final mostrarBotonVerComprobante =
        cita.esFinalizada && pago.tieneComprobante;

    return Container(
      key: Key('resumenPagoCompletoPaciente_${cita.idCita}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: paleta.colorLavanda.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: paleta.colorPrincipal.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.payments_outlined,
                size: 16,
                color: paleta.colorPrincipal,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Valor de la consulta: ${pago.textoPrecioConsulta}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: paleta.colorTexto,
                  ),
                ),
              ),
              if (mostrarBotonVerComprobante)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: paleta.colorFondoInformacion,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Comprobante adjuntado',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: paleta.colorInformacion,
                    ),
                  ),
                ),
            ],
          ),
          if (!esCanceladaORechazada &&
              (cita.esPendiente || cita.esConfirmada)) ...[
            const SizedBox(height: 4),
            Text(
              'El pago completo se habilita al finalizar la atención.',
              style: TextStyle(
                fontSize: 12,
                color: paleta.colorTextoSecundario,
              ),
            ),
          ],
          if (mostrarBotonPagar) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: Key('botonPagoCompletoPaciente_${cita.idCita}'),
              onPressed: () => _abrirPagoCompleto(cita, pago),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(44, 44),
                tapTargetSize: MaterialTapTargetSize.padded,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
              ),
              icon: const Icon(Icons.qr_code_2_rounded, size: 18),
              label: const Text('Realizar pago'),
            ),
          ] else if (mostrarBotonVerComprobante) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: Key('botonVerComprobantePagoCompleto_${cita.idCita}'),
              onPressed: () => _abrirPagoCompleto(cita, pago),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(44, 44),
                tapTargetSize: MaterialTapTargetSize.padded,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
              ),
              icon: const Icon(Icons.receipt_long_outlined, size: 18),
              label: const Text('Ver comprobante'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirResumenAdelantoPaciente(
    ResumenAdelantoCita adelanto, {
    required bool permiteCancelarReserva,
    required ResumenCitaParaHistorial resumenCita,
  }) {
    return Container(
      key: Key('resumenAdelantoPaciente_${adelanto.idCita}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.paleta.colorLavanda.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: context.paleta.colorPrincipal.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.payments_outlined,
                size: 16,
                color: context.paleta.colorPrincipal,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.tr(
                    'Adelanto: ${adelanto.textoMontoAdelanto} • ${adelanto.etiquetaEstado}',
                    'Deposit: ${adelanto.textoMontoAdelanto} • ${adelanto.etiquetaEstado}',
                  ),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          if (adelanto.textoLimitePagoEcuador != null &&
              adelanto.estadoAdelanto == 'pendiente_adelanto') ...[
            const SizedBox(height: 4),
            Text(
              context.tr(
                'Límite de pago: ${adelanto.textoLimitePagoEcuador}',
                'Payment deadline: ${adelanto.textoLimitePagoEcuador}',
              ),
              style: TextStyle(
                fontSize: 12,
                color: context.paleta.colorTextoSecundario,
              ),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: Key('botonVerAdelantoPaciente_${adelanto.idCita}'),
            onPressed: () => _abrirDetalleAdelanto(
              adelanto.idCita,
              permiteCancelarReserva: permiteCancelarReserva,
              resumenCita: resumenCita,
            ),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(44, 44),
              tapTargetSize: MaterialTapTargetSize.padded,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            icon: const Icon(Icons.qr_code_2_rounded, size: 18),
            label: Text(
              adelanto.requiereAccionPaciente
                  ? context.tr(
                      'Ver QR y enviar comprobante',
                      'View QR & send receipt',
                    )
                  : context.tr(
                      'Ver estado del adelanto',
                      'View deposit status',
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirDatoCompacto({
    required IconData icono,
    required String texto,
    bool resaltado = false,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icono,
          size: 16,
          color: resaltado
              ? context.paleta.colorPrincipal
              : context.paleta.colorTextoSecundario,
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            texto,
            style: TextStyle(
              fontSize: 13,
              fontWeight: resaltado ? FontWeight.w600 : FontWeight.w500,
              color: resaltado
                  ? context.paleta.colorTexto
                  : context.paleta.colorTextoSecundario,
            ),
          ),
        ),
      ],
    );
  }

  Widget _construirBloqueCalificacionHistorial(CitaPaciente cita) {
    final calificacionProf = _controladorCalificaciones
        .calificacionDeProfesional(cita.idProfesional);
    final tieneValoracion =
        calificacionProf != null && calificacionProf.tieneValoracion;
    final esCalificable = _controladorCalificaciones.esCitaCalificable(cita);

    if (!tieneValoracion && !esCalificable) {
      return const SizedBox.shrink();
    }

    final paleta = context.paleta;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (tieneValoracion)
            Container(
              key: Key('calificacionVigenteProfesional_${cita.idCita}'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: paleta.colorLavanda.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: paleta.colorPrincipal.withValues(alpha: 0.28),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.star_rounded,
                    size: 18,
                    color: Color(0xFFFACC15),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Tu calificación del profesional: ${calificacionProf.estrellas} de 5 (valoración vigente)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: paleta.colorPrincipalOscuro,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (esCalificable) ...[
            if (tieneValoracion) const SizedBox(height: 8),
            ElevatedButton.icon(
              key: Key('botonCalificarAtencion_${cita.idCita}'),
              onPressed: _controladorCalificaciones.estaEnviando
                  ? null
                  : () => unawaited(
                      _abrirDialogoCalificacion(
                        cita,
                        tieneValoracionPrevia: tieneValoracion,
                      ),
                    ),
              style: ElevatedButton.styleFrom(
                backgroundColor: paleta.colorPrincipal,
                foregroundColor: paleta.colorSobrePrincipal,
                disabledBackgroundColor: paleta.colorBorde,
                disabledForegroundColor: paleta.colorTextoSecundario,
                minimumSize: const Size(44, 44),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              icon: const Icon(Icons.star_outline_rounded, size: 18),
              label: Text(
                tieneValoracion
                    ? context.tr('Actualizar calificación', 'Update rating')
                    : context.tr('Calificar atención', 'Rate care'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _abrirDialogoCalificacion(
    CitaPaciente cita, {
    required bool tieneValoracionPrevia,
  }) async {
    int? estrellasSeleccionadas;
    String? errorLocal;
    bool enviandoLocal = false;

    final resultado = await showDialog<ResultadoEnvioCalificacion>(
      context: context,
      barrierDismissible: false,
      builder: (contextoDialogo) {
        return StatefulBuilder(
          builder: (contextoEstado, setStateDialogo) {
            final paletaDialogo = contextoEstado.paleta;
            return AlertDialog(
              key: const Key('dialogoCalificarAtencion'),
              backgroundColor: paletaDialogo.colorSuperficie,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: Text(
                contextoEstado.tr(
                  '¿Cómo fue tu atención?',
                  'How was your care?',
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      tieneValoracionPrevia
                          ? 'Elige tu nueva puntuación vigente para ${cita.nombreProfesional}.'
                          : 'Evalúa tu atención con ${cita.nombreProfesional}.',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: paletaDialogo.colorTextoSecundario,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 2,
                      children: List<Widget>.generate(5, (indice) {
                        final valor = indice + 1;
                        final seleccionada =
                            estrellasSeleccionadas != null &&
                            valor <= estrellasSeleccionadas!;
                        return Semantics(
                          button: true,
                          selected: estrellasSeleccionadas == valor,
                          label: '$valor de 5 estrellas',
                          child: IconButton(
                            key: Key('estrellaCalificacion_$valor'),
                            tooltip: '$valor de 5 estrellas',
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                            onPressed: enviandoLocal
                                ? null
                                : () {
                                    setStateDialogo(() {
                                      estrellasSeleccionadas = valor;
                                      errorLocal = null;
                                    });
                                  },
                            icon: Icon(
                              seleccionada
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              size: 32,
                              color: seleccionada
                                  ? const Color(0xFFFACC15)
                                  : paletaDialogo.colorTextoSecundario,
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      estrellasSeleccionadas == null
                          ? 'Selecciona de 1 a 5 estrellas.'
                          : 'Selecciona de 1 a 5 estrellas. Elegiste $estrellasSeleccionadas de 5.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: paletaDialogo.colorTextoSecundario,
                      ),
                    ),
                    if (errorLocal != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        errorLocal!,
                        key: const Key('errorDialogoCalificacion'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: paletaDialogo.colorError,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  key: const Key('botonCancelarCalificacion'),
                  onPressed: enviandoLocal
                      ? null
                      : () => Navigator.of(contextoDialogo).pop(null),
                  child: Text(contextoEstado.tr('Ahora no', 'Not now')),
                ),
                ElevatedButton(
                  key: const Key('botonEnviarCalificacion'),
                  onPressed: (estrellasSeleccionadas == null || enviandoLocal)
                      ? null
                      : () async {
                          final puntuacion = estrellasSeleccionadas!;
                          setStateDialogo(() {
                            enviandoLocal = true;
                            errorLocal = null;
                          });

                          final enviado = await _controladorCalificaciones
                              .enviarCalificacion(
                                idCita: cita.idCita,
                                estrellas: puntuacion,
                              );

                          if (!contextoDialogo.mounted) {
                            return;
                          }
                          if (enviado != null) {
                            Navigator.of(contextoDialogo).pop(enviado);
                            return;
                          }

                          final mensajeError =
                              _controladorCalificaciones.errorEnvio ??
                              'No se pudo guardar tu calificación. Inténtalo nuevamente.';
                          final yaNoCalificable =
                              !_controladorCalificaciones.esCitaCalificable(
                                cita,
                              ) &&
                              mensajeError.toLowerCase().contains(
                                'otro dispositivo',
                              );
                          if (yaNoCalificable) {
                            Navigator.of(contextoDialogo).pop(null);
                            if (mounted) {
                              NotificacionFlotanteBloom.mostrar(
                                context,
                                clave: const Key(
                                  'avisoCitaYaCalificadaOtroDispositivo',
                                ),
                                mensaje: mensajeError,
                                tipo: TipoNotificacionFlotante.advertencia,
                              );
                            }
                            return;
                          }

                          setStateDialogo(() {
                            enviandoLocal = false;
                            errorLocal = mensajeError;
                          });
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: paletaDialogo.colorPrincipal,
                    foregroundColor: paletaDialogo.colorSobrePrincipal,
                    disabledBackgroundColor: paletaDialogo.colorBorde,
                    disabledForegroundColor: paletaDialogo.colorTextoSecundario,
                  ),
                  child: enviandoLocal
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: paletaDialogo.colorSobrePrincipal,
                          ),
                        )
                      : const Text('Enviar calificación'),
                ),
              ],
            );
          },
        );
      },
    );

    if (resultado != null && mounted) {
      NotificacionFlotanteBloom.mostrar(
        context,
        clave: const Key('avisoCalificacionGuardadaPaciente'),
        mensaje:
            'Tu calificación del profesional: ${resultado.estrellas} de 5 guardada.',
        tipo: TipoNotificacionFlotante.exito,
        icono: Icons.star_rounded,
      );
    }
  }
}

/// Representacion vectorial nitida de la bandera de Ecuador para la insignia de horario.
class _BanderaEcuadorPaciente extends StatelessWidget {
  const _BanderaEcuadorPaciente();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2.5),
        child: SizedBox(
          width: 18,
          height: 12,
          child: Column(
            children: [
              Expanded(
                flex: 2,
                child: Container(color: const Color(0xFFFFDD00)),
              ),
              Expanded(
                flex: 1,
                child: Container(color: const Color(0xFF034EA2)),
              ),
              Expanded(
                flex: 1,
                child: Container(color: const Color(0xFFED1C24)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
