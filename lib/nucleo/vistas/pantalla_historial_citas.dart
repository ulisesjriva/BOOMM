import 'package:flutter/material.dart';

import 'package:boom/modelos/adelanto_cita.dart';
import 'package:boom/modulos/paciente/modelos/cita_paciente.dart';
import 'package:boom/modulos/profesional/modelos/cita_profesional.dart';
import 'package:boom/modulos/profesional/modelos/horario_disponibilidad.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Categorias de filtro para el historial cronologico de citas en ambos roles.
enum FiltroHistorialCitas {
  todas('Todas', Icons.list_alt_rounded),
  finalizadas('Finalizadas', Icons.task_alt_rounded),
  proximas('Confirmadas', Icons.event_available_rounded),
  pendientes('Pendientes', Icons.schedule_rounded),
  canceladas('Canceladas', Icons.cancel_outlined),
  rechazadas('Rechazadas', Icons.highlight_off_rounded);

  const FiltroHistorialCitas(this.etiqueta, this.icono);

  final String etiqueta;
  final IconData icono;

  String etiquetaLocalizada(BuildContext context) {
    if (!context.esIngles) return etiqueta;
    switch (this) {
      case FiltroHistorialCitas.todas:
        return 'All';
      case FiltroHistorialCitas.finalizadas:
        return 'Completed';
      case FiltroHistorialCitas.proximas:
        return 'Confirmed';
      case FiltroHistorialCitas.pendientes:
        return 'Pending';
      case FiltroHistorialCitas.canceladas:
        return 'Cancelled';
      case FiltroHistorialCitas.rechazadas:
        return 'Declined';
    }
  }
}

/// Elemento unificado para representar una cita en el historial cronologico,
/// tanto para el rol paciente como para el rol profesional.
class ElementoHistorialCita {
  const ElementoHistorialCita({
    required this.idCita,
    required this.tituloPersona,
    required this.subtituloDetalle,
    required this.modalidad,
    required this.fecha,
    required this.rangoHorario,
    required this.estadoCrudo,
    required this.etiquetaEstado,
    required this.haFinalizado,
    this.montoTexto,
    this.etiquetaAdelanto,
  });

  final String idCita;
  final String tituloPersona;
  final String subtituloDetalle;
  final String modalidad;
  final DateTime fecha;
  final String rangoHorario;
  final String estadoCrudo;
  final String etiquetaEstado;
  final bool haFinalizado;
  final String? montoTexto;
  final String? etiquetaAdelanto;

  String get fechaIso => HorarioDisponibilidad.formatearFechaIso(fecha);

  FiltroHistorialCitas get categoria {
    final limpio = estadoCrudo.trim().toLowerCase();
    if (limpio == 'cancelada') return FiltroHistorialCitas.canceladas;
    if (limpio == 'rechazada') return FiltroHistorialCitas.rechazadas;
    if (limpio == 'confirmada') {
      return haFinalizado
          ? FiltroHistorialCitas.finalizadas
          : FiltroHistorialCitas.proximas;
    }
    if (limpio == 'pendiente') {
      return haFinalizado
          ? FiltroHistorialCitas.finalizadas
          : FiltroHistorialCitas.pendientes;
    }
    return FiltroHistorialCitas.finalizadas;
  }

  factory ElementoHistorialCita.desdeCitaPaciente(
    CitaPaciente cita, {
    DateTime? referenciaUtc,
    ResumenAdelantoCita? adelanto,
  }) {
    final finalizada = cita.haFinalizadoEnEcuador(referenciaUtc: referenciaUtc);
    final estadoVisible = cita.esConfirmada && finalizada
        ? TraduccionesPsicobloom.tr('Realizada', 'Completed')
        : cita.etiquetaEstadoEnEcuador(referenciaUtc: referenciaUtc);
    final modalidadVisible = TraduccionesPsicobloom.etiquetaModalidad(
      cita.modalidadProfesional,
    );
    return ElementoHistorialCita(
      idCita: cita.idCita,
      tituloPersona: cita.nombreProfesional,
      subtituloDetalle: cita.especialidadProfesional.trim().isNotEmpty
          ? '${cita.especialidadProfesional} · $modalidadVisible'
          : modalidadVisible,
      modalidad: cita.modalidadProfesional,
      fecha: cita.fecha,
      rangoHorario: cita.rangoHorarioTexto,
      estadoCrudo: cita.estado,
      etiquetaEstado: estadoVisible,
      haFinalizado: finalizada,
      montoTexto: adelanto?.textoPrecioConsulta,
      etiquetaAdelanto: adelanto != null
          ? etiquetaVisibleEstadoAdelanto(
              adelanto.estadoAdelanto,
              revisionDemorada: adelanto.revisionDemorada,
            )
          : null,
    );
  }

  factory ElementoHistorialCita.desdeCitaProfesional(
    CitaProfesional cita, {
    DateTime? referenciaUtc,
    ResumenAdelantoCita? adelanto,
  }) {
    final finalizada = !cita.esFuturoEnEcuador(referenciaUtc: referenciaUtc);
    final estadoVisible = cita.esConfirmada && finalizada
        ? TraduccionesPsicobloom.tr('Realizada', 'Completed')
        : cita.etiquetaEstado;
    final modalidadVisible = TraduccionesPsicobloom.etiquetaModalidad(
      cita.modalidadProfesional,
    );
    return ElementoHistorialCita(
      idCita: cita.idCita,
      tituloPersona: cita.nombrePaciente,
      subtituloDetalle: TraduccionesPsicobloom.tr(
        'Sesión ${cita.modalidadProfesional.toLowerCase()}',
        '$modalidadVisible session',
      ),
      modalidad: cita.modalidadProfesional,
      fecha: cita.fecha,
      rangoHorario: cita.rangoHorarioTexto,
      estadoCrudo: cita.estado,
      etiquetaEstado: estadoVisible,
      haFinalizado: finalizada,
      montoTexto: adelanto?.textoPrecioConsulta,
      etiquetaAdelanto: adelanto != null
          ? etiquetaVisibleEstadoAdelanto(
              adelanto.estadoAdelanto,
              revisionDemorada: adelanto.revisionDemorada,
            )
          : null,
    );
  }
}

/// Pantalla dedicada de Historial de citas (inspirada en listados cronologicos
/// limpios con filtros por chips, tarjetas agrupadas por fecha y resumen).
class PantallaHistorialCitas extends StatefulWidget {
  const PantallaHistorialCitas({
    super.key,
    required this.elementos,
    required this.esProfesional,
    this.filtroInicial = FiltroHistorialCitas.todas,
    this.alRecargar,
    this.alSeleccionarElemento,
  });

  final List<ElementoHistorialCita> elementos;
  final bool esProfesional;
  final FiltroHistorialCitas filtroInicial;
  final Future<List<ElementoHistorialCita>> Function()? alRecargar;
  final ValueChanged<ElementoHistorialCita>? alSeleccionarElemento;

  @override
  State<PantallaHistorialCitas> createState() => _PantallaHistorialCitasState();
}

class _PantallaHistorialCitasState extends State<PantallaHistorialCitas> {
  late List<ElementoHistorialCita> _elementos;
  late FiltroHistorialCitas _filtroEstado;
  String _filtroModalidad = 'Todas';
  bool _estaRecargando = false;

  static const List<String> _modalidades = <String>[
    'Todas',
    'Presencial',
    'Virtual',
    'Híbrida',
  ];

  @override
  void initState() {
    super.initState();
    _elementos = _ordenarDescendente(widget.elementos);
    _filtroEstado = widget.filtroInicial;
  }

  List<ElementoHistorialCita> _ordenarDescendente(
    List<ElementoHistorialCita> lista,
  ) {
    final copia = List<ElementoHistorialCita>.from(lista);
    copia.sort((a, b) {
      final cmpFecha = b.fechaIso.compareTo(a.fechaIso);
      if (cmpFecha != 0) return cmpFecha;
      return b.rangoHorario.compareTo(a.rangoHorario);
    });
    return copia;
  }

  Future<void> _recargar() async {
    if (widget.alRecargar == null || _estaRecargando) return;
    setState(() => _estaRecargando = true);
    try {
      final nuevos = await widget.alRecargar!();
      if (mounted) {
        setState(() => _elementos = _ordenarDescendente(nuevos));
      }
    } finally {
      if (mounted) {
        setState(() => _estaRecargando = false);
      }
    }
  }

  List<ElementoHistorialCita> get _filtrados {
    return _elementos
        .where((item) {
          final coincideEstado =
              _filtroEstado == FiltroHistorialCitas.todas ||
              item.categoria == _filtroEstado;
          if (!coincideEstado) return false;
          if (_filtroModalidad == 'Todas') return true;
          final modItem = item.modalidad.trim().toLowerCase();
          final modFiltro = _filtroModalidad.toLowerCase();
          if (modFiltro == 'híbrida') {
            return modItem.contains('híbrid') || modItem.contains('hibrid');
          }
          return modItem == modFiltro;
        })
        .toList(growable: false);
  }

  int _contarPorEstado(FiltroHistorialCitas filtro) {
    if (filtro == FiltroHistorialCitas.todas) return _elementos.length;
    return _elementos.where((e) => e.categoria == filtro).length;
  }

  String _formatearEncabezadoFecha(DateTime fecha) {
    return TraduccionesPsicobloom.formatearFechaCortaConAnio(
      fecha,
      enIngles: context.esIngles,
    );
  }

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final visibles = _filtrados;
    final grupos = <String, List<ElementoHistorialCita>>{};
    for (final item in visibles) {
      grupos
          .putIfAbsent(item.fechaIso, () => <ElementoHistorialCita>[])
          .add(item);
    }

    return Scaffold(
      key: const Key('pantallaHistorialCitas'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        title: Text(context.tr('Historial de citas', 'Appointment history')),
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _construirBarraFiltrosEstado(paleta),
              _construirBarraModalidad(paleta),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _recargar,
                  color: paleta.colorPrincipal,
                  child: visibles.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(24),
                          children: [_construirEstadoVacio(paleta)],
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                          itemCount: grupos.length,
                          itemBuilder: (context, index) {
                            final claveFecha = grupos.keys.elementAt(index);
                            final citasDia = grupos[claveFecha]!;
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: 12,
                                    bottom: 8,
                                    left: 2,
                                  ),
                                  child: Text(
                                    _formatearEncabezadoFecha(
                                      citasDia.first.fecha,
                                    ),
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: paleta.colorPrincipalOscuro,
                                    ),
                                  ),
                                ),
                                ...citasDia.map(
                                  (item) => Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: _construirTarjetaHistorial(
                                      paleta,
                                      item,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirBarraFiltrosEstado(PaletaPsicobloom paleta) {
    return SizedBox(
      height: 52,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        child: Row(
          children: [
            for (var i = 0; i < FiltroHistorialCitas.values.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Builder(
                builder: (_) {
                  final filtro = FiltroHistorialCitas.values[i];
                  final seleccionado = _filtroEstado == filtro;
                  final conteo = _contarPorEstado(filtro);
                  return ChoiceChip(
                    key: Key('chipFiltroHistorial_${filtro.name}'),
                    selected: seleccionado,
                    showCheckmark: false,
                    avatar: Icon(
                      filtro.icono,
                      size: 16,
                      color: seleccionado
                          ? paleta.colorSobrePrincipal
                          : paleta.colorPrincipalOscuro,
                    ),
                    label: Text(
                      '${filtro.etiquetaLocalizada(context)} ($conteo)',
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: seleccionado
                          ? paleta.colorSobrePrincipal
                          : paleta.colorTexto,
                    ),
                    selectedColor: paleta.colorPrincipal,
                    backgroundColor: paleta.colorSuperficie,
                    side: BorderSide(
                      color: seleccionado
                          ? paleta.colorPrincipal
                          : paleta.colorBorde,
                    ),
                    onSelected: (_) => setState(() => _filtroEstado = filtro),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _construirBarraModalidad(PaletaPsicobloom paleta) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        itemCount: _modalidades.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final modalidad = _modalidades[index];
          final activa = _filtroModalidad == modalidad;
          return FilterChip(
            key: Key('chipModalidadHistorial_$modalidad'),
            selected: activa,
            showCheckmark: false,
            label: Text(TraduccionesPsicobloom.etiquetaModalidad(modalidad)),
            labelStyle: TextStyle(
              fontSize: 12,
              fontWeight: activa ? FontWeight.w700 : FontWeight.w500,
              color: activa
                  ? paleta.colorSecundario
                  : paleta.colorTextoSecundario,
            ),
            selectedColor: paleta.colorMenta,
            backgroundColor: paleta.colorSuperficie,
            side: BorderSide(
              color: activa
                  ? paleta.colorSecundario.withValues(alpha: 0.45)
                  : paleta.colorBorde,
            ),
            onSelected: (_) => setState(() => _filtroModalidad = modalidad),
          );
        },
      ),
    );
  }

  Widget _construirTarjetaHistorial(
    PaletaPsicobloom paleta,
    ElementoHistorialCita item,
  ) {
    final (colorEstado, fondoEstado, iconoEstado) = _estiloPorCategoria(
      paleta,
      item.categoria,
    );
    final esVirtual = item.modalidad.trim().toLowerCase() == 'virtual';

    return Material(
      color: paleta.colorSuperficie,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: Key('tarjetaHistorialCita_${item.idCita}'),
        borderRadius: BorderRadius.circular(18),
        onTap: widget.alSeleccionarElemento == null
            ? null
            : () => widget.alSeleccionarElemento!(item),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: paleta.colorBorde),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: esVirtual ? paleta.colorMenta : paleta.colorLavanda,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  esVirtual
                      ? Icons.videocam_outlined
                      : Icons.psychology_outlined,
                  color: esVirtual
                      ? paleta.colorSecundario
                      : paleta.colorPrincipalOscuro,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.tituloPersona,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: paleta.colorTexto,
                            ),
                          ),
                        ),
                        if (item.montoTexto != null) ...[
                          const SizedBox(width: 8),
                          Text(
                            item.montoTexto!,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: paleta.colorPrincipalOscuro,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.subtituloDetalle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.8,
                        color: paleta.colorTextoSecundario,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 14,
                          color: paleta.colorTextoSecundario,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          item.rangoHorario,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: paleta.colorTexto,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: fondoEstado,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(iconoEstado, size: 13, color: colorEstado),
                              const SizedBox(width: 4),
                              Text(
                                item.etiquetaEstado,
                                style: TextStyle(
                                  fontSize: 11.2,
                                  fontWeight: FontWeight.w700,
                                  color: colorEstado,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (item.etiquetaAdelanto != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        item.etiquetaAdelanto!,
                        style: TextStyle(
                          fontSize: 11.8,
                          fontWeight: FontWeight.w600,
                          color: paleta.colorInformacion,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  (Color, Color, IconData) _estiloPorCategoria(
    PaletaPsicobloom paleta,
    FiltroHistorialCitas categoria,
  ) {
    switch (categoria) {
      case FiltroHistorialCitas.finalizadas:
      case FiltroHistorialCitas.proximas:
        return (
          paleta.colorExito,
          paleta.colorFondoExito,
          Icons.check_circle_outline_rounded,
        );
      case FiltroHistorialCitas.pendientes:
        return (
          paleta.colorAdvertencia,
          paleta.colorFondoAdvertencia,
          Icons.schedule_rounded,
        );
      case FiltroHistorialCitas.canceladas:
      case FiltroHistorialCitas.rechazadas:
        return (
          paleta.colorError,
          paleta.colorFondoError,
          Icons.cancel_outlined,
        );
      case FiltroHistorialCitas.todas:
        return (
          paleta.colorInformacion,
          paleta.colorFondoInformacion,
          Icons.info_outline_rounded,
        );
    }
  }

  Widget _construirEstadoVacio(PaletaPsicobloom paleta) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: paleta.colorLavanda,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.history_rounded,
              color: paleta.colorPrincipal,
              size: 28,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            context.tr(
              'Sin registros en este filtro',
              'No records in this filter',
            ),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.esProfesional
                ? context.tr(
                    'Cuando recibas o completes sesiones con tus pacientes aparecerán agrupadas por fecha aquí.',
                    'When you receive or complete sessions with your patients, they will appear grouped by date here.',
                  )
                : context.tr(
                    'Tus citas realizadas, confirmadas, canceladas o rechazadas se mostrarán ordenadas por fecha aquí.',
                    'Your completed, confirmed, cancelled, or declined appointments will appear sorted by date here.',
                  ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.2,
              height: 1.4,
              color: paleta.colorTextoSecundario,
            ),
          ),
        ],
      ),
    );
  }
}
