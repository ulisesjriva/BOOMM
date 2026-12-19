import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/adelanto_cita.dart';
import 'package:boom/modelos/gestion_cancelacion_cita.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/componentes/hoja_detalle_adelanto_cita.dart';
import 'package:boom/nucleo/componentes/notificacion_flotante_bloom.dart';
import 'package:boom/nucleo/componentes/pantalla_gestion_cancelacion_cita.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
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
    this.esVistaIntegrada = false,
    this.alCambiarCitas,
  });

  final ControladorCitasProfesional? controlador;
  final ServicioCitasProfesional? servicio;
  final ServicioAdelantosCitas servicioAdelantos;
  final bool esVistaIntegrada;
  final VoidCallback? alCambiarCitas;

  @override
  State<PantallaCitasProfesional> createState() =>
      _PantallaCitasProfesionalState();
}

class _PantallaCitasProfesionalState extends State<PantallaCitasProfesional> {
  late final ControladorCitasProfesional _controlador;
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (_esControladorPropio ||
          (_controlador.citas.isEmpty && !_controlador.estaCargando)) {
        unawaited(_recargarTodo());
      } else {
        unawaited(_cargarAdelantos());
      }
    });
  }

  Future<void> _recargarTodo() async {
    await Future.wait([_controlador.cargarCitasPropias(), _cargarAdelantos()]);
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
      rolPersona: 'Paciente',
      fechaLegible: cita.fechaLegible,
      rangoHorario:
          '${cita.horaInicioNormalizada} - ${cita.horaFinNormalizada} (${cita.duracionMinutos} min)',
      modalidad: cita.modalidadProfesional,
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
          backgroundColor: TemaPsicobloom.colorSuperficie,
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
          backgroundColor: TemaPsicobloom.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            esAceptacion
                ? 'Confirmar aceptación de cita'
                : 'Confirmar rechazo de solicitud',
          ),
          content: Text(
            esAceptacion
                ? (esConAdelanto
                      ? '¿Deseas aceptar la solicitud de ${cita.nombrePaciente} para el ${cita.fechaLegible} de ${cita.horaInicioNormalizada} a ${cita.horaFinNormalizada}?\n\nEl horario se mantendrá reservado y se habilitará el envío del adelanto (${adelanto.textoMontoAdelanto}). La cita se confirmará cuando verifiques el ingreso.'
                      : '¿Deseas aceptar la solicitud de ${cita.nombrePaciente} para el ${cita.fechaLegible} de ${cita.horaInicioNormalizada} a ${cita.horaFinNormalizada}?\n\nLa cita pasará a estado confirmada y el horario se mantendrá reservado.')
                : '¿Deseas rechazar la solicitud de ${cita.nombrePaciente} para el ${cita.fechaLegible} de ${cita.horaInicioNormalizada} a ${cita.horaFinNormalizada}?\n\nLa solicitud se conservará como rechazada en el historial y el horario volverá a estar disponible.',
            style: const TextStyle(height: 1.35),
          ),
          actions: [
            TextButton(
              key: const Key('botonCancelarDialogoDecisionCita'),
              onPressed: () => Navigator.of(contextoDialogo).pop(false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              key: Key(
                esAceptacion
                    ? 'botonConfirmarAceptacionCita'
                    : 'botonConfirmarRechazoCita',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: esAceptacion
                    ? TemaPsicobloom.colorSecundario
                    : TemaPsicobloom.colorError,
                minimumSize: const Size(140, 42),
              ),
              onPressed: () => Navigator.of(contextoDialogo).pop(true),
              child: Text(
                esAceptacion ? 'Confirmar aceptación' : 'Confirmar rechazo',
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
            ? 'Cita confirmada con ${cita.nombrePaciente}.'
            : 'Solicitud de ${cita.nombrePaciente} rechazada.',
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
        return AlertDialog(
          key: const Key('dialogoConfirmarAtencionRealizada'),
          backgroundColor: TemaPsicobloom.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('¿La atención se realizó?'),
          content: const Text(
            'Confirma que atendiste esta cita. Después, el paciente podrá calificar su atención.',
          ),
          actions: [
            TextButton(
              key: const Key('botonVolverConfirmarAtencion'),
              onPressed: () => Navigator.of(contextoDialogo).pop(false),
              child: const Text('Volver'),
            ),
            ElevatedButton(
              key: const Key('botonConfirmarAtencion'),
              onPressed: () => Navigator.of(contextoDialogo).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: TemaPsicobloom.colorExito,
              ),
              child: const Text('Confirmar atención'),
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
      await _cargarAdelantos();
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
          backgroundColor: TemaPsicobloom.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('¿Ocultar esta cita de tu lista?'),
          content: const Text(
            'La cita seguirá guardada en el historial del paciente y conservará sus datos.',
            style: TextStyle(height: 1.35),
          ),
          actions: [
            TextButton(
              key: const Key('botonCancelarEliminarCitaProfesional'),
              onPressed: () => Navigator.of(contextoDialogo).pop(false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton.icon(
              key: const Key('botonConfirmarEliminarCitaProfesional'),
              style: ElevatedButton.styleFrom(
                backgroundColor: TemaPsicobloom.colorPrincipal,
                minimumSize: const Size(124, 42),
              ),
              onPressed: () => Navigator.of(contextoDialogo).pop(true),
              icon: const Icon(Icons.visibility_off_outlined, size: 18),
              label: const Text('Ocultar'),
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
      mensaje: 'Cita ocultada de tu lista',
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
      backgroundColor: TemaPsicobloom.colorFondo,
      appBar: AppBar(title: const Text('Solicitudes')),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(child: cuerpo),
      ),
    );
  }

  /// Encabezado limpio sin boton de recarga manual y con insignia de bandera de Ecuador.
  Widget _construirCabeceraCompacta() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Solicitudes de citas',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: TemaPsicobloom.colorTexto,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          key: const Key('insigniaZonaHorariaSolicitudes'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: TemaPsicobloom.colorLavanda.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: TemaPsicobloom.colorBorde.withValues(alpha: 0.8),
            ),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _IconoBanderaEcuador(key: Key('iconoBanderaEcuadorSolicitudes')),
              SizedBox(width: 7),
              Flexible(
                child: Text(
                  'Horario de Ecuador (América/Guayaquil)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: TemaPsicobloom.colorPrincipalOscuro,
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
  Widget _construirBarraBusquedaYFiltros() {
    final cantidadFiltros = _controlador.filtroAvanzado.cantidadFiltrosActivos;
    final tieneFiltros = cantidadFiltros > 0;

    return Row(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: TemaPsicobloom.colorSuperficie,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: TemaPsicobloom.colorBorde, width: 1.1),
              boxShadow: [
                BoxShadow(
                  color: TemaPsicobloom.colorTexto.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: TextField(
              key: const Key('campoBusquedaSolicitudesProfesional'),
              controller: _controladorCampoBusqueda,
              onChanged: _controlador.actualizarTextoBusqueda,
              textInputAction: TextInputAction.search,
              style: const TextStyle(
                fontSize: 14,
                color: TemaPsicobloom.colorTexto,
              ),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Buscar paciente o fecha...',
                hintStyle: const TextStyle(
                  fontSize: 13.5,
                  color: TemaPsicobloom.colorTextoSecundario,
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: TemaPsicobloom.colorTextoSecundario,
                ),
                suffixIcon: _controlador.tieneBusquedaActiva
                    ? IconButton(
                        key: const Key('botonLimpiarBusquedaSolicitudes'),
                        tooltip: 'Borrar búsqueda',
                        onPressed: () {
                          _controladorCampoBusqueda.clear();
                          _controlador.actualizarTextoBusqueda('');
                        },
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: TemaPsicobloom.colorTextoSecundario,
                        ),
                      )
                    : null,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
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
              Material(
                color: tieneFiltros
                    ? TemaPsicobloom.colorLavanda
                    : TemaPsicobloom.colorSuperficie,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: tieneFiltros
                        ? TemaPsicobloom.colorPrincipal
                        : TemaPsicobloom.colorBorde,
                    width: tieneFiltros ? 1.4 : 1.0,
                  ),
                ),
                child: InkWell(
                  key: const Key('botonAbrirFiltrosSolicitudes'),
                  borderRadius: BorderRadius.circular(14),
                  onTap: _abrirPanelFiltros,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Icon(
                      Icons.tune_rounded,
                      size: 21,
                      color: tieneFiltros
                          ? TemaPsicobloom.colorPrincipalOscuro
                          : TemaPsicobloom.colorTexto,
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
                      minWidth: 19,
                      minHeight: 19,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: TemaPsicobloom.colorPrincipal,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: TemaPsicobloom.colorSuperficie,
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
            etiqueta: filtro.modalidad,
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
        color: TemaPsicobloom.colorLavanda,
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
                    color: TemaPsicobloom.colorPrincipalOscuro,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    etiqueta,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: TemaPsicobloom.colorPrincipalOscuro,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: TemaPsicobloom.colorPrincipalOscuro,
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
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: TemaPsicobloom.colorBorde, width: 1.0),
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
    switch (filtro) {
      case FiltroEstadoCitaProfesional.pendientes:
        iconoFiltro = Icons.hourglass_top_rounded;
        break;
      case FiltroEstadoCitaProfesional.confirmadas:
        iconoFiltro = Icons.check_circle_outline_rounded;
        break;
      case FiltroEstadoCitaProfesional.finalizadas:
        iconoFiltro = Icons.task_alt_rounded;
        break;
      case FiltroEstadoCitaProfesional.rechazadas:
        iconoFiltro = Icons.cancel_outlined;
        break;
      case FiltroEstadoCitaProfesional.canceladas:
        iconoFiltro = Icons.event_busy_rounded;
        break;
    }

    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Semantics(
        button: true,
        selected: seleccionado,
        label: '${filtro.etiqueta} ($cantidad)',
        child: Material(
          color: seleccionado
              ? TemaPsicobloom.colorLavanda.withValues(alpha: 0.85)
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
                        ? TemaPsicobloom.colorPrincipal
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
                        ? TemaPsicobloom.colorPrincipalOscuro
                        : TemaPsicobloom.colorTextoSecundario,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${filtro.etiqueta} ($cantidad)',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: seleccionado
                          ? FontWeight.w700
                          : FontWeight.w600,
                      color: seleccionado
                          ? TemaPsicobloom.colorPrincipalOscuro
                          : TemaPsicobloom.colorTextoSecundario,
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
        color: TemaPsicobloom.colorFondoError,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: TemaPsicobloom.colorError.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: TemaPsicobloom.colorError,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              mensaje,
              style: const TextStyle(
                color: TemaPsicobloom.colorError,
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
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 42),
        child: Center(
          child: CircularProgressIndicator(
            color: TemaPsicobloom.colorPrincipal,
          ),
        ),
      );
    }

    if (_controlador.mensajeErrorCarga != null) {
      return Container(
        key: const Key('estadoErrorCitasProfesional'),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: TemaPsicobloom.colorFondoError,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: TemaPsicobloom.colorError.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: TemaPsicobloom.colorError,
              size: 28,
            ),
            const SizedBox(height: 10),
            Text(
              _controlador.mensajeErrorCarga!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: TemaPsicobloom.colorError,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('botonReintentarCitasProfesional'),
              onPressed: () => unawaited(_controlador.cargarCitasPropias()),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Reintentar'),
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
        ? 'Mostrando 1 resultado'
        : 'Mostrando $totalResultados resultados';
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
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: TemaPsicobloom.colorTextoSecundario,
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
          color: TemaPsicobloom.colorSuperficie,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: TemaPsicobloom.colorBorde),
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
                    return const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        '…',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: TemaPsicobloom.colorTextoSecundario,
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
              'Página $paginaActual de $totalPaginas · Citas $inicio–$fin de $totalResultados',
              key: const Key('textoResumenPaginacionSolicitudes'),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: TemaPsicobloom.colorTextoSecundario,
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
                      ? TemaPsicobloom.colorPrincipal
                      : TemaPsicobloom.colorFondo,
                  border: Border.all(
                    color: seleccionado
                        ? TemaPsicobloom.colorPrincipal
                        : TemaPsicobloom.colorBorde,
                    width: seleccionado ? 1.5 : 1.0,
                  ),
                  boxShadow: seleccionado
                      ? [
                          BoxShadow(
                            color: TemaPsicobloom.colorPrincipal.withValues(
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
                        : TemaPsicobloom.colorPrincipalOscuro,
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
                      ? TemaPsicobloom.colorLavanda.withValues(alpha: 0.65)
                      : TemaPsicobloom.colorFondo.withValues(alpha: 0.5),
                  border: Border.all(
                    color: habilitado
                        ? TemaPsicobloom.colorBorde
                        : TemaPsicobloom.colorBorde.withValues(alpha: 0.45),
                  ),
                ),
                child: Icon(
                  icono,
                  size: 20,
                  color: habilitado
                      ? TemaPsicobloom.colorPrincipalOscuro
                      : TemaPsicobloom.colorTextoSecundario.withValues(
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
          color: TemaPsicobloom.colorSuperficie,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: TemaPsicobloom.colorBorde),
        ),
        child: Column(
          children: [
            Image.asset(
              'assets/imagenes/ilustracion_sin_resultados_filtros.png',
              key: const Key('ilustracionSinResultadosFiltros'),
              height: 168,
              fit: BoxFit.contain,
              semanticLabel: 'Ilustración de filtros sin resultados',
              errorBuilder: (_, _, _) => const Icon(
                Icons.manage_search_rounded,
                size: 64,
                color: TemaPsicobloom.colorPrincipal,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Sin resultados para estos filtros',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: TemaPsicobloom.colorTexto,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Intenta cambiar la modalidad o el rango de fecha para encontrar lo que buscas.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: TemaPsicobloom.colorTextoSecundario,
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
              label: const Text('Borrar filtros'),
            ),
          ],
        ),
      );
    }

    final String rutaIlustracion;
    final Key claveIlustracion;
    final String tituloEstado;
    final String descripcionEstado;

    switch (_controlador.filtroSeleccionado) {
      case FiltroEstadoCitaProfesional.pendientes:
        rutaIlustracion = 'assets/imagenes/ilustracion_pendientes_vacio.png';
        claveIlustracion = const Key('ilustracionSolicitudesAlDia');
        tituloEstado = 'Todo al día por aquí';
        descripcionEstado = 'No tienes solicitudes pendientes por responder. Te avisaremos cuando llegue una nueva reserva.';
        break;
      case FiltroEstadoCitaProfesional.confirmadas:
        rutaIlustracion = 'assets/imagenes/ilustracion_confirmadas_vacio.png';
        claveIlustracion = const Key('ilustracionConfirmadasVacio');
        tituloEstado = 'Sin sesiones confirmadas aún';
        descripcionEstado = 'Cuando aceptes una solicitud de tus pacientes, tus próximas sesiones aparecerán organizadas aquí.';
        break;
      case FiltroEstadoCitaProfesional.finalizadas:
        rutaIlustracion = 'assets/imagenes/ilustracion_confirmadas_vacio.png';
        claveIlustracion = const Key('ilustracionFinalizadasVacio');
        tituloEstado = 'Sin atenciones finalizadas';
        descripcionEstado = 'Cuando confirmes que una sesión se realizó, quedará registrada aquí para tu historial.';
        break;
      case FiltroEstadoCitaProfesional.rechazadas:
        rutaIlustracion = 'assets/imagenes/ilustracion_rechazadas_vacio.png';
        claveIlustracion = const Key('ilustracionRechazadasVacio');
        tituloEstado = 'Sin solicitudes rechazadas';
        descripcionEstado = 'Tu registro está despejado. Aquí se archivarán las solicitudes que decidas no aceptar.';
        break;
      case FiltroEstadoCitaProfesional.canceladas:
        rutaIlustracion = 'assets/imagenes/ilustracion_canceladas_vacio.png';
        claveIlustracion = const Key('ilustracionCanceladasVacio');
        tituloEstado = 'Sin citas canceladas';
        descripcionEstado =
            'No tienes reservas canceladas registradas en tu historial.';
        break;
    }

    return Container(
      key: const Key('estadoSinCitasProfesional'),
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorSuperficie,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: TemaPsicobloom.colorBorde),
      ),
      child: Column(
        children: [
          ExcludeSemantics(
            child: Image.asset(
              rutaIlustracion,
              key: claveIlustracion,
              height: 172,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Icon(
                Icons.spa_outlined,
                size: 64,
                color: TemaPsicobloom.colorPrincipal,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Semantics(
            header: true,
            child: Text(
              tituloEstado,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: TemaPsicobloom.colorTexto,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            descripcionEstado,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              color: TemaPsicobloom.colorTextoSecundario,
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
      colorFondoEstado = const Color(0xFFF1EEF7);
      colorTextoEstado = TemaPsicobloom.colorTextoSecundario;
      iconoEstado = Icons.event_busy_rounded;
      etiquetaVisibleEstado = 'Vencida';
    } else if (cita.esPendiente) {
      colorFondoEstado = TemaPsicobloom.colorFondoAdvertencia;
      colorTextoEstado = TemaPsicobloom.colorAdvertencia;
      iconoEstado = Icons.hourglass_top_rounded;
      etiquetaVisibleEstado = cita.etiquetaEstado;
    } else if (cita.esFinalizada) {
      colorFondoEstado = TemaPsicobloom.colorFondoExito;
      colorTextoEstado = TemaPsicobloom.colorExito;
      iconoEstado = Icons.task_alt_rounded;
      etiquetaVisibleEstado = cita.etiquetaEstado;
    } else if (cita.esConfirmada) {
      colorFondoEstado = TemaPsicobloom.colorMenta;
      colorTextoEstado = TemaPsicobloom.colorSecundario;
      iconoEstado = Icons.check_circle_outline_rounded;
      etiquetaVisibleEstado = cita.etiquetaEstado;
    } else {
      colorFondoEstado = TemaPsicobloom.colorFondoError;
      colorTextoEstado = TemaPsicobloom.colorError;
      iconoEstado = Icons.cancel_outlined;
      etiquetaVisibleEstado = cita.etiquetaEstado;
    }

    final bool permiteCancelarAun =
        (cita.esPendiente && puedeResponder) ||
        (cita.esConfirmada && !yaConcluyo && !estaEnCurso);
    final String etiquetaBotonGestion = cita.esCancelada
        ? 'Historial y devolución'
        : (permiteCancelarAun
              ? 'Cancelar o ver historial'
              : 'Ver historial de la reserva');

    return Container(
      key: Key('tarjetaCitaProfesional_${cita.idCita}'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: estaEnCurso
              ? TemaPsicobloom.colorSecundario.withValues(alpha: 0.5)
              : TemaPsicobloom.colorBorde,
          width: estaEnCurso ? 1.3 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: TemaPsicobloom.colorTexto.withValues(alpha: 0.03),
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
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: TemaPsicobloom.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(
                          Icons.medical_information_outlined,
                          size: 14,
                          color: TemaPsicobloom.colorTextoSecundario,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            cita.modalidadProfesional,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: TemaPsicobloom.colorTextoSecundario,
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
                            ? TemaPsicobloom.colorMenta
                            : TemaPsicobloom.colorFondo,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: estaEnCurso
                              ? TemaPsicobloom.colorSecundario.withValues(
                                  alpha: 0.35,
                                )
                              : TemaPsicobloom.colorBorde,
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
                                ? TemaPsicobloom.colorSecundario
                                : TemaPsicobloom.colorTextoSecundario,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            estaEnCurso ? 'En curso ahora' : 'Atendida',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: estaEnCurso
                                  ? TemaPsicobloom.colorSecundario
                                  : TemaPsicobloom.colorTextoSecundario,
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
              color: TemaPsicobloom.colorFondo,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: TemaPsicobloom.colorBorde.withValues(alpha: 0.7),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.event_outlined,
                      size: 16,
                      color: TemaPsicobloom.colorPrincipal,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        cita.fechaLegible,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: TemaPsicobloom.colorTexto,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.schedule_outlined,
                      size: 16,
                      color: TemaPsicobloom.colorPrincipal,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${cita.horaInicioNormalizada} - ${cita.horaFinNormalizada} (${cita.duracionMinutos} min)',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: TemaPsicobloom.colorPrincipalOscuro,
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
                color: const Color(0xFFF5F3FA),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: TemaPsicobloom.colorBorde.withValues(alpha: 0.7),
                ),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.history_toggle_off_rounded,
                    size: 16,
                    color: TemaPsicobloom.colorTextoSecundario,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Solicitud expirada · La fecha programada ya pasó sin confirmarse.',
                      style: TextStyle(
                        fontSize: 12,
                        color: TemaPsicobloom.colorTextoSecundario,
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
                color: TemaPsicobloom.colorFondoAdvertencia,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'No se pudo comprobar si esta solicitud requiere adelanto.',
                      style: TextStyle(
                        fontSize: 12,
                        color: TemaPsicobloom.colorAdvertencia,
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
                  backgroundColor: TemaPsicobloom.colorExito,
                  foregroundColor: Colors.white,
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
                      foregroundColor: TemaPsicobloom.colorError,
                      side: const BorderSide(color: TemaPsicobloom.colorError),
                      minimumSize: const Size(44, 48),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Rechazar'),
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
                      backgroundColor: TemaPsicobloom.colorSecundario,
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
                    label: const Text('Aceptar'),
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
                  foregroundColor: TemaPsicobloom.colorTextoSecundario,
                  backgroundColor: TemaPsicobloom.colorLavanda.withValues(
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
                    side: const BorderSide(color: TemaPsicobloom.colorBorde),
                  ),
                ),
                icon: const Icon(Icons.visibility_off_outlined, size: 15),
                label: const Text(
                  'Ocultar de mi lista',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ),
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
            ? TemaPsicobloom.colorFondoAdvertencia
            : TemaPsicobloom.colorLavanda.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: adelanto.revisionDemorada
              ? TemaPsicobloom.colorAdvertencia.withValues(alpha: 0.5)
              : TemaPsicobloom.colorPrincipal.withValues(alpha: 0.35),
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
                    ? TemaPsicobloom.colorAdvertencia
                    : TemaPsicobloom.colorPrincipal,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Adelanto ${adelanto.textoMontoAdelanto} • ${adelanto.etiquetaEstado}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: adelanto.revisionDemorada
                        ? TemaPsicobloom.colorAdvertencia
                        : TemaPsicobloom.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          if (adelanto.revisionDemorada) ...[
            const SizedBox(height: 4),
            const Text(
              'Han pasado más de 12 horas desde el envío del comprobante. Revisa y verifica el ingreso.',
              style: TextStyle(
                fontSize: 12,
                color: TemaPsicobloom.colorAdvertencia,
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
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: TemaPsicobloom.colorPrincipalOscuro,
          ),
        ),
      );
    }

    return Container(
      key: Key('avatarPacienteCita_${cita.idCita}'),
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorLavanda,
        shape: BoxShape.circle,
        border: Border.all(
          color: TemaPsicobloom.colorPrincipal.withValues(alpha: 0.3),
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
        ? 'Aplicar filtros ($cantidadActiva)'
        : 'Aplicar filtros';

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
                  color: TemaPsicobloom.colorBorde,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Filtrar solicitudes',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: TemaPsicobloom.colorTexto,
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
                    foregroundColor: TemaPsicobloom.colorPrincipal,
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  icon: const Icon(Icons.clear_all_rounded, size: 18),
                  label: const Text(
                    'Limpiar todo',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'Modalidad',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: TemaPsicobloom.colorTexto,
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
                  etiqueta: opcion,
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
            const Text(
              'Rango de fecha',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: TemaPsicobloom.colorTexto,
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
            const Text(
              'Duración',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: TemaPsicobloom.colorTexto,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ChipSeleccionModal(
                  key: const Key('opcionModalDuracion_todas'),
                  etiqueta: 'Todas',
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
                  backgroundColor: TemaPsicobloom.colorPrincipalOscuro,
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
        ? TemaPsicobloom.colorPrincipalOscuro
        : estiloBaseSeleccionado
        ? TemaPsicobloom.colorLavanda
        : TemaPsicobloom.colorSuperficie;

    final Color colorTexto = estiloPrimarioOscuro
        ? Colors.white
        : estiloBaseSeleccionado
        ? TemaPsicobloom.colorPrincipalOscuro
        : TemaPsicobloom.colorTexto;

    final Color colorBorde = estiloPrimarioOscuro
        ? TemaPsicobloom.colorPrincipalOscuro
        : estiloBaseSeleccionado
        ? TemaPsicobloom.colorPrincipal.withValues(alpha: 0.45)
        : TemaPsicobloom.colorBorde;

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
