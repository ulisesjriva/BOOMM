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
import 'package:boom/nucleo/componentes/boton_mensajes_barra.dart';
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
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_chat.dart';
import 'package:boom/nucleo/servicios/servicio_exportacion_agenda_citas.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_push.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_pagos_completos_citas.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/repositorios/repositorio_profesionales.dart';
import 'package:boom/repositorios/repositorio_profesionales_supabase.dart';

import 'pantalla_buscar_profesionales.dart';
import 'pantalla_detalle_cita_paciente.dart';

enum CategoriaFiltroHistorialPaciente {
  confirmadas,
  atendidas,
  porCalificar,
  canceladas,
  rechazadas,
  vencidas,
}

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
    this.idCitaDetalleInicial,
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
  final String? idCitaDetalleInicial;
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
  Set<CategoriaFiltroHistorialPaciente> _filtrosHistorialActivos =
      const <CategoriaFiltroHistorialPaciente>{};
  bool _aperturaNotificacionProcesada = false;
  bool _aperturaDetalleProcesada = false;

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
    ServicioNotificacionesPush.versionEventosFcm.addListener(_alRecibirFcm);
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
    } else if (mounted &&
        widget.idCitaDetalleInicial != null &&
        !_aperturaDetalleProcesada) {
      unawaited(_procesarAperturaDetalleInicial(widget.idCitaDetalleInicial!));
    }
  }

  Future<void> _procesarAperturaDetalleInicial(String idCita) async {
    if (_aperturaDetalleProcesada || !mounted) {
      return;
    }
    _aperturaDetalleProcesada = true;

    final idLimpio = idCita.trim();
    if (idLimpio.isEmpty) return;

    CitaPaciente? citaObjetivo;
    for (final cita in _controlador.citasPropias) {
      if (cita.idCita == idLimpio) {
        citaObjetivo = cita;
        break;
      }
    }

    if (citaObjetivo == null) {
      if (_controlador.mensajeErrorCitasPropias == null) {
        AvisoTemporalBloom.mostrarInformacion(
          context,
          mensaje: context.tr(
            'Esta cita ya no está visible en tu lista.',
            'This appointment is no longer visible in your list.',
          ),
        );
      }
      return;
    }

    await _abrirDetalleCompletoCita(citaObjetivo);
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

  Future<void> _abrirDetalleAdelanto(
    String idCita, {
    bool? permiteCancelarReserva,
    ResumenCitaParaHistorial? resumenCita,
  }) async {
    await Navigator.push(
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
    if (mounted) {
      unawaited(_recargarTodo());
    }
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

  void _alRecibirFcm() {
    if (!mounted) return;
    unawaited(
      NavegacionLateralPaciente.refrescarConteoNotificaciones(
        widget.servicioNotificaciones,
      ),
    );
    unawaited(_recargarTodo());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controladorCalificaciones.sincronizarSesion();
      unawaited(
        NavegacionLateralPaciente.refrescarConteoNotificaciones(
          widget.servicioNotificaciones,
        ),
      );
      final huboCambio = _controlador.recalcularClasificacionTemporal();
      if (!huboCambio) {
        _programarProximoCambioTemporal();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ServicioNotificacionesPush.versionEventosFcm.removeListener(_alRecibirFcm);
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
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      context.tr('Mis citas', 'My appointments'),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        color: paleta.colorTexto,
                        letterSpacing: -0.3,
                      ),
                    ),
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
              valueListenable: ServicioChat.contadorNoLeidos,
              builder: (context, mensajesNoLeidos, _) => BotonMensajesBarra(
                claveBoton: const Key('botonMensajesPaciente'),
                claveBadge: const Key('badgeMensajesPaciente'),
                noLeidos: mensajesNoLeidos,
                alPresionar: () => unawaited(
                  CoordinadorChatPsicobloom.abrirBandejaConversaciones(
                    context,
                    servicioNotificaciones: widget.servicioNotificaciones,
                  ),
                ),
              ),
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
                      servicioAdelantos: widget.servicioAdelantos,
                      servicioCalificaciones: widget.servicioCalificaciones,
                      servicioPagosCompletos: widget.servicioPagosCompletos,
                    ),
                  ),
                );
              },
            ),
          ],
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
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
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
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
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
                      size: 13,
                      color: seleccionada
                          ? context.paleta.colorSobrePrincipal
                          : context.paleta.colorTextoSecundario,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      etiqueta,
                      maxLines: 1,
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
                    if (cantidad > 0) ...[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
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

    final referenciaUtc = _controlador.obtenerAhoraUtc();
    final fechaFiltroIso = _fechaFiltroCalendario != null
        ? HorarioDisponibilidad.formatearFechaIso(_fechaFiltroCalendario!)
        : null;
    final esHistorialSinFecha =
        _controlador.seccionSeleccionada == SeccionMisCitas.historial &&
        fechaFiltroIso == null;
    final tieneFiltroHistorialEspecifico =
        esHistorialSinFecha && _filtrosHistorialActivos.isNotEmpty;
    final filtroIncluyePorCalificar =
        esHistorialSinFecha &&
        _filtrosHistorialActivos.contains(
          CategoriaFiltroHistorialPaciente.porCalificar,
        );
    final filtroSoloPorCalificar =
        filtroIncluyePorCalificar && _filtrosHistorialActivos.length == 1;

    final List<CitaPaciente> citasVisibles;
    if (fechaFiltroIso != null) {
      citasVisibles = _controlador.citasPropias
          .where((cita) => cita.fechaIso == fechaFiltroIso)
          .toList(growable: false);
    } else if (filtroSoloPorCalificar) {
      final elegibles = _debeConsultarCalificaciones
          ? _controlador.citasHistorial
                .where(_controladorCalificaciones.esCitaCalificable)
                .toList()
          : <CitaPaciente>[];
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
    } else if (tieneFiltroHistorialEspecifico) {
      citasVisibles = _controlador.citasHistorial
          .where(
            (cita) => _coincideConFiltrosHistorial(
              cita,
              referenciaUtc: referenciaUtc,
            ),
          )
          .toList(growable: false);
    } else {
      citasVisibles = _controlador.citasVisiblesSeccionActual;
    }

    final paleta = context.paleta;
    Widget? barraFiltroHistorial;
    if (esHistorialSinFecha) {
      barraFiltroHistorial = _construirBarraFiltroLimpioHistorial(paleta);
    }

    if (filtroIncluyePorCalificar &&
        _debeConsultarCalificaciones &&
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

    if (filtroSoloPorCalificar &&
        _debeConsultarCalificaciones &&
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
      if (filtroSoloPorCalificar) {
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
      if (tieneFiltroHistorialEspecifico) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?barraFiltroHistorial,
            Container(
              key: const Key('estadoVacioFiltroHistorialPaciente'),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
              decoration: BoxDecoration(
                color: paleta.colorSuperficie,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: paleta.colorBorde),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.filter_list_off_rounded,
                    size: 34,
                    color: paleta.colorPrincipal,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    context.tr(
                      'No hay citas con los filtros seleccionados',
                      'No appointments match the selected filters',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: paleta.colorTexto,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () => setState(
                      () => _filtrosHistorialActivos =
                          const <CategoriaFiltroHistorialPaciente>{},
                    ),
                    child: Text(context.tr('Limpiar filtros', 'Clear filters')),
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
      if (esHistorialSinFecha) {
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
              !tieneFiltroHistorialEspecifico &&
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

  bool _coincideConFiltrosHistorial(
    CitaPaciente cita, {
    required DateTime referenciaUtc,
  }) {
    if (_filtrosHistorialActivos.isEmpty) {
      return true;
    }
    for (final filtro in _filtrosHistorialActivos) {
      switch (filtro) {
        case CategoriaFiltroHistorialPaciente.confirmadas:
          if (cita.esConfirmada) return true;
          break;
        case CategoriaFiltroHistorialPaciente.atendidas:
          if (cita.esFinalizada) return true;
          break;
        case CategoriaFiltroHistorialPaciente.porCalificar:
          if (_debeConsultarCalificaciones &&
              _controladorCalificaciones.esCitaCalificable(cita)) {
            return true;
          }
          break;
        case CategoriaFiltroHistorialPaciente.canceladas:
          if (cita.esCancelada) return true;
          break;
        case CategoriaFiltroHistorialPaciente.rechazadas:
          if (cita.esRechazada) return true;
          break;
        case CategoriaFiltroHistorialPaciente.vencidas:
          if (cita.esSolicitudPendienteVencida(referenciaUtc: referenciaUtc)) {
            return true;
          }
          break;
      }
    }
    return false;
  }

  Widget _construirBarraFiltroLimpioHistorial(PaletaPsicobloom paleta) {
    final todasActivas = _filtrosHistorialActivos.isEmpty;
    final cantidadFiltros = _filtrosHistorialActivos.length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          ChoiceChip(
            key: const Key('filtroHistorialTodas'),
            showCheckmark: false,
            label: Text(context.tr('Todas', 'All')),
            selected: todasActivas,
            backgroundColor: paleta.colorSuperficie,
            selectedColor: paleta.colorPrincipal,
            shape: const StadiumBorder(),
            side: BorderSide(
              color: todasActivas ? paleta.colorPrincipal : paleta.colorBorde,
            ),
            labelStyle: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: todasActivas
                  ? paleta.colorSobrePrincipal
                  : paleta.colorTexto,
            ),
            onSelected: (_) {
              if (!todasActivas) {
                setState(
                  () => _filtrosHistorialActivos =
                      const <CategoriaFiltroHistorialPaciente>{},
                );
              }
            },
          ),
          const Spacer(),
          OutlinedButton.icon(
            key: const Key('botonAbrirFiltrosHistorialPaciente'),
            onPressed: () => unawaited(_abrirHojaFiltrosHistorial()),
            style: OutlinedButton.styleFrom(
              backgroundColor: paleta.colorSuperficie,
              foregroundColor: cantidadFiltros > 0
                  ? paleta.colorPrincipal
                  : paleta.colorTexto,
              minimumSize: const Size(44, 38),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              tapTargetSize: MaterialTapTargetSize.padded,
              shape: const StadiumBorder(),
              side: BorderSide(
                color: cantidadFiltros > 0
                    ? paleta.colorPrincipal
                    : paleta.colorBorde,
                width: cantidadFiltros > 0 ? 1.4 : 1.0,
              ),
            ),
            icon: Icon(
              Icons.tune_rounded,
              size: 16,
              color: cantidadFiltros > 0
                  ? paleta.colorPrincipal
                  : paleta.colorTextoSecundario,
            ),
            label: Text(
              cantidadFiltros > 0
                  ? context.tr(
                      'Filtrar ($cantidadFiltros)',
                      'Filter ($cantidadFiltros)',
                    )
                  : context.tr('Filtrar', 'Filter'),
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _abrirHojaFiltrosHistorial() async {
    final seleccionTemporal = Set<CategoriaFiltroHistorialPaciente>.from(
      _filtrosHistorialActivos,
    );

    final resultado =
        await showModalBottomSheet<Set<CategoriaFiltroHistorialPaciente>>(
          context: context,
          isScrollControlled: true,
          backgroundColor: context.paleta.colorSuperficie,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          builder: (contextoHoja) {
            return StatefulBuilder(
              builder: (contextoEstado, setStateHoja) {
                final paletaHoja = contextoEstado.paleta;
                final todasSeleccionada = seleccionTemporal.isEmpty;

                Widget construirPastillaEstado({
                  required Key clave,
                  required String etiqueta,
                  required bool seleccionada,
                  required VoidCallback alTocar,
                  Widget? iconoIzquierdo,
                }) {
                  return FilterChip(
                    key: clave,
                    selected: seleccionada,
                    showCheckmark: false,
                    avatar: iconoIzquierdo,
                    label: Text(etiqueta),
                    backgroundColor: paletaHoja.colorSuperficie,
                    selectedColor: paletaHoja.colorPrincipal,
                    shape: const StadiumBorder(),
                    side: BorderSide(
                      color: seleccionada
                          ? paletaHoja.colorPrincipal
                          : paletaHoja.colorBorde,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: seleccionada
                          ? paletaHoja.colorSobrePrincipal
                          : paletaHoja.colorTexto,
                    ),
                    onSelected: (_) => alTocar(),
                  );
                }

                Widget puntoColor(Color color) {
                  return Icon(Icons.circle, size: 9, color: color);
                }

                void alternarCategoria(
                  CategoriaFiltroHistorialPaciente categoria,
                ) {
                  setStateHoja(() {
                    if (seleccionTemporal.contains(categoria)) {
                      seleccionTemporal.remove(categoria);
                    } else {
                      seleccionTemporal.add(categoria);
                    }
                  });
                }

                return SafeArea(
                  child: Padding(
                    key: const Key('hojaFiltrarHistorialPaciente'),
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 38,
                            height: 4,
                            decoration: BoxDecoration(
                              color: paletaHoja.colorBorde,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                contextoEstado.tr(
                                  'Filtrar historial',
                                  'Filter history',
                                ),
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: paletaHoja.colorTexto,
                                ),
                              ),
                            ),
                            IconButton(
                              key: const Key('botonCerrarHojaFiltrosHistorial'),
                              tooltip: contextoEstado.tr('Cerrar', 'Close'),
                              onPressed: () => Navigator.of(contextoHoja).pop(),
                              icon: Icon(
                                Icons.close_rounded,
                                color: paletaHoja.colorTextoSecundario,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          contextoEstado.tr(
                            'Selecciona uno o varios estados',
                            'Select one or more statuses',
                          ),
                          style: TextStyle(
                            fontSize: 13,
                            color: paletaHoja.colorTextoSecundario,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 10,
                          children: [
                            construirPastillaEstado(
                              clave: const Key('opcionFiltroHistorial_todas'),
                              etiqueta: contextoEstado.tr('Todas', 'All'),
                              seleccionada: todasSeleccionada,
                              alTocar: () =>
                                  setStateHoja(() => seleccionTemporal.clear()),
                            ),
                            construirPastillaEstado(
                              clave: const Key(
                                'opcionFiltroHistorial_confirmadas',
                              ),
                              etiqueta: contextoEstado.tr(
                                'Confirmadas',
                                'Confirmed',
                              ),
                              seleccionada: seleccionTemporal.contains(
                                CategoriaFiltroHistorialPaciente.confirmadas,
                              ),
                              iconoIzquierdo: puntoColor(paletaHoja.colorExito),
                              alTocar: () => alternarCategoria(
                                CategoriaFiltroHistorialPaciente.confirmadas,
                              ),
                            ),
                            construirPastillaEstado(
                              clave: const Key(
                                'opcionFiltroHistorial_atendidas',
                              ),
                              etiqueta: contextoEstado.tr(
                                'Atendidas',
                                'Attended',
                              ),
                              seleccionada: seleccionTemporal.contains(
                                CategoriaFiltroHistorialPaciente.atendidas,
                              ),
                              iconoIzquierdo: puntoColor(
                                paletaHoja.colorSecundario,
                              ),
                              alTocar: () => alternarCategoria(
                                CategoriaFiltroHistorialPaciente.atendidas,
                              ),
                            ),
                            construirPastillaEstado(
                              clave: const Key(
                                'opcionFiltroHistorial_porCalificar',
                              ),
                              etiqueta: () {
                                final totalPorCalificar =
                                    _debeConsultarCalificaciones
                                    ? _controladorCalificaciones
                                          .contarCitasCalificables(
                                            _controlador.citasHistorial,
                                          )
                                    : 0;
                                return totalPorCalificar > 0
                                    ? context.tr(
                                        'Por calificar ($totalPorCalificar)',
                                        'To rate ($totalPorCalificar)',
                                      )
                                    : context.tr('Por calificar', 'To rate');
                              }(),
                              seleccionada: seleccionTemporal.contains(
                                CategoriaFiltroHistorialPaciente.porCalificar,
                              ),
                              iconoIzquierdo: const Icon(
                                Icons.star_rounded,
                                size: 16,
                                color: Color(0xFFFACC15),
                              ),
                              alTocar: () => alternarCategoria(
                                CategoriaFiltroHistorialPaciente.porCalificar,
                              ),
                            ),
                            construirPastillaEstado(
                              clave: const Key(
                                'opcionFiltroHistorial_canceladas',
                              ),
                              etiqueta: contextoEstado.tr(
                                'Canceladas',
                                'Cancelled',
                              ),
                              seleccionada: seleccionTemporal.contains(
                                CategoriaFiltroHistorialPaciente.canceladas,
                              ),
                              iconoIzquierdo: puntoColor(paletaHoja.colorError),
                              alTocar: () => alternarCategoria(
                                CategoriaFiltroHistorialPaciente.canceladas,
                              ),
                            ),
                            construirPastillaEstado(
                              clave: const Key(
                                'opcionFiltroHistorial_rechazadas',
                              ),
                              etiqueta: contextoEstado.tr(
                                'Rechazadas',
                                'Declined',
                              ),
                              seleccionada: seleccionTemporal.contains(
                                CategoriaFiltroHistorialPaciente.rechazadas,
                              ),
                              iconoIzquierdo: puntoColor(paletaHoja.colorError),
                              alTocar: () => alternarCategoria(
                                CategoriaFiltroHistorialPaciente.rechazadas,
                              ),
                            ),
                            construirPastillaEstado(
                              clave: const Key(
                                'opcionFiltroHistorial_vencidas',
                              ),
                              etiqueta: contextoEstado.tr(
                                'Vencidas',
                                'Expired',
                              ),
                              seleccionada: seleccionTemporal.contains(
                                CategoriaFiltroHistorialPaciente.vencidas,
                              ),
                              iconoIzquierdo: puntoColor(
                                paletaHoja.colorTextoSecundario,
                              ),
                              alTocar: () => alternarCategoria(
                                CategoriaFiltroHistorialPaciente.vencidas,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        Row(
                          children: [
                            Expanded(
                              child: TextButton(
                                key: const Key('botonLimpiarFiltrosHistorial'),
                                onPressed: () => setStateHoja(
                                  () => seleccionTemporal.clear(),
                                ),
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(0, 46),
                                  foregroundColor:
                                      paletaHoja.colorTextoSecundario,
                                ),
                                child: Text(
                                  contextoEstado.tr('Limpiar', 'Clear'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: ElevatedButton(
                                key: const Key('botonAplicarFiltrosHistorial'),
                                onPressed: () => Navigator.of(contextoHoja).pop(
                                  Set<
                                    CategoriaFiltroHistorialPaciente
                                  >.unmodifiable(seleccionTemporal),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: paletaHoja.colorPrincipal,
                                  foregroundColor:
                                      paletaHoja.colorSobrePrincipal,
                                  minimumSize: const Size(0, 48),
                                  shape: const StadiumBorder(),
                                ),
                                child: Text(
                                  contextoEstado.tr(
                                    'Aplicar filtros',
                                    'Apply filters',
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );

    if (resultado == null || !mounted) return;
    setState(() {
      _filtrosHistorialActivos = resultado;
    });
    if (resultado.contains(CategoriaFiltroHistorialPaciente.porCalificar) &&
        _debeConsultarCalificaciones &&
        _controladorCalificaciones.estado.porProfesional.isEmpty &&
        !_controladorCalificaciones.estaCargando) {
      unawaited(_controladorCalificaciones.cargarCalificacionesPropias());
    }
  }

  String _formatearFechaCompactaTarjeta(CitaPaciente cita) {
    final enIngles = context.esIngles;
    final diaSemana = TraduccionesPsicobloom.nombreDiaSemanaLargo(
      cita.fecha.weekday,
      enIngles: enIngles,
    );
    final mesCorto = TraduccionesPsicobloom.nombreMesCorto(
      cita.fecha.month,
      enIngles: enIngles,
    );
    final dia = cita.fecha.day.toString().padLeft(2, '0');
    return enIngles
        ? '$diaSemana, $mesCorto $dia'
        : '$diaSemana $dia $mesCorto';
  }

  String _formatearHorarioYDuracionCompacto(CitaPaciente cita) {
    final duracion = cita.duracionMinutos > 0
        ? ' (${cita.duracionMinutos} min)'
        : '';
    return '${cita.rangoHorarioTexto}$duracion';
  }

  (IconData, Color) _resolverIconoYColorModalidad(CitaPaciente cita) {
    final paleta = context.paleta;
    final modalidadNormalizada = cita.modalidadProfesional.trim().toLowerCase();
    final mencionaVirtual = modalidadNormalizada.contains('virtual');
    final mencionaPresencial = modalidadNormalizada.contains('presencial');
    if (cita.esModalidadHibrida || (mencionaVirtual && mencionaPresencial)) {
      return (Icons.devices_outlined, paleta.colorPrincipal);
    }
    if (cita.esModalidadVirtual || mencionaVirtual) {
      return (Icons.videocam_outlined, paleta.colorExito);
    }
    return (Icons.apartment_outlined, paleta.colorPrincipal);
  }

  (String, Color, Color, IconData) _resolverInsigniaEstadoTarjeta(
    CitaPaciente cita, {
    required DateTime referenciaUtc,
    required ResumenAdelantoCita? adelanto,
  }) {
    final paleta = context.paleta;
    final esVencida = cita.esSolicitudPendienteVencida(
      referenciaUtc: referenciaUtc,
    );
    if (esVencida) {
      return (
        context.tr('Vencida', 'Expired'),
        paleta.colorFondoError,
        paleta.colorError,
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

  Future<void> _abrirDetalleCompletoCita(CitaPaciente cita) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PantallaDetalleCitaPaciente(
          idCita: cita.idCita,
          citaInicial: cita,
          obtenerCitaActual: () {
            for (final item in _controlador.citasPropias) {
              if (item.idCita == cita.idCita) {
                return item;
              }
            }
            return null;
          },
          obtenerReferenciaUtc: _controlador.obtenerAhoraUtc,
          obtenerAdelantoActual: () => _adelantosPorCita[cita.idCita],
          obtenerErrorAdelantos: () => _errorAdelantos,
          estaCargandoAdelantos: () => _cargandoAdelantos,
          obtenerPagoCompletoActual: () =>
              _controladorPagosCompletos.pagoDeCita(cita.idCita),
          obtenerFotoProfesional: (idProf) => _fotosPorProfesional[idProf],
          puedeCancelarCita: _puedeCancelarCita,
          construirResumenCita: _construirResumenCita,
          servicioAdelantos: widget.servicioAdelantos,
          alRecargar: _recargarTodo,
          alAbrirDetalleAdelanto: (citaActual, {required permiteCancelar}) =>
              _abrirDetalleAdelanto(
                citaActual.idCita,
                permiteCancelarReserva: permiteCancelar,
                resumenCita: _construirResumenCita(citaActual),
              ),
          alAbrirPagoCompleto: _abrirPagoCompleto,
          alDescargarCitas:
              (_estaExportando || _controlador.estaCargandoCitasPropias)
              ? null
              : _exportarMisCitasPaciente,
          alAbrirNotificaciones: () => unawaited(
            NavegacionLateralPaciente.abrirCentroNotificaciones(
              context,
              servicioNotificaciones: widget.servicioNotificaciones,
              perfilActual: widget.perfilInicial,
              servicioSesion: widget.servicioSesion,
              repositorio: widget.repositorio,
              servicioCitas: widget.servicioCitas,
            ),
          ),
          obtenerCalificacionProfesional: _debeConsultarCalificaciones
              ? _controladorCalificaciones.calificacionDeProfesional
              : null,
          esCitaCalificable: _debeConsultarCalificaciones
              ? _controladorCalificaciones.esCitaCalificable
              : null,
          alCalificarCita: _debeConsultarCalificaciones
              ? (citaActual) {
                  final calif = _controladorCalificaciones
                      .calificacionDeProfesional(citaActual.idProfesional);
                  return _abrirDialogoCalificacion(
                    citaActual,
                    tieneValoracionPrevia: calif?.tieneValoracion == true,
                  );
                }
              : null,
        ),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  Widget _construirTarjetaCita(
    CitaPaciente cita, {
    required DateTime referenciaUtc,
  }) {
    final paleta = context.paleta;
    final estaEnCurso = cita.estaEnCursoEnEcuador(referenciaUtc: referenciaUtc);
    final seccionCita = cita.clasificarSeccion(referenciaUtc: referenciaUtc);
    final adelanto = _adelantosPorCita[cita.idCita];
    final pagoCompleto = adelanto == null
        ? _controladorPagosCompletos.pagoDeCita(cita.idCita)
        : null;

    final (
      etiquetaEstado,
      colorFondoEstado,
      colorTextoEstado,
      iconoEstado,
    ) = _resolverInsigniaEstadoTarjeta(
      cita,
      referenciaUtc: referenciaUtc,
      adelanto: adelanto,
    );
    final (iconoModalidad, colorIconoModalidad) = _resolverIconoYColorModalidad(
      cita,
    );

    final mostrarRealizarAdelantoPendiente =
        seccionCita == SeccionMisCitas.pendientes &&
        adelanto != null &&
        adelanto.requiereAccionPaciente;
    final mostrarRealizarPagoCompleto =
        seccionCita == SeccionMisCitas.historial &&
        cita.esFinalizada &&
        adelanto == null &&
        pagoCompleto != null &&
        !pagoCompleto.tieneComprobante &&
        pagoCompleto.puedeAdjuntar;

    final calificacionProf = _debeConsultarCalificaciones
        ? _controladorCalificaciones.calificacionDeProfesional(
            cita.idProfesional,
          )
        : null;
    final tieneValoracion =
        calificacionProf != null && calificacionProf.tieneValoracion;
    final mostrarCalificar =
        _debeConsultarCalificaciones &&
        seccionCita == SeccionMisCitas.historial &&
        cita.esFinalizada &&
        _controladorCalificaciones.esCitaCalificable(cita);

    return Container(
      key: Key('tarjetaCitaPaciente_${cita.idCita}'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: estaEnCurso
              ? paleta.colorSecundario.withValues(alpha: 0.45)
              : paleta.colorBorde,
          width: estaEnCurso ? 1.3 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: paleta.colorPrincipal.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: AvatarProfesional(
                  key: Key('avatarProfesionalCita_${cita.idCita}'),
                  nombre: cita.nombreProfesional,
                  fotoUrl: _fotosPorProfesional[cita.idProfesional.trim()],
                  tamano: 48,
                  radio: 13,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Fila 1: Nombre completo + badge de estado + X roja
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                cita.nombreProfesional,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: paleta.colorTexto,
                                ),
                              ),
                              Semantics(
                                label: context.tr(
                                  'Estado de la cita: $etiquetaEstado',
                                  'Appointment status: $etiquetaEstado',
                                ),
                                child: Container(
                                  key: Key('chipEstadoCita_${cita.idCita}'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3.5,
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
                                        size: 12.5,
                                        color: colorTextoEstado,
                                      ),
                                      const SizedBox(width: 3.5),
                                      Text(
                                        etiquetaEstado,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: colorTextoEstado,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (estaEnCurso)
                                Container(
                                  key: Key(
                                    'insigniaCitaEnCurso_${cita.idCita}',
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: paleta.colorMenta,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.circle,
                                        size: 6.5,
                                        color: paleta.colorSecundario,
                                      ),
                                      const SizedBox(width: 3.5),
                                      Text(
                                        context.tr('En curso', 'In progress'),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: paleta.colorSecundario,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (cita.puedeOcultarseEnEcuador(
                          referenciaUtc: referenciaUtc,
                        )) ...[
                          const SizedBox(width: 6),
                          _construirBotonOcultarCita(cita),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    // Filas 2 y 3 a la izquierda + "Ver mas ->" y boton secundario apilado a la derecha
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Fila 2: Especialidad sin truncar + icono real de modalidad con Wrap
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    cita.especialidadProfesional,
                                    softWrap: true,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: paleta.colorPrincipal,
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        iconoModalidad,
                                        size: 14,
                                        color: colorIconoModalidad,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          TraduccionesPsicobloom.etiquetaModalidad(
                                            cita.modalidadProfesional,
                                          ),
                                          softWrap: true,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: paleta.colorTexto,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              // Fila 3: Recuadro lavanda claro con calendario + fecha y reloj + horario/duracion
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: paleta.colorLavanda.withValues(
                                    alpha: 0.55,
                                  ),
                                  borderRadius: BorderRadius.circular(9),
                                  border: Border.all(
                                    color: paleta.colorBorde.withValues(
                                      alpha: 0.75,
                                    ),
                                  ),
                                ),
                                child: Wrap(
                                  spacing: 10,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.calendar_today_outlined,
                                          size: 13,
                                          color: paleta.colorPrincipalOscuro,
                                        ),
                                        const SizedBox(width: 4.5),
                                        Flexible(
                                          child: Text(
                                            _formatearFechaCompactaTarjeta(
                                              cita,
                                            ),
                                            softWrap: true,
                                            style: TextStyle(
                                              fontSize: 11.8,
                                              fontWeight: FontWeight.w600,
                                              color:
                                                  paleta.colorPrincipalOscuro,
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
                                          size: 13.5,
                                          color: paleta.colorPrincipalOscuro,
                                        ),
                                        const SizedBox(width: 4.5),
                                        Flexible(
                                          child: Text(
                                            _formatearHorarioYDuracionCompacto(
                                              cita,
                                            ),
                                            softWrap: true,
                                            style: TextStyle(
                                              fontSize: 11.8,
                                              fontWeight: FontWeight.w600,
                                              color:
                                                  paleta.colorPrincipalOscuro,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _construirBotonPildoraVerMas(cita),
                            if (mostrarRealizarAdelantoPendiente) ...[
                              const SizedBox(height: 6),
                              _construirBotonPildoraPagoVerde(
                                clave: Key(
                                  'botonRealizarPagoTarjeta_${cita.idCita}',
                                ),
                                etiqueta: context.tr(
                                  'Realizar pago',
                                  'Make payment',
                                ),
                                alPresionar: () => unawaited(
                                  _abrirDetalleAdelanto(
                                    cita.idCita,
                                    permiteCancelarReserva: _puedeCancelarCita(
                                      cita,
                                      referenciaUtc,
                                    ),
                                    resumenCita: _construirResumenCita(cita),
                                  ),
                                ),
                              ),
                            ],
                            if (mostrarRealizarPagoCompleto) ...[
                              const SizedBox(height: 6),
                              _construirBotonPildoraPagoVerde(
                                clave: Key(
                                  'botonPagoCompletoPaciente_${cita.idCita}',
                                ),
                                etiqueta: context.tr(
                                  'Realizar pago',
                                  'Make payment',
                                ),
                                alPresionar: () => unawaited(
                                  _abrirPagoCompleto(cita, pagoCompleto),
                                ),
                              ),
                            ],
                            if (mostrarCalificar) ...[
                              const SizedBox(height: 6),
                              _construirBotonPildoraCalificar(
                                cita,
                                tieneValoracionPrevia: tieneValoracion,
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_errorAdelantos != null) ...[
            const SizedBox(height: 10),
            Container(
              key: Key('avisoErrorAdelantoPaciente_${cita.idCita}'),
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
                    onPressed: _cargandoAdelantos
                        ? null
                        : () => unawaited(_recargarTodo()),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 38),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: Text(context.tr('Reintentar', 'Retry')),
                  ),
                ],
              ),
            ),
          ],
          if (_debeConsultarCalificaciones &&
              seccionCita == SeccionMisCitas.historial &&
              tieneValoracion) ...[
            const SizedBox(height: 8),
            Container(
              key: Key('calificacionVigenteProfesional_${cita.idCita}'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: paleta.colorLavanda.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: paleta.colorPrincipal.withValues(alpha: 0.28),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.star_rounded,
                    size: 16,
                    color: Color(0xFFFACC15),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Tu calificación del profesional: ${calificacionProf.estrellas} de 5 (valoración vigente)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: paleta.colorPrincipalOscuro,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirBotonPildoraVerMas(CitaPaciente cita) {
    final paleta = context.paleta;
    return ElevatedButton(
      key: Key('botonVerMasDetalleCita_${cita.idCita}'),
      onPressed: () => unawaited(_abrirDetalleCompletoCita(cita)),
      style: ElevatedButton.styleFrom(
        backgroundColor: paleta.colorPrincipal,
        foregroundColor: paleta.colorSobrePrincipal,
        elevation: 0,
        minimumSize: const Size(92, 34),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.tr('Ver más', 'See more'),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.arrow_forward_rounded, size: 14),
        ],
      ),
    );
  }

  Widget _construirBotonPildoraPagoVerde({
    required Key clave,
    required String etiqueta,
    required VoidCallback alPresionar,
  }) {
    final paleta = context.paleta;
    return ElevatedButton(
      key: clave,
      onPressed: alPresionar,
      style: ElevatedButton.styleFrom(
        backgroundColor: paleta.colorExito,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(92, 32),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: const StadiumBorder(),
      ),
      child: Text(
        etiqueta,
        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _construirBotonPildoraCalificar(
    CitaPaciente cita, {
    required bool tieneValoracionPrevia,
  }) {
    return OutlinedButton.icon(
      key: Key('botonCalificarAtencion_${cita.idCita}'),
      onPressed: _controladorCalificaciones.estaEnviando
          ? null
          : () => unawaited(
              _abrirDialogoCalificacion(
                cita,
                tieneValoracionPrevia: tieneValoracionPrevia,
              ),
            ),
      style: OutlinedButton.styleFrom(
        backgroundColor: const Color(0xFFFEF9C3),
        foregroundColor: const Color(0xFF854D0E),
        side: const BorderSide(color: Color(0xFFFACC15), width: 1.1),
        minimumSize: const Size(92, 32),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: const StadiumBorder(),
      ),
      icon: const Icon(Icons.star_rounded, size: 14, color: Color(0xFFEAB308)),
      label: Text(
        context.tr('Calificar', 'Rate'),
        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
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

  Future<void> _abrirPagoCompleto(
    CitaPaciente cita,
    PagoCompletoCita pago,
  ) async {
    await Navigator.push(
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
    if (mounted) {
      unawaited(_recargarTodo());
    }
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
                    Row(
                      children: [
                        AvatarProfesional(
                          key: Key('avatarProfesionalCalificar_${cita.idCita}'),
                          nombre: cita.nombreProfesional,
                          fotoUrl:
                              _fotosPorProfesional[cita.idProfesional.trim()],
                          tamano: 46,
                          radio: 13,
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                cita.nombreProfesional,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: paletaDialogo.colorTexto,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                tieneValoracionPrevia
                                    ? 'Elige tu nueva puntuación vigente.'
                                    : 'Evalúa tu atención recibida.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: paletaDialogo.colorTextoSecundario,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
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
      unawaited(
        NavegacionLateralPaciente.refrescarConteoNotificaciones(
          widget.servicioNotificaciones,
        ),
      );
      AvisoTemporalBloom.mostrarExito(
        context,
        clave: const Key('avisoCalificacionGuardadaPaciente'),
        mensaje:
            '¡Gracias por calificar! Tu calificación del profesional: ${resultado.estrellas} de 5 guardada.',
      );
    }
  }
}
