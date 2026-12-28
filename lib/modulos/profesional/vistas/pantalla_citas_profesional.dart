import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/adelanto_cita.dart';
import 'package:boom/modelos/gestion_cancelacion_cita.dart';
import 'package:boom/modelos/pago_completo_cita.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/componentes/hoja_detalle_adelanto_cita.dart';
import 'package:boom/nucleo/componentes/hoja_pago_completo_cita.dart';
import 'package:boom/nucleo/controladores/controlador_pagos_completos_citas.dart';
import 'package:boom/nucleo/componentes/ilustracion_adaptativa_bloom.dart';
import 'package:boom/nucleo/componentes/notificacion_flotante_bloom.dart';
import 'package:boom/nucleo/componentes/pantalla_gestion_cancelacion_cita.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_pagos_completos_citas.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

import '../controladores/controlador_citas_profesional.dart';
import '../modelos/cita_profesional.dart';
import '../servicios/servicio_citas_profesional.dart';

class PantallaCitasProfesional extends StatefulWidget {
  const PantallaCitasProfesional({
    super.key,
    this.controlador,
    this.servicio,
    this.servicioAdelantos = const ServicioAdelantosCitas(),
    this.servicioPagosCompletos = const ServicioPagosCompletosCitas(),
    this.esVistaIntegrada = false,
    this.alCambiarCitas,
    this.botonMenuIzquierdo,
    this.botonNotificacionesDerecho,
  });

  final ControladorCitasProfesional? controlador;
  final ServicioCitasProfesional? servicio;
  final ServicioAdelantosCitas servicioAdelantos;
  final ServicioPagosCompletosCitas servicioPagosCompletos;
  final bool esVistaIntegrada;
  final VoidCallback? alCambiarCitas;
  final Widget? botonMenuIzquierdo;
  final Widget? botonNotificacionesDerecho;

  @override
  State<PantallaCitasProfesional> createState() =>
      _PantallaCitasProfesionalState();
}

class _PantallaCitasProfesionalState extends State<PantallaCitasProfesional> {
  late final ControladorCitasProfesional _controlador;
  late final ControladorPagosCompletosCitas _controladorPagosCompletos;
  late final bool _esControladorPropio;
  final TextEditingController _controladorCampoBusqueda =
      TextEditingController();
  final ScrollController _controladorScrollLista = ScrollController();

  Map<String, ResumenAdelantoCita> _adelantosPorCita = const {};
  bool _cargandoAdelantos = false;
  String? _errorAdelantos;
  int _direccionDesplazamientoPagina = 1;
  int _ultimaPaginaRenderizada = 1;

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

  @override
  void initState() {
    super.initState();
    if (widget.controlador != null) {
      _controlador = widget.controlador!;
      _esControladorPropio = false;
    } else {
      _controlador = ControladorCitasProfesional(servicio: widget.servicio);
      _esControladorPropio = true;
    }
    _controladorCampoBusqueda.text = _controlador.textoBusqueda;
    _ultimaPaginaRenderizada = _controlador.paginaActual;
    _controlador.addListener(_actualizarVista);
    _controladorPagosCompletos = ControladorPagosCompletosCitas(
      servicio: widget.servicioPagosCompletos,
    )..addListener(_alCambiarPagosCompletos);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (_esControladorPropio ||
          (_controlador.citas.isEmpty && !_controlador.estaCargando)) {
        unawaited(_recargarTodo());
      } else {
        unawaited(_cargarAdelantos());
        if (_debeConsultarPagosCompletos) {
          unawaited(_controladorPagosCompletos.cargarPagosPropios());
        }
      }
    });
  }

  void _alCambiarPagosCompletos() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _recargarTodo() async {
    await Future.wait([
      _controlador.cargarCitasPropias(),
      _cargarAdelantos(),
      if (_debeConsultarPagosCompletos)
        _controladorPagosCompletos.cargarPagosPropios(),
    ]);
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

  ResumenCitaParaHistorial _construirResumenCitaProfesional(
    CitaProfesional cita,
  ) {
    return ResumenCitaParaHistorial(
      nombrePersona: cita.nombrePaciente,
      rolPersona: context.tr('Paciente', 'Patient'),
      fechaLegible: cita.fechaLegible,
      rangoHorario:
          '${cita.horaInicioNormalizada} - ${cita.horaFinNormalizada} (${cita.duracionMinutos} min)',
      modalidad: TraduccionesPsicobloom.etiquetaModalidad(
        cita.modalidadProfesional,
      ),
      fechaSolicitudUtc: cita.fechaSolicitud,
    );
  }

  Future<void> _abrirRevisionAdelanto(
    String idCita, {
    bool? permiteCancelarReserva,
    ResumenCitaParaHistorial? resumenCita,
  }) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => HojaDetalleAdelantoCita(
          idCita: idCita,
          esProfesional: true,
          servicio: widget.servicioAdelantos,
          permiteCancelarReserva: permiteCancelarReserva,
          resumenCita: resumenCita,
          alActualizar: () {
            unawaited(_recargarTodo());
            widget.alCambiarCitas?.call();
          },
        ),
      ),
    );
    if (!mounted) return;
    unawaited(_recargarTodo());
    widget.alCambiarCitas?.call();
  }

  void _actualizarVista() {
    if (!mounted) {
      return;
    }
    if (_controladorCampoBusqueda.text != _controlador.textoBusqueda) {
      _controladorCampoBusqueda.value = TextEditingValue(
        text: _controlador.textoBusqueda,
        selection: TextSelection.collapsed(
          offset: _controlador.textoBusqueda.length,
        ),
      );
    }
    final nuevaPagina = _controlador.paginaActual;
    if (nuevaPagina != _ultimaPaginaRenderizada) {
      _direccionDesplazamientoPagina = nuevaPagina >= _ultimaPaginaRenderizada
          ? 1
          : -1;
      _ultimaPaginaRenderizada = nuevaPagina;
    }
    setState(() {});
  }

  @override
  void dispose() {
    _controlador.removeListener(_actualizarVista);
    _controladorPagosCompletos.removeListener(_alCambiarPagosCompletos);
    _controladorPagosCompletos.dispose();
    _controladorCampoBusqueda.dispose();
    _controladorScrollLista.dispose();
    if (_esControladorPropio) {
      _controlador.dispose();
    }
    super.dispose();
  }

  void _cambiarAPagina(int destino) {
    final total = _controlador.totalPaginas;
    final paginaObjetivo = destino.clamp(1, total);
    if (paginaObjetivo == _controlador.paginaActual) {
      return;
    }
    setState(() {
      _direccionDesplazamientoPagina =
          paginaObjetivo > _controlador.paginaActual ? 1 : -1;
      _ultimaPaginaRenderizada = paginaObjetivo;
    });
    _controlador.irAPagina(paginaObjetivo);

    if (_controladorScrollLista.hasClients &&
        _controladorScrollLista.offset > 140) {
      unawaited(
        _controladorScrollLista.animateTo(
          0,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  void _limpiarTodoBusquedaYFiltros() {
    FocusScope.of(context).unfocus();
    _controladorCampoBusqueda.clear();
    _controlador.limpiarBusquedaYFiltros();
  }

  Future<void> _abrirPanelFiltros() async {
    FocusScope.of(context).unfocus();
    final ahoraEc = _controlador.obtenerAhoraEnEcuador();
    final resultado =
        await showModalBottomSheet<FiltroAvanzadoCitasProfesional>(
          context: context,
          isScrollControlled: true,
          backgroundColor: context.paleta.colorSuperficie,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          builder: (contextoModal) {
            return _HojaFiltrosSolicitudesProfesional(
              filtroInicial: _controlador.filtroAvanzado,
              opcionesDuracion: _controlador.opcionesDuracionDisponibles,
              fechaReferenciaEcuador: ahoraEc,
            );
          },
        );

    if (resultado != null && mounted) {
      _controlador.aplicarFiltroAvanzado(resultado);
    }
  }

  Future<void> _confirmarDecision(
    CitaProfesional cita, {
    required bool esAceptacion,
  }) async {
    if (_controlador.estaProcesandoRespuesta) {
      return;
    }

    final adelanto = _adelantosPorCita[cita.idCita];
    final esConAdelanto = adelanto != null;

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) {
        return AlertDialog(
          backgroundColor: context.paleta.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            esAceptacion
                ? contextoDialogo.tr(
                    'Confirmar aceptación de cita',
                    'Confirm appointment acceptance',
                  )
                : contextoDialogo.tr(
                    'Confirmar rechazo de solicitud',
                    'Confirm request decline',
                  ),
          ),
          content: Text(
            esAceptacion
                ? (esConAdelanto
                      ? contextoDialogo.tr(
                          '¿Deseas aceptar la solicitud de ${cita.nombrePaciente} para el ${cita.fechaLegible} de ${cita.horaInicioNormalizada} a ${cita.horaFinNormalizada}?\n\nEl horario se mantendrá reservado y se habilitará el envío del adelanto (${adelanto.textoMontoAdelanto}). La cita se confirmará cuando verifiques el ingreso.',
                          'Accept the request from ${cita.nombrePaciente} for ${cita.fechaLegible} from ${cita.horaInicioNormalizada} to ${cita.horaFinNormalizada}?\n\nThe slot will stay reserved and deposit submission (${adelanto.textoMontoAdelanto}) will be enabled. The appointment will be confirmed once you verify the payment.',
                        )
                      : contextoDialogo.tr(
                          '¿Deseas aceptar la solicitud de ${cita.nombrePaciente} para el ${cita.fechaLegible} de ${cita.horaInicioNormalizada} a ${cita.horaFinNormalizada}?\n\nLa cita pasará a estado confirmada y el horario se mantendrá reservado.',
                          'Accept the request from ${cita.nombrePaciente} for ${cita.fechaLegible} from ${cita.horaInicioNormalizada} to ${cita.horaFinNormalizada}?\n\nThe appointment will become confirmed and the slot will remain reserved.',
                        ))
                : contextoDialogo.tr(
                    '¿Deseas rechazar la solicitud de ${cita.nombrePaciente} para el ${cita.fechaLegible} de ${cita.horaInicioNormalizada} a ${cita.horaFinNormalizada}?\n\nLa solicitud se conservará como rechazada en el historial y el horario volverá a estar disponible.',
                    'Decline the request from ${cita.nombrePaciente} for ${cita.fechaLegible} from ${cita.horaInicioNormalizada} to ${cita.horaFinNormalizada}?\n\nThe request will stay in history as declined and the slot will become available again.',
                  ),
            style: const TextStyle(height: 1.35),
          ),
          actions: [
            TextButton(
              key: const Key('botonCancelarDialogoDecisionCita'),
              onPressed: () => Navigator.of(contextoDialogo).pop(false),
              child: Text(contextoDialogo.tr('Cancelar', 'Cancel')),
            ),
            ElevatedButton(
              key: Key(
                esAceptacion
                    ? 'botonConfirmarAceptacionCita'
                    : 'botonConfirmarRechazoCita',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: esAceptacion
                    ? context.paleta.colorSecundario
                    : context.paleta.colorError,
                minimumSize: const Size(140, 42),
              ),
              onPressed: () => Navigator.of(contextoDialogo).pop(true),
              child: Text(
                esAceptacion
                    ? contextoDialogo.tr(
                        'Confirmar aceptación',
                        'Confirm acceptance',
                      )
                    : contextoDialogo.tr(
                        'Confirmar rechazo',
                        'Confirm decline',
                      ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmado != true || !mounted) {
      return;
    }

    final bool exito;
    if (esAceptacion) {
      exito = await _controlador.aceptarSolicitud(cita.idCita);
    } else {
      exito = await _controlador.rechazarSolicitud(cita.idCita);
    }
    await _cargarAdelantos();
    if (exito) {
      widget.alCambiarCitas?.call();
    }
    if (!mounted) {
      return;
    }

    if (exito) {
      NotificacionFlotanteBloom.mostrar(
        context,
        clave: Key(
          esAceptacion
              ? 'avisoCitaConfirmadaProfesional'
              : 'avisoCitaRechazadaProfesional',
        ),
        mensaje: esAceptacion
            ? context.tr(
                'Cita confirmada con ${cita.nombrePaciente}.',
                'Appointment confirmed with ${cita.nombrePaciente}.',
              )
            : context.tr(
                'Solicitud de ${cita.nombrePaciente} rechazada.',
                'Request from ${cita.nombrePaciente} declined.',
              ),
        tipo: esAceptacion
            ? TipoNotificacionFlotante.exito
            : TipoNotificacionFlotante.advertencia,
        icono: esAceptacion
            ? Icons.event_available_rounded
            : Icons.event_busy_rounded,
      );
    } else if (_controlador.mensajeErrorOperacion != null) {
      NotificacionFlotanteBloom.mostrar(
        context,
        mensaje: _controlador.mensajeErrorOperacion!,
        tipo: TipoNotificacionFlotante.error,
      );
    }
  }

  Future<void> _confirmarAtencionRealizada(CitaProfesional cita) async {
    if (_controlador.estaProcesandoRespuesta) {
      return;
    }

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) {
        final paletaDialogo = contextoDialogo.paleta;
        return AlertDialog(
          key: const Key('dialogoConfirmarAtencionRealizada'),
          backgroundColor: paletaDialogo.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            contextoDialogo.tr(
              '¿La atención se realizó?',
              'Did the appointment take place?',
            ),
          ),
          content: Text(
            contextoDialogo.tr(
              'Confirma que atendiste esta cita. Después, el paciente podrá calificar su atención.',
              'Confirm that you attended this appointment. Afterwards, the patient will be able to rate their care.',
            ),
          ),
          actions: [
            TextButton(
              key: const Key('botonVolverConfirmarAtencion'),
              onPressed: () => Navigator.of(contextoDialogo).pop(false),
              child: Text(contextoDialogo.tr('Volver', 'Back')),
            ),
            ElevatedButton(
              key: const Key('botonConfirmarAtencion'),
              onPressed: () => Navigator.of(contextoDialogo).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: paletaDialogo.colorExito,
                foregroundColor: paletaDialogo.colorSobrePrincipal,
              ),
              child: Text(
                contextoDialogo.tr('Confirmar atención', 'Confirm care'),
              ),
            ),
          ],
        );
      },
    );

    if (confirmado != true || !mounted) {
      return;
    }

    final exito = await _controlador.finalizarCita(cita.idCita);
    if (exito) {
      widget.alCambiarCitas?.call();
      await Future.wait([
        _cargarAdelantos(),
        if (_debeConsultarPagosCompletos)
          _controladorPagosCompletos.cargarPagosPropios(),
      ]);
    }
    if (!mounted) {
      return;
    }

    if (exito) {
      NotificacionFlotanteBloom.mostrar(
        context,
        clave: const Key('avisoAtencionRealizadaProfesional'),
        mensaje:
            _controlador.mensajeExito ??
            'Atención realizada registrada para ${cita.nombrePaciente}.',
        tipo: TipoNotificacionFlotante.exito,
        icono: Icons.task_alt_rounded,
      );
    } else if (_controlador.mensajeErrorOperacion != null) {
      NotificacionFlotanteBloom.mostrar(
        context,
        clave: const Key('avisoErrorAtencionRealizadaProfesional'),
        mensaje: _controlador.mensajeErrorOperacion!,
        tipo: TipoNotificacionFlotante.error,
      );
    }
  }

  Future<void> _confirmarYEliminarCitaDeBandeja(CitaProfesional cita) async {
    if (_controlador.estaProcesandoRespuesta) {
      return;
    }

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) {
        return AlertDialog(
          key: const Key('dialogoConfirmarEliminarCitaProfesional'),
          backgroundColor: context.paleta.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            contextoDialogo.tr(
              '¿Ocultar esta cita de tu lista?',
              'Hide this appointment from your list?',
            ),
          ),
          content: Text(
            contextoDialogo.tr(
              'La cita seguirá guardada en el historial del paciente y conservará sus datos.',
              'The appointment will remain saved in the patient\'s history and keep its data.',
            ),
            style: const TextStyle(height: 1.35),
          ),
          actions: [
            TextButton(
              key: const Key('botonCancelarEliminarCitaProfesional'),
              onPressed: () => Navigator.of(contextoDialogo).pop(false),
              child: Text(contextoDialogo.tr('Cancelar', 'Cancel')),
            ),
            ElevatedButton.icon(
              key: const Key('botonConfirmarEliminarCitaProfesional'),
              style: ElevatedButton.styleFrom(
                backgroundColor: context.paleta.colorPrincipal,
                minimumSize: const Size(124, 42),
              ),
              onPressed: () => Navigator.of(contextoDialogo).pop(true),
              icon: const Icon(Icons.visibility_off_outlined, size: 18),
              label: Text(contextoDialogo.tr('Ocultar', 'Hide')),
            ),
          ],
        );
      },
    );

    if (confirmado != true || !mounted) {
      return;
    }

    final eliminada = await _controlador.eliminarCitaDeBandeja(cita.idCita);
    if (!eliminada || !mounted) {
      return;
    }

    NotificacionFlotanteBloom.mostrar(
      context,
      clave: const Key('avisoCitaEliminadaLista'),
      mensaje: context.tr(
        'Cita ocultada de tu lista',
        'Appointment hidden from your list',
      ),
      tipo: TipoNotificacionFlotante.informacion,
      duracion: const Duration(milliseconds: 2200),
      icono: Icons.check_circle_outline_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cuerpo = ContenedorRecargaBloom(
      alRecargar: _recargarTodo,
      child: ListView(
        controller: _controladorScrollLista,
        physics: ContenedorRecargaBloom.fisicaDesplazamiento,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        children: [
          _construirCabeceraCompacta(),
          const SizedBox(height: 14),
          _construirBarraBusquedaYFiltros(),
          if (_controlador.filtroAvanzado.tieneFiltrosActivos) ...[
            const SizedBox(height: 10),
            _construirChipsFiltrosActivos(),
          ],
          const SizedBox(height: 14),
          _construirBarraPestanasEstado(),
          const SizedBox(height: 14),
          if (_controlador.mensajeErrorOperacion != null) ...[
            _construirBannerErrorOperacion(_controlador.mensajeErrorOperacion!),
            const SizedBox(height: 12),
          ],
          _construirContenidoLista(),
          const SizedBox(height: 24),
        ],
      ),
    );

    if (widget.esVistaIntegrada) {
      return cuerpo;
    }

    return Scaffold(
      backgroundColor: context.paleta.colorFondo,
      appBar: AppBar(title: Text(context.tr('Solicitudes', 'Requests'))),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(child: cuerpo),
      ),
    );
  }

  /// Encabezado limpio con menu hamburguesa a la izquierda, titulo y campana
  /// de notificaciones a la derecha, mas insignia de zona horaria Ecuador.
  Widget _construirCabeceraCompacta() {
    final paleta = TemaPsicobloom.paleta(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (widget.botonMenuIzquierdo != null) ...[
              widget.botonMenuIzquierdo!,
              const SizedBox(width: 4),
            ],
            Expanded(
              child: Text(
                context.tr('Solicitudes de citas', 'Appointment requests'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: paleta.colorTexto,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            if (widget.botonNotificacionesDerecho != null)
              widget.botonNotificacionesDerecho!,
          ],
        ),
        const SizedBox(height: 6),
        Container(
          key: const Key('insigniaZonaHorariaSolicitudes'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: paleta.colorLavanda.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: context.paleta.colorBorde.withValues(alpha: 0.8),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _IconoBanderaEcuador(
                key: Key('iconoBanderaEcuadorSolicitudes'),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  context.tr(
                    'Horario de Ecuador (América/Guayaquil)',
                    'Ecuador time (America/Guayaquil)',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: context.paleta.colorPrincipalOscuro,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Buscador instantaneo por paciente o fecha + boton de apertura del modal de filtros.
  /// Cumple WCAG 2.2: bordes limpios con foco visible de 2 px, areas tactiles >= 48 px
  /// y contraste AA en icono, placeholder y acciones.
  Widget _construirBarraBusquedaYFiltros() {
    final paleta = context.paleta;
    final cantidadFiltros = _controlador.filtroAvanzado.cantidadFiltrosActivos;
    final tieneFiltros = cantidadFiltros > 0;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Semantics(
            textField: true,
            label: context.tr(
              'Buscar solicitudes por paciente o fecha',
              'Search requests by patient or date',
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: paleta.colorPrincipal.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: TextField(
                key: const Key('campoBusquedaSolicitudesProfesional'),
                controller: _controladorCampoBusqueda,
                onChanged: _controlador.actualizarTextoBusqueda,
                textInputAction: TextInputAction.search,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: paleta.colorTexto,
                ),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: paleta.colorSuperficie,
                  isDense: false,
                  constraints: const BoxConstraints(minHeight: 48),
                  hintText: context.tr(
                    'Buscar paciente o fecha...',
                    'Search patient or date...',
                  ),
                  hintStyle: TextStyle(
                    fontSize: 14,
                    color: paleta.colorTextoSecundario,
                  ),
                  prefixIcon: Padding(
                    padding: const EdgeInsets.only(left: 14, right: 8),
                    child: Icon(
                      Icons.search_rounded,
                      size: 21,
                      color: paleta.colorPrincipal,
                    ),
                  ),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 42,
                    minHeight: 44,
                  ),
                  suffixIcon: _controlador.tieneBusquedaActiva
                      ? IconButton(
                          key: const Key('botonLimpiarBusquedaSolicitudes'),
                          tooltip: context.tr(
                            'Borrar búsqueda',
                            'Clear search',
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                          onPressed: () {
                            _controladorCampoBusqueda.clear();
                            _controlador.actualizarTextoBusqueda('');
                          },
                          icon: Icon(
                            Icons.close_rounded,
                            size: 19,
                            color: paleta.colorTextoSecundario,
                          ),
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: paleta.colorBorde,
                      width: 1.2,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: paleta.colorBorde,
                      width: 1.2,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: paleta.colorPrincipal,
                      width: 2.0,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Semantics(
          button: true,
          label: tieneFiltros
              ? 'Filtrar solicitudes, $cantidadFiltros filtros activos'
              : 'Filtrar solicitudes',
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: paleta.colorPrincipal.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Material(
                  color: tieneFiltros
                      ? paleta.colorLavanda
                      : paleta.colorSuperficie,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: tieneFiltros
                          ? paleta.colorPrincipal
                          : paleta.colorBorde,
                      width: tieneFiltros ? 1.5 : 1.2,
                    ),
                  ),
                  child: InkWell(
                    key: const Key('botonAbrirFiltrosSolicitudes'),
                    borderRadius: BorderRadius.circular(16),
                    onTap: _abrirPanelFiltros,
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: Icon(
                        Icons.tune_rounded,
                        size: 21,
                        color: tieneFiltros
                            ? paleta.colorPrincipalOscuro
                            : paleta.colorTexto,
                      ),
                    ),
                  ),
                ),
              ),
              if (tieneFiltros)
                Positioned(
                  right: -4,
                  top: -4,
                  child: Container(
                    key: const Key('insigniaCantidadFiltrosSolicitudes'),
                    constraints: const BoxConstraints(
                      minWidth: 20,
                      minHeight: 20,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: paleta.colorPrincipal,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: paleta.colorSuperficie,
                        width: 1.5,
                      ),
                    ),
                    child: Text(
                      '$cantidadFiltros',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// Chips removibles de filtros aplicados (ej. Presencial x, Esta semana x, 45 min x).
  Widget _construirChipsFiltrosActivos() {
    final filtro = _controlador.filtroAvanzado;
    return Wrap(
      key: const Key('contenedorChipsFiltrosActivos'),
      spacing: 8,
      runSpacing: 8,
      children: [
        if (filtro.tieneModalidadActiva)
          _construirChipFiltroRemovible(
            clave: const Key('chipFiltroActivo_modalidad'),
            etiqueta: TraduccionesPsicobloom.etiquetaModalidad(
              filtro.modalidad,
            ),
            iconoCategoria: Icons.medical_information_outlined,
            alQuitar: _controlador.quitarFiltroModalidad,
          ),
        if (filtro.tieneRangoFechaActivo)
          _construirChipFiltroRemovible(
            clave: const Key('chipFiltroActivo_fecha'),
            etiqueta: filtro.etiquetaChipFecha,
            iconoCategoria: Icons.date_range_rounded,
            alQuitar: _controlador.quitarFiltroRangoFecha,
          ),
        if (filtro.tieneDuracionActiva)
          _construirChipFiltroRemovible(
            clave: const Key('chipFiltroActivo_duracion'),
            etiqueta: filtro.etiquetaChipDuracion,
            iconoCategoria: Icons.schedule_rounded,
            alQuitar: _controlador.quitarFiltroDuracion,
          ),
      ],
    );
  }

  Widget _construirChipFiltroRemovible({
    required Key clave,
    required String etiqueta,
    required IconData iconoCategoria,
    required VoidCallback alQuitar,
  }) {
    return Semantics(
      button: true,
      label: 'Quitar filtro $etiqueta',
      child: Material(
        color: context.paleta.colorLavanda,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          key: clave,
          borderRadius: BorderRadius.circular(999),
          onTap: alQuitar,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            child: Padding(
              padding: const EdgeInsets.only(
                left: 12,
                right: 10,
                top: 8,
                bottom: 8,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    iconoCategoria,
                    size: 15,
                    color: context.paleta.colorPrincipalOscuro,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    etiqueta,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: context.paleta.colorPrincipalOscuro,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: context.paleta.colorPrincipalOscuro,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Pestañas de estado con indicador inferior morado y realce lavanda suave.
  Widget _construirBarraPestanasEstado() {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: context.paleta.colorBorde, width: 1.0),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: FiltroEstadoCitaProfesional.values
              .map(_construirPestanaEstado)
              .toList(),
        ),
      ),
    );
  }

  Widget _construirPestanaEstado(FiltroEstadoCitaProfesional filtro) {
    final seleccionado = _controlador.filtroSeleccionado == filtro;
    final cantidad = _controlador.cantidadFiltradaPorEstado(filtro);
    final IconData iconoFiltro;
    final String etiquetaFiltro;
    switch (filtro) {
      case FiltroEstadoCitaProfesional.pendientes:
        iconoFiltro = Icons.hourglass_top_rounded;
        etiquetaFiltro = context.tr('Pendientes', 'Pending');
        break;
      case FiltroEstadoCitaProfesional.confirmadas:
        iconoFiltro = Icons.check_circle_outline_rounded;
        etiquetaFiltro = context.tr('Confirmadas', 'Confirmed');
        break;
      case FiltroEstadoCitaProfesional.finalizadas:
        iconoFiltro = Icons.task_alt_rounded;
        etiquetaFiltro = context.tr('Finalizadas', 'Completed');
        break;
      case FiltroEstadoCitaProfesional.rechazadas:
        iconoFiltro = Icons.cancel_outlined;
        etiquetaFiltro = context.tr('Rechazadas', 'Declined');
        break;
      case FiltroEstadoCitaProfesional.canceladas:
        iconoFiltro = Icons.event_busy_rounded;
        etiquetaFiltro = context.tr('Canceladas', 'Cancelled');
        break;
    }

    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Semantics(
        button: true,
        selected: seleccionado,
        label: '$etiquetaFiltro ($cantidad)',
        child: Material(
          color: seleccionado
              ? context.paleta.colorLavanda.withValues(alpha: 0.85)
              : Colors.transparent,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
          child: InkWell(
            key: Key('filtroCitasProfesional_${filtro.valorEstado}'),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            onTap: _controlador.estaProcesandoRespuesta
                ? null
                : () => _controlador.cambiarFiltro(filtro),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(12),
                ),
                border: Border(
                  bottom: BorderSide(
                    color: seleccionado
                        ? context.paleta.colorPrincipal
                        : Colors.transparent,
                    width: 2.6,
                  ),
                ),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    iconoFiltro,
                    size: 15,
                    color: seleccionado
                        ? context.paleta.colorPrincipalOscuro
                        : context.paleta.colorTextoSecundario,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$etiquetaFiltro ($cantidad)',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: seleccionado
                          ? FontWeight.w700
                          : FontWeight.w600,
                      color: seleccionado
                          ? context.paleta.colorPrincipalOscuro
                          : context.paleta.colorTextoSecundario,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _construirBannerErrorOperacion(String mensaje) {
    return Container(
      key: const Key('bannerErrorOperacionCitasProfesional'),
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

  Widget _construirContenidoLista() {
    if (_controlador.estaCargando) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 42),
        child: Center(
          child: CircularProgressIndicator(
            color: context.paleta.colorPrincipal,
          ),
        ),
      );
    }

    if (_controlador.mensajeErrorCarga != null) {
      return Container(
        key: const Key('estadoErrorCitasProfesional'),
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
              _controlador.mensajeErrorCarga!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.paleta.colorError,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('botonReintentarCitasProfesional'),
              onPressed: () => unawaited(_controlador.cargarCitasPropias()),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(context.tr('Reintentar', 'Retry')),
            ),
          ],
        ),
      );
    }

    final citasFiltradas = _controlador.citasFiltradas;
    if (citasFiltradas.isEmpty) {
      return _construirEstadoVacioAmigable();
    }

    final citasPagina = _controlador.citasPaginaActual;
    final paginaActual = _controlador.paginaActual;
    final totalPaginas = _controlador.totalPaginas;
    final totalResultados = citasFiltradas.length;
    final textoConteo = totalResultados == 1
        ? context.tr('Mostrando 1 resultado', 'Showing 1 result')
        : context.tr(
            'Mostrando $totalResultados resultados',
            'Showing $totalResultados results',
          );
    final claveBloquePagina = ValueKey<String>(
      'pagina_${_controlador.filtroSeleccionado.valorEstado}_$paginaActual',
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_controlador.tieneBusquedaOFiltrosActivos) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10, left: 2),
            child: Text(
              textoConteo,
              key: const Key('contadorResultadosFiltradosSolicitudes'),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: context.paleta.colorTextoSecundario,
              ),
            ),
          ),
        ],
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: totalPaginas <= 1
              ? null
              : (detalles) {
                  final velocidad = detalles.primaryVelocity ?? 0;
                  if (velocidad < -260 && paginaActual < totalPaginas) {
                    _cambiarAPagina(paginaActual + 1);
                  } else if (velocidad > 260 && paginaActual > 1) {
                    _cambiarAPagina(paginaActual - 1);
                  }
                },
          child: ClipRect(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (hijoActual, hijosPrevios) {
                return Stack(
                  alignment: Alignment.topCenter,
                  children: <Widget>[...hijosPrevios, ?hijoActual],
                );
              },
              transitionBuilder: (hijo, animacion) {
                final esEntrante = hijo.key == claveBloquePagina;
                final signo = _direccionDesplazamientoPagina.toDouble();
                // Al avanzar de pagina, el bloque anterior se desplaza a la derecha
                // mientras entra suavemente el nuevo grupo de citas.
                final desplazamiento = esEntrante
                    ? Tween<Offset>(
                        begin: Offset(-0.22 * signo, 0),
                        end: Offset.zero,
                      ).animate(animacion)
                    : Tween<Offset>(
                        begin: Offset(0.28 * signo, 0),
                        end: Offset.zero,
                      ).animate(ReverseAnimation(animacion));

                return FadeTransition(
                  opacity: animacion,
                  child: SlideTransition(position: desplazamiento, child: hijo),
                );
              },
              child: Column(
                key: claveBloquePagina,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: citasPagina
                    .map(
                      (cita) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _construirTarjetaCitaProfesional(cita),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
        ),
        if (totalPaginas > 1) ...[
          const SizedBox(height: 6),
          _construirPaginadorCircular(
            paginaActual: paginaActual,
            totalPaginas: totalPaginas,
            totalResultados: totalResultados,
          ),
        ],
      ],
    );
  }

  /// Paginador circular numerado W3C/UX (1, 2, 3...) para navegar bloques de 3 citas.
  Widget _construirPaginadorCircular({
    required int paginaActual,
    required int totalPaginas,
    required int totalResultados,
  }) {
    final inicio = _controlador.indiceInicioPaginaActual;
    final fin = _controlador.indiceFinPaginaActual;
    final numerosVisibles = _calcularNumerosPaginador(
      paginaActual: paginaActual,
      totalPaginas: totalPaginas,
    );

    return Semantics(
      container: true,
      label: 'Paginación de solicitudes, página $paginaActual de $totalPaginas',
      child: Container(
        key: const Key('barraPaginacionSolicitudes'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: context.paleta.colorSuperficie,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.paleta.colorBorde),
        ),
        child: Column(
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                _construirBotonFlechaPagina(
                  clave: const Key('botonPaginaAnteriorSolicitudes'),
                  icono: Icons.chevron_left_rounded,
                  etiquetaSemantica: 'Página anterior',
                  habilitado: paginaActual > 1,
                  alTocar: () => _cambiarAPagina(paginaActual - 1),
                ),
                ...numerosVisibles.map((numero) {
                  if (numero == -1) {
                    return Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        '…',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: context.paleta.colorTextoSecundario,
                        ),
                      ),
                    );
                  }
                  final seleccionado = numero == paginaActual;
                  return _construirBotonNumeroCircular(
                    numero: numero,
                    seleccionado: seleccionado,
                  );
                }),
                _construirBotonFlechaPagina(
                  clave: const Key('botonPaginaSiguienteSolicitudes'),
                  icono: Icons.chevron_right_rounded,
                  etiquetaSemantica: 'Página siguiente',
                  habilitado: paginaActual < totalPaginas,
                  alTocar: () => _cambiarAPagina(paginaActual + 1),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              context.tr(
                'Página $paginaActual de $totalPaginas · Citas $inicio–$fin de $totalResultados',
                'Page $paginaActual of $totalPaginas · Appointments $inicio–$fin of $totalResultados',
              ),
              key: const Key('textoResumenPaginacionSolicitudes'),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: context.paleta.colorTextoSecundario,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<int> _calcularNumerosPaginador({
    required int paginaActual,
    required int totalPaginas,
  }) {
    if (totalPaginas <= 5) {
      return List<int>.generate(totalPaginas, (i) => i + 1);
    }
    final lista = <int>[1];
    final desde = (paginaActual - 1).clamp(2, totalPaginas - 2);
    final hasta = (paginaActual + 1).clamp(3, totalPaginas - 1);
    if (desde > 2) {
      lista.add(-1);
    }
    for (var n = desde; n <= hasta; n++) {
      lista.add(n);
    }
    if (hasta < totalPaginas - 1) {
      lista.add(-1);
    }
    lista.add(totalPaginas);
    return lista;
  }

  Widget _construirBotonNumeroCircular({
    required int numero,
    required bool seleccionado,
  }) {
    return Semantics(
      button: true,
      selected: seleccionado,
      label: seleccionado ? 'Página $numero, actual' : 'Ir a página $numero',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('botonPaginaSolicitudes_$numero'),
          customBorder: const CircleBorder(),
          onTap: seleccionado ? null : () => _cambiarAPagina(numero),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: seleccionado
                      ? context.paleta.colorPrincipal
                      : context.paleta.colorFondo,
                  border: Border.all(
                    color: seleccionado
                        ? context.paleta.colorPrincipal
                        : context.paleta.colorBorde,
                    width: seleccionado ? 1.5 : 1.0,
                  ),
                  boxShadow: seleccionado
                      ? [
                          BoxShadow(
                            color: context.paleta.colorPrincipal.withValues(
                              alpha: 0.25,
                            ),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  '$numero',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: seleccionado
                        ? Colors.white
                        : context.paleta.colorPrincipalOscuro,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _construirBotonFlechaPagina({
    required Key clave,
    required IconData icono,
    required String etiquetaSemantica,
    required bool habilitado,
    required VoidCallback alTocar,
  }) {
    return Semantics(
      button: true,
      enabled: habilitado,
      label: etiquetaSemantica,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: clave,
          customBorder: const CircleBorder(),
          onTap: habilitado ? alTocar : null,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: habilitado
                      ? context.paleta.colorLavanda.withValues(alpha: 0.65)
                      : context.paleta.colorFondo.withValues(alpha: 0.5),
                  border: Border.all(
                    color: habilitado
                        ? context.paleta.colorBorde
                        : context.paleta.colorBorde.withValues(alpha: 0.45),
                  ),
                ),
                child: Icon(
                  icono,
                  size: 20,
                  color: habilitado
                      ? context.paleta.colorPrincipalOscuro
                      : context.paleta.colorTextoSecundario.withValues(
                          alpha: 0.4,
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Estado vacio ilustrado con 3 imagenes diferenciadas para Pendientes, Confirmadas y Rechazadas.
  Widget _construirEstadoVacioAmigable() {
    if (_controlador.tieneBusquedaOFiltrosActivos) {
      return Container(
        key: const Key('estadoSinCitasProfesional'),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
        decoration: BoxDecoration(
          color: context.paleta.colorSuperficie,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.paleta.colorBorde),
        ),
        child: Column(
          children: [
            const IlustracionAdaptativaBloom(
              key: Key('ilustracionSinResultadosFiltros'),
              tipo: TipoIlustracionAdaptativa.sinResultadosFiltros,
              alto: 160,
              etiquetaSemantica: 'Ilustración de filtros sin resultados',
            ),
            const SizedBox(height: 14),
            Text(
              context.tr(
                'Sin resultados para estos filtros',
                'No results for these filters',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: context.paleta.colorTexto,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              context.tr(
                'Intenta cambiar la modalidad o el rango de fecha para encontrar lo que buscas.',
                'Try changing the format or date range to find what you are looking for.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: context.paleta.colorTextoSecundario,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              key: const Key('botonBorrarFiltrosSolicitudes'),
              onPressed: _limpiarTodoBusquedaYFiltros,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(168, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
              label: Text(context.tr('Borrar filtros', 'Clear filters')),
            ),
          ],
        ),
      );
    }

    final TipoIlustracionAdaptativa tipoIlustracionAdaptativa;
    final Key claveIlustracion;
    final String tituloEstado;
    final String descripcionEstado;

    switch (_controlador.filtroSeleccionado) {
      case FiltroEstadoCitaProfesional.pendientes:
        tipoIlustracionAdaptativa = TipoIlustracionAdaptativa.pendientesVacio;
        claveIlustracion = const Key('ilustracionSolicitudesAlDia');
        tituloEstado = context.tr('Todo al día por aquí', 'All caught up here');
        descripcionEstado = context.tr(
          'No tienes solicitudes pendientes por responder. Te avisaremos cuando llegue una nueva reserva.',
          'You have no pending requests to answer. We will notify you when a new booking arrives.',
        );
        break;
      case FiltroEstadoCitaProfesional.confirmadas:
        tipoIlustracionAdaptativa = TipoIlustracionAdaptativa.confirmadasVacio;
        claveIlustracion = const Key('ilustracionConfirmadasVacio');
        tituloEstado = context.tr(
          'Sin sesiones confirmadas aún',
          'No confirmed sessions yet',
        );
        descripcionEstado = context.tr(
          'Cuando aceptes una solicitud de tus pacientes, tus próximas sesiones aparecerán organizadas aquí.',
          'Once you accept a patient request, your upcoming sessions will appear organized here.',
        );
        break;
      case FiltroEstadoCitaProfesional.finalizadas:
        tipoIlustracionAdaptativa = TipoIlustracionAdaptativa.confirmadasVacio;
        claveIlustracion = const Key('ilustracionFinalizadasVacio');
        tituloEstado = context.tr(
          'Sin atenciones finalizadas',
          'No completed appointments',
        );
        descripcionEstado = context.tr(
          'Cuando confirmes que una sesión se realizó, quedará registrada aquí para tu historial.',
          'Once you confirm that a session took place, it will be recorded here in your history.',
        );
        break;
      case FiltroEstadoCitaProfesional.rechazadas:
        tipoIlustracionAdaptativa = TipoIlustracionAdaptativa.rechazadasVacio;
        claveIlustracion = const Key('ilustracionRechazadasVacio');
        tituloEstado = context.tr(
          'Sin solicitudes rechazadas',
          'No declined requests',
        );
        descripcionEstado = context.tr(
          'Tu registro está despejado. Aquí se archivarán las solicitudes que decidas no aceptar.',
          'Your record is clear. Requests you choose not to accept will be archived here.',
        );
        break;
      case FiltroEstadoCitaProfesional.canceladas:
        tipoIlustracionAdaptativa = TipoIlustracionAdaptativa.canceladasVacio;
        claveIlustracion = const Key('ilustracionCanceladasVacio');
        tituloEstado = context.tr(
          'Sin citas canceladas',
          'No cancelled appointments',
        );
        descripcionEstado = context.tr(
          'No tienes reservas canceladas registradas en tu historial.',
          'You have no cancelled bookings recorded in your history.',
        );
        break;
    }

    return Container(
      key: const Key('estadoSinCitasProfesional'),
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        children: [
          IlustracionAdaptativaBloom(
            key: claveIlustracion,
            tipo: tipoIlustracionAdaptativa,
            alto: 164,
          ),
          const SizedBox(height: 14),
          Semantics(
            header: true,
            child: Text(
              tituloEstado,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: context.paleta.colorTexto,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            descripcionEstado,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              color: context.paleta.colorTextoSecundario,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaCitaProfesional(CitaProfesional cita) {
    final ahoraUtc = _controlador.obtenerAhoraUtc();
    final puedeResponder = cita.puedeResponder(referenciaUtc: ahoraUtc);
    final esPendienteVencida = cita.esPendiente && !puedeResponder;
    final estaEnCurso =
        cita.esConfirmada && cita.estaEnCursoEnEcuador(referenciaUtc: ahoraUtc);
    final yaConcluyo =
        cita.esConfirmada && cita.yaConcluyoEnEcuador(referenciaUtc: ahoraUtc);
    final estaEnProceso =
        _controlador.estaProcesandoRespuesta &&
        _controlador.idCitaEnProceso == cita.idCita;

    final Color colorFondoEstado;
    final Color colorTextoEstado;
    final IconData iconoEstado;
    final String etiquetaVisibleEstado;

    if (esPendienteVencida) {
      colorFondoEstado = context.paleta.colorSuperficieElevada;
      colorTextoEstado = context.paleta.colorTextoSecundario;
      iconoEstado = Icons.event_busy_rounded;
      etiquetaVisibleEstado = context.tr('Vencida', 'Expired');
    } else if (cita.esPendiente) {
      colorFondoEstado = context.paleta.colorFondoAdvertencia;
      colorTextoEstado = context.paleta.colorAdvertencia;
      iconoEstado = Icons.hourglass_top_rounded;
      etiquetaVisibleEstado = cita.etiquetaEstado;
    } else if (cita.esFinalizada) {
      colorFondoEstado = context.paleta.colorFondoExito;
      colorTextoEstado = context.paleta.colorExito;
      iconoEstado = Icons.task_alt_rounded;
      etiquetaVisibleEstado = cita.etiquetaEstado;
    } else if (cita.esConfirmada) {
      colorFondoEstado = context.paleta.colorMenta;
      colorTextoEstado = context.paleta.colorSecundario;
      iconoEstado = Icons.check_circle_outline_rounded;
      etiquetaVisibleEstado = cita.etiquetaEstado;
    } else {
      colorFondoEstado = context.paleta.colorFondoError;
      colorTextoEstado = context.paleta.colorError;
      iconoEstado = Icons.cancel_outlined;
      etiquetaVisibleEstado = cita.etiquetaEstado;
    }

    final bool permiteCancelarAun =
        (cita.esPendiente && puedeResponder) ||
        (cita.esConfirmada && !yaConcluyo && !estaEnCurso);
    final String etiquetaBotonGestion = cita.esCancelada
        ? context.tr('Historial y devolución', 'History & refund')
        : (permiteCancelarAun
              ? context.tr('Cancelar o ver historial', 'Cancel or view history')
              : context.tr(
                  'Ver historial de la reserva',
                  'View booking history',
                ));

    return Container(
      key: Key('tarjetaCitaProfesional_${cita.idCita}'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: estaEnCurso
              ? context.paleta.colorSecundario.withValues(alpha: 0.5)
              : context.paleta.colorBorde,
          width: estaEnCurso ? 1.3 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: context.paleta.colorTexto.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _construirAvatarPaciente(cita),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cita.nombrePaciente,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          Icons.medical_information_outlined,
                          size: 14,
                          color: context.paleta.colorTextoSecundario,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            TraduccionesPsicobloom.etiquetaModalidad(
                              cita.modalidadProfesional,
                            ),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: context.paleta.colorTextoSecundario,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Semantics(
                    label: 'Estado de la cita: $etiquetaVisibleEstado',
                    child: Container(
                      key: Key('chipEstadoCitaProfesional_${cita.idCita}'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: colorFondoEstado,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(iconoEstado, size: 14, color: colorTextoEstado),
                          const SizedBox(width: 4),
                          Text(
                            etiquetaVisibleEstado,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: colorTextoEstado,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (estaEnCurso || yaConcluyo) ...[
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: estaEnCurso
                            ? context.paleta.colorMenta
                            : context.paleta.colorFondo,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: estaEnCurso
                              ? context.paleta.colorSecundario.withValues(
                                  alpha: 0.35,
                                )
                              : context.paleta.colorBorde,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            estaEnCurso
                                ? Icons.fiber_manual_record_rounded
                                : Icons.task_alt_rounded,
                            size: estaEnCurso ? 9 : 12,
                            color: estaEnCurso
                                ? context.paleta.colorSecundario
                                : context.paleta.colorTextoSecundario,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            estaEnCurso
                                ? context.tr('En curso ahora', 'In progress')
                                : context.tr('Atendida', 'Completed'),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: estaEnCurso
                                  ? context.paleta.colorSecundario
                                  : context.paleta.colorTextoSecundario,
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: context.paleta.colorFondo,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: context.paleta.colorBorde.withValues(alpha: 0.7),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.event_outlined,
                      size: 16,
                      color: context.paleta.colorPrincipal,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        cita.fechaLegible,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: context.paleta.colorTexto,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_outlined,
                      size: 16,
                      color: context.paleta.colorPrincipal,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${cita.horaInicioNormalizada} - ${cita.horaFinNormalizada} (${cita.duracionMinutos} min)',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: context.paleta.colorPrincipalOscuro,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (esPendienteVencida) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: context.paleta.colorSuperficieElevada,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: context.paleta.colorBorde.withValues(alpha: 0.7),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.history_toggle_off_rounded,
                    size: 16,
                    color: context.paleta.colorTextoSecundario,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      context.tr(
                        'Solicitud expirada · La fecha programada ya pasó sin confirmarse.',
                        'Expired request · The scheduled date passed without confirmation.',
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        color: context.paleta.colorTextoSecundario,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_errorAdelantos != null) ...[
            const SizedBox(height: 10),
            Container(
              key: Key('avisoErrorAdelantoProfesional_${cita.idCita}'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: context.paleta.colorFondoAdvertencia,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'No se pudo comprobar si esta solicitud requiere adelanto.',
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
                    label: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          ] else if (_adelantosPorCita[cita.idCita] != null) ...[
            const SizedBox(height: 10),
            _construirBloqueAdelantoProfesional(
              _adelantosPorCita[cita.idCita]!,
              permiteCancelarReserva: permiteCancelarAun,
              resumenCita: _construirResumenCitaProfesional(cita),
            ),
          ] else if (_controladorPagosCompletos.pagoDeCita(cita.idCita) !=
              null) ...[
            const SizedBox(height: 10),
            _construirBloquePagoCompletoProfesional(
              cita,
              _controladorPagosCompletos.pagoDeCita(cita.idCita)!,
            ),
          ],
          if (cita.esPendiente ||
              cita.esConfirmada ||
              cita.esFinalizada ||
              cita.esCancelada ||
              cita.esRechazada)
            _construirFilaInferiorHistorialYEliminar(
              cita: cita,
              etiquetaBotonGestion: etiquetaBotonGestion,
              permiteCancelarAun: permiteCancelarAun,
            ),
          if (cita.puedeConfirmarAtencion(referenciaUtc: ahoraUtc)) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: Key('botonAtencionRealizada_${cita.idCita}'),
                onPressed: _controlador.estaProcesandoRespuesta
                    ? null
                    : () => unawaited(_confirmarAtencionRealizada(cita)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.paleta.colorExito,
                  foregroundColor: context.paleta.colorSobrePrincipal,
                  disabledBackgroundColor: context.paleta.colorBorde,
                  disabledForegroundColor: context.paleta.colorTextoSecundario,
                  minimumSize: const Size(44, 48),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                icon: estaEnProceso
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.task_alt_rounded, size: 18),
                label: const Text('Atención realizada'),
              ),
            ),
          ],
          if (puedeResponder &&
              _errorAdelantos == null &&
              !_cargandoAdelantos &&
              (_adelantosPorCita[cita.idCita] == null ||
                  _adelantosPorCita[cita.idCita]!.estadoAdelanto ==
                      'pendiente_aceptacion')) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: Key('botonRechazarCita_${cita.idCita}'),
                    onPressed: _controlador.estaProcesandoRespuesta
                        ? null
                        : () => unawaited(
                            _confirmarDecision(cita, esAceptacion: false),
                          ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.paleta.colorError,
                      side: BorderSide(color: context.paleta.colorError),
                      minimumSize: const Size(44, 48),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: Text(context.tr('Rechazar', 'Decline')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    key: Key('botonAceptarCita_${cita.idCita}'),
                    onPressed: _controlador.estaProcesandoRespuesta
                        ? null
                        : () => unawaited(
                            _confirmarDecision(cita, esAceptacion: true),
                          ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.paleta.colorSecundario,
                      minimumSize: const Size(44, 48),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    icon: estaEnProceso
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_rounded, size: 18),
                    label: Text(context.tr('Aceptar', 'Accept')),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirFilaInferiorHistorialYEliminar({
    required CitaProfesional cita,
    required String etiquetaBotonGestion,
    required bool permiteCancelarAun,
  }) {
    final adelanto = _adelantosPorCita[cita.idCita];
    final tieneRevisionAdelantoPendiente =
        adelanto != null && adelanto.requiereRevisionProfesional;
    final mostrarBotonEliminar =
        _controlador.puedeEliminarCita(cita) && !tieneRevisionAdelantoPendiente;
    final mostrarBotonHistorial =
        cita.esPendiente ||
        cita.esConfirmada ||
        cita.esFinalizada ||
        cita.esCancelada;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        mainAxisAlignment: mostrarBotonHistorial
            ? MainAxisAlignment.spaceBetween
            : MainAxisAlignment.end,
        children: [
          if (mostrarBotonHistorial)
            Flexible(
              child: BotonGestionCancelacion(
                idCita: cita.idCita,
                servicioAdelantos: widget.servicioAdelantos,
                etiquetaBoton: etiquetaBotonGestion,
                rellenoSuperior: 0,
                iconoBoton: permiteCancelarAun
                    ? Icons.event_busy_outlined
                    : Icons.history_rounded,
                resumenCita: _construirResumenCitaProfesional(cita),
                alActualizar: () {
                  if (mounted) {
                    unawaited(_recargarTodo());
                    widget.alCambiarCitas?.call();
                  }
                },
              ),
            ),
          if (mostrarBotonHistorial && mostrarBotonEliminar)
            const SizedBox(width: 6),
          if (mostrarBotonEliminar)
            Semantics(
              button: true,
              label: 'Ocultar cita de ${cita.nombrePaciente} de mi lista',
              child: TextButton.icon(
                key: Key('botonEliminarCitaProfesional_${cita.idCita}'),
                onPressed: _controlador.estaProcesandoRespuesta
                    ? null
                    : () => unawaited(_confirmarYEliminarCitaDeBandeja(cita)),
                style: TextButton.styleFrom(
                  foregroundColor: context.paleta.colorTextoSecundario,
                  backgroundColor: context.paleta.colorLavanda.withValues(
                    alpha: 0.45,
                  ),
                  minimumSize: const Size(44, 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  tapTargetSize: MaterialTapTargetSize.padded,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: context.paleta.colorBorde),
                  ),
                ),
                icon: const Icon(Icons.visibility_off_outlined, size: 15),
                label: Text(
                  context.tr('Ocultar de mi lista', 'Hide from my list'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _abrirPagoCompletoProfesional(
    CitaProfesional cita,
    PagoCompletoCita pago,
  ) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => HojaPagoCompletoCita(
          idCita: cita.idCita,
          esProfesional: true,
          controlador: _controladorPagosCompletos,
          pagoInicial: pago,
          alActualizar: () {
            unawaited(_recargarTodo());
            widget.alCambiarCitas?.call();
          },
        ),
      ),
    );
    if (!mounted) return;
    unawaited(_recargarTodo());
    widget.alCambiarCitas?.call();
  }

  Widget _construirBloquePagoCompletoProfesional(
    CitaProfesional cita,
    PagoCompletoCita pago,
  ) {
    final paleta = context.paleta;
    final mostrarComprobante = cita.esFinalizada && pago.tieneComprobante;

    return Container(
      key: Key('bloquePagoCompletoProfesional_${cita.idCita}'),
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
            ],
          ),
          const SizedBox(height: 4),
          if (mostrarComprobante) ...[
            Text(
              'Comprobante adjuntado (verifica el ingreso en tu cuenta bancaria).',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: paleta.colorInformacion,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: Key(
                'botonVerComprobantePagoCompletoProfesional_${cita.idCita}',
              ),
              onPressed: () =>
                  unawaited(_abrirPagoCompletoProfesional(cita, pago)),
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
          ] else if (cita.esFinalizada) ...[
            Text(
              'Pendiente de comprobante del paciente.',
              style: TextStyle(
                fontSize: 12,
                color: paleta.colorTextoSecundario,
              ),
            ),
          ] else if (cita.esPendiente || cita.esConfirmada) ...[
            Text(
              'Pago completo al finalizar la atención.',
              style: TextStyle(
                fontSize: 12,
                color: paleta.colorTextoSecundario,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirBloqueAdelantoProfesional(
    ResumenAdelantoCita adelanto, {
    required bool permiteCancelarReserva,
    required ResumenCitaParaHistorial resumenCita,
  }) {
    return Container(
      key: Key('bloqueAdelantoProfesional_${adelanto.idCita}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: adelanto.revisionDemorada
            ? context.paleta.colorFondoAdvertencia
            : context.paleta.colorLavanda.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: adelanto.revisionDemorada
              ? context.paleta.colorAdvertencia.withValues(alpha: 0.5)
              : context.paleta.colorPrincipal.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                adelanto.revisionDemorada
                    ? Icons.warning_amber_rounded
                    : Icons.payments_outlined,
                size: 16,
                color: adelanto.revisionDemorada
                    ? context.paleta.colorAdvertencia
                    : context.paleta.colorPrincipal,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Adelanto ${adelanto.textoMontoAdelanto} • ${adelanto.etiquetaEstado}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: adelanto.revisionDemorada
                        ? context.paleta.colorAdvertencia
                        : context.paleta.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          if (adelanto.revisionDemorada) ...[
            const SizedBox(height: 4),
            Text(
              'Han pasado más de 12 horas desde el envío del comprobante. Revisa y verifica el ingreso.',
              style: TextStyle(
                fontSize: 12,
                color: context.paleta.colorAdvertencia,
              ),
            ),
          ],
          if (adelanto.estadoAdelanto != 'pendiente_aceptacion') ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: Key('botonRevisarAdelantoProfesional_${adelanto.idCita}'),
              onPressed: () => _abrirRevisionAdelanto(
                adelanto.idCita,
                permiteCancelarReserva: permiteCancelarReserva,
                resumenCita: resumenCita,
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(44, 44),
                tapTargetSize: MaterialTapTargetSize.padded,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
              ),
              icon: const Icon(Icons.receipt_long_outlined, size: 18),
              label: Text(
                adelanto.requiereRevisionProfesional
                    ? 'Revisar comprobante y verificar ingreso'
                    : 'Ver detalle de adelanto',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirAvatarPaciente(CitaProfesional cita) {
    final iniciales = _obtenerIniciales(cita.nombrePaciente);
    final urlLimpia = cita.fotoPacienteUrl?.trim() ?? '';
    final tieneFoto = urlLimpia.isNotEmpty;

    Widget construirIniciales() {
      return Center(
        child: Text(
          iniciales,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: context.paleta.colorPrincipalOscuro,
          ),
        ),
      );
    }

    return Container(
      key: Key('avatarPacienteCita_${cita.idCita}'),
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: context.paleta.colorLavanda,
        shape: BoxShape.circle,
        border: Border.all(
          color: context.paleta.colorPrincipal.withValues(alpha: 0.3),
        ),
      ),
      child: ClipOval(
        child: tieneFoto
            ? Image.network(
                urlLimpia,
                key: ValueKey('fotoPacienteCita_${cita.idCita}_$urlLimpia'),
                width: 44,
                height: 44,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => construirIniciales(),
              )
            : construirIniciales(),
      ),
    );
  }

  String _obtenerIniciales(String nombreCompleto) {
    final partes = nombreCompleto
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (partes.length >= 2) {
      return '${partes[0][0]}${partes[1][0]}'.toUpperCase();
    }
    if (partes.length == 1 && partes[0].isNotEmpty) {
      return partes[0][0].toUpperCase();
    }
    return 'P';
  }
}

/// Representacion vectorial nitida de la bandera de Ecuador para evitar que
/// ciertos entornos de escritorio o fuentes sustituyan el emoji por letras "EC".
class _IconoBanderaEcuador extends StatelessWidget {
  const _IconoBanderaEcuador({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Bandera de Ecuador',
      child: Container(
        width: 18,
        height: 13,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(3),
          border: Border.all(
            color: Colors.black.withValues(alpha: 0.12),
            width: 0.5,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Column(
              children: [
                Expanded(
                  flex: 2,
                  child: ColoredBox(
                    color: Color(0xFFFFDD00),
                    child: SizedBox.expand(),
                  ),
                ),
                Expanded(
                  flex: 1,
                  child: ColoredBox(
                    color: Color(0xFF034EA2),
                    child: SizedBox.expand(),
                  ),
                ),
                Expanded(
                  flex: 1,
                  child: ColoredBox(
                    color: Color(0xFFED1C24),
                    child: SizedBox.expand(),
                  ),
                ),
              ],
            ),
            Container(
              width: 3.4,
              height: 4.2,
              decoration: BoxDecoration(
                color: const Color(0xFF8D6E63),
                borderRadius: BorderRadius.circular(2),
                border: Border.all(color: const Color(0xFFFFDD00), width: 0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hoja modal inferior de filtros para Solicitudes (Modalidad, Rango de fecha y Duracion).
class _HojaFiltrosSolicitudesProfesional extends StatefulWidget {
  const _HojaFiltrosSolicitudesProfesional({
    required this.filtroInicial,
    required this.opcionesDuracion,
    required this.fechaReferenciaEcuador,
  });

  final FiltroAvanzadoCitasProfesional filtroInicial;
  final List<int> opcionesDuracion;
  final DateTime fechaReferenciaEcuador;

  @override
  State<_HojaFiltrosSolicitudesProfesional> createState() =>
      _HojaFiltrosSolicitudesProfesionalState();
}

class _HojaFiltrosSolicitudesProfesionalState
    extends State<_HojaFiltrosSolicitudesProfesional> {
  late FiltroAvanzadoCitasProfesional _borrador;

  @override
  void initState() {
    super.initState();
    _borrador = widget.filtroInicial;
  }

  Future<void> _seleccionarRangoPersonalizado() async {
    final base = DateTime(
      widget.fechaReferenciaEcuador.year,
      widget.fechaReferenciaEcuador.month,
      widget.fechaReferenciaEcuador.day,
    );
    final rangoInicial =
        (_borrador.fechaPersonalizadaInicio != null &&
            _borrador.fechaPersonalizadaFin != null)
        ? DateTimeRange(
            start: _borrador.fechaPersonalizadaInicio!,
            end: _borrador.fechaPersonalizadaFin!,
          )
        : DateTimeRange(start: base, end: base.add(const Duration(days: 6)));

    final elegido = await showDateRangePicker(
      context: context,
      firstDate: DateTime(base.year - 2, 1, 1),
      lastDate: DateTime(base.year + 2, 12, 31),
      initialDateRange: rangoInicial,
      helpText: 'Selecciona el rango de fechas',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
      saveText: 'Listo',
    );

    if (elegido != null && mounted) {
      setState(() {
        _borrador = _borrador.copiarCon(
          rangoFecha: FiltroRangoFechaCitaProfesional.personalizado,
          fechaPersonalizadaInicio: elegido.start,
          fechaPersonalizadaFin: elegido.end,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cantidadActiva = _borrador.cantidadFiltrosActivos;
    final textoBotonAplicar = cantidadActiva > 0
        ? context.tr(
            'Aplicar filtros ($cantidadActiva)',
            'Apply filters ($cantidadActiva)',
          )
        : context.tr('Aplicar filtros', 'Apply filters');

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 12,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: context.paleta.colorBorde,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('Filtrar solicitudes', 'Filter requests'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: context.paleta.colorTexto,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const Key('botonLimpiarTodoModalFiltros'),
                  onPressed: () {
                    setState(() {
                      _borrador = FiltroAvanzadoCitasProfesional.vacio;
                    });
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: context.paleta.colorPrincipal,
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  icon: const Icon(Icons.clear_all_rounded, size: 18),
                  label: Text(
                    context.tr('Limpiar todo', 'Clear all'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              context.tr('Modalidad', 'Format'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: context.paleta.colorTexto,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: FiltroAvanzadoCitasProfesional.opcionesModalidad.map((
                opcion,
              ) {
                final esPorDefecto =
                    opcion ==
                    FiltroAvanzadoCitasProfesional.opcionTodasModalidades;
                final seleccionado = _borrador.modalidad == opcion;
                return _ChipSeleccionModal(
                  key: Key('opcionModalModalidad_$opcion'),
                  etiqueta: TraduccionesPsicobloom.etiquetaModalidad(opcion),
                  seleccionado: seleccionado,
                  esOpcionBase: esPorDefecto,
                  alTocar: () {
                    setState(() {
                      _borrador = _borrador.copiarCon(modalidad: opcion);
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            Text(
              context.tr('Rango de fecha', 'Date range'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: context.paleta.colorTexto,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: FiltroRangoFechaCitaProfesional.values.map((rango) {
                final esPorDefecto =
                    rango == FiltroRangoFechaCitaProfesional.todos;
                final seleccionado = _borrador.rangoFecha == rango;
                final etiquetaMostrada =
                    (rango == FiltroRangoFechaCitaProfesional.personalizado &&
                        seleccionado &&
                        _borrador.tieneRangoFechaActivo)
                    ? _borrador.etiquetaChipFecha
                    : rango.etiqueta;

                return _ChipSeleccionModal(
                  key: Key('opcionModalFecha_${rango.codigo}'),
                  etiqueta: etiquetaMostrada,
                  seleccionado: seleccionado,
                  esOpcionBase: esPorDefecto,
                  alTocar: () {
                    if (rango ==
                        FiltroRangoFechaCitaProfesional.personalizado) {
                      unawaited(_seleccionarRangoPersonalizado());
                      return;
                    }
                    setState(() {
                      _borrador = _borrador.copiarCon(
                        rangoFecha: rango,
                        limpiarFechasPersonalizadas: true,
                      );
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            Text(
              context.tr('Duración', 'Duration'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: context.paleta.colorTexto,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ChipSeleccionModal(
                  key: const Key('opcionModalDuracion_todas'),
                  etiqueta: context.tr('Todas', 'All'),
                  seleccionado: !_borrador.tieneDuracionActiva,
                  esOpcionBase: true,
                  alTocar: () {
                    setState(() {
                      _borrador = _borrador.copiarCon(limpiarDuracion: true);
                    });
                  },
                ),
                ...widget.opcionesDuracion.map((minutos) {
                  final seleccionado = _borrador.duracionMinutos == minutos;
                  return _ChipSeleccionModal(
                    key: Key('opcionModalDuracion_$minutos'),
                    etiqueta: '$minutos min',
                    seleccionado: seleccionado,
                    esOpcionBase: false,
                    alTocar: () {
                      setState(() {
                        _borrador = _borrador.copiarCon(
                          duracionMinutos: minutos,
                        );
                      });
                    },
                  );
                }),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                key: const Key('botonAplicarFiltrosModal'),
                onPressed: () => Navigator.of(context).pop(_borrador),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.paleta.colorPrincipalOscuro,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  textoBotonAplicar,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChipSeleccionModal extends StatelessWidget {
  const _ChipSeleccionModal({
    super.key,
    required this.etiqueta,
    required this.seleccionado,
    required this.esOpcionBase,
    required this.alTocar,
  });

  final String etiqueta;
  final bool seleccionado;
  final bool esOpcionBase;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final bool estiloPrimarioOscuro = seleccionado && !esOpcionBase;
    final bool estiloBaseSeleccionado = seleccionado && esOpcionBase;

    final Color colorFondo = estiloPrimarioOscuro
        ? context.paleta.colorPrincipalOscuro
        : estiloBaseSeleccionado
        ? context.paleta.colorLavanda
        : context.paleta.colorSuperficie;

    final Color colorTexto = estiloPrimarioOscuro
        ? Colors.white
        : estiloBaseSeleccionado
        ? context.paleta.colorPrincipalOscuro
        : context.paleta.colorTexto;

    final Color colorBorde = estiloPrimarioOscuro
        ? context.paleta.colorPrincipalOscuro
        : estiloBaseSeleccionado
        ? context.paleta.colorPrincipal.withValues(alpha: 0.45)
        : context.paleta.colorBorde;

    return Semantics(
      button: true,
      selected: seleccionado,
      label: etiqueta,
      child: Material(
        color: colorFondo,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: alTocar,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: colorBorde, width: 1.1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  etiqueta,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: seleccionado
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: colorTexto,
                  ),
                ),
                if (estiloPrimarioOscuro) ...[
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
