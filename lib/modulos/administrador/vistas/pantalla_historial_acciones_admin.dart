import 'package:flutter/material.dart';

import 'package:boom/modulos/administrador/controladores/controlador_administracion.dart';
import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Pantalla completa para consultar y filtrar el historial general de
/// acciones administrativas registradas en el servidor.
class PantallaHistorialAccionesAdmin extends StatefulWidget {
  const PantallaHistorialAccionesAdmin({
    super.key,
    required this.controlador,
    this.debeCargar = true,
  });

  final ControladorAdministracion controlador;
  final bool debeCargar;

  @override
  State<PantallaHistorialAccionesAdmin> createState() =>
      _PantallaHistorialAccionesAdminState();
}

class _PantallaHistorialAccionesAdminState
    extends State<PantallaHistorialAccionesAdmin> {
  late final TextEditingController _controladorBusqueda;

  @override
  void initState() {
    super.initState();
    _controladorBusqueda = TextEditingController(
      text: widget.controlador.busquedaHistorial,
    );
    widget.controlador.addListener(_alCambiarControlador);
    if (widget.debeCargar) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.controlador.cargarHistorialAcciones(reiniciar: true);
      });
    }
  }

  void _alCambiarControlador() {
    if (!mounted) return;
    if (_controladorBusqueda.text != widget.controlador.busquedaHistorial &&
        widget.controlador.busquedaHistorial.isEmpty) {
      _controladorBusqueda.clear();
    }
    setState(() {});
  }

  @override
  void dispose() {
    widget.controlador.removeListener(_alCambiarControlador);
    _controladorBusqueda.dispose();
    super.dispose();
  }

  Future<void> _seleccionarPeriodo(PeriodoHistorialAdmin periodo) async {
    if (periodo == PeriodoHistorialAdmin.personalizado) {
      final ahoraEc = DateTime.now().toUtc().subtract(const Duration(hours: 5));
      final hoyEc = DateTime(ahoraEc.year, ahoraEc.month, ahoraEc.day);
      final rango = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2024, 1, 1),
        lastDate: hoyEc,
        initialDateRange:
            widget.controlador.rangoInicioHistorial != null &&
                widget.controlador.rangoFinHistorial != null
            ? DateTimeRange(
                start: widget.controlador.rangoInicioHistorial!,
                end: widget.controlador.rangoFinHistorial!,
              )
            : DateTimeRange(
                start: hoyEc.subtract(const Duration(days: 6)),
                end: hoyEc,
              ),
      );
      if (rango == null || !mounted) return;
      await widget.controlador.cambiarPeriodoHistorial(
        PeriodoHistorialAdmin.personalizado,
        inicioPersonalizado: rango.start,
        finPersonalizado: rango.end,
      );
      return;
    }
    await widget.controlador.cambiarPeriodoHistorial(periodo);
  }

  String _etiquetaPeriodo(BuildContext context, PeriodoHistorialAdmin periodo) {
    switch (periodo) {
      case PeriodoHistorialAdmin.hoy:
        return context.tr('Hoy', 'Today');
      case PeriodoHistorialAdmin.ultimos7Dias:
        return context.tr('Últimos 7 días', 'Last 7 days');
      case PeriodoHistorialAdmin.ultimos30Dias:
        return context.tr('Últimos 30 días', 'Last 30 days');
      case PeriodoHistorialAdmin.todasLasFechas:
        return context.tr('Todas las fechas', 'All dates');
      case PeriodoHistorialAdmin.personalizado:
        final inicio = widget.controlador.rangoInicioHistorial;
        final fin = widget.controlador.rangoFinHistorial;
        if (inicio != null && fin != null) {
          return '${_formatearFechaCorta(inicio)} – ${_formatearFechaCorta(fin)}';
        }
        return context.tr('Rango personalizado', 'Custom range');
    }
  }

  String _etiquetaCategoria(
    BuildContext context,
    CategoriaHistorialAdmin categoria,
  ) {
    switch (categoria) {
      case CategoriaHistorialAdmin.todas:
        return context.tr('Todas', 'All');
      case CategoriaHistorialAdmin.profesionales:
        return context.tr('Profesionales', 'Professionals');
      case CategoriaHistorialAdmin.pacientes:
        return context.tr('Pacientes', 'Patients');
      case CategoriaHistorialAdmin.administradores:
        return context.tr('Administradores', 'Administrators');
      case CategoriaHistorialAdmin.demostracion:
        return context.tr('Acciones automáticas', 'Automatic actions');
    }
  }

  static DateTime _aEcuador(DateTime fechaUtc) =>
      fechaUtc.toUtc().subtract(const Duration(hours: 5));

  static String _formatearFechaCorta(DateTime fecha) {
    final d = fecha.day.toString().padLeft(2, '0');
    final m = fecha.month.toString().padLeft(2, '0');
    return '$d/$m/${fecha.year}';
  }

  static String _formatearHoraEcuador(DateTime? fecha) {
    if (fecha == null) return '—';
    final ec = _aEcuador(fecha);
    final h = ec.hour.toString().padLeft(2, '0');
    final m = ec.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  static String _etiquetaGrupoFecha(BuildContext context, DateTime? fecha) {
    if (fecha == null) {
      return context.tr('Fecha no registrada', 'Unrecorded date');
    }
    final ec = _aEcuador(fecha);
    final ahoraEc = _aEcuador(DateTime.now().toUtc());
    final soloDiaEvento = DateTime.utc(ec.year, ec.month, ec.day);
    final soloDiaHoy = DateTime.utc(ahoraEc.year, ahoraEc.month, ahoraEc.day);
    final diferencia = soloDiaHoy.difference(soloDiaEvento).inDays;
    if (diferencia == 0) {
      return context.tr('Hoy', 'Today');
    }
    if (diferencia == 1) {
      return context.tr('Ayer', 'Yesterday');
    }
    return _formatearFechaCorta(ec);
  }

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final acciones = widget.controlador.accionesHistorial;
    final cargando = widget.controlador.cargandoHistorial;
    final cargandoMas = widget.controlador.cargandoMasHistorial;
    final error = widget.controlador.errorHistorial;
    final hayMas = widget.controlador.hayMasHistorial;

    return Scaffold(
      key: const Key('pantallaHistorialAccionesAdmin'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        title: Text(
          context.tr(
            'Historial de acciones administrativas',
            'Administrative action history',
          ),
        ),
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _construirPanelFiltros(context, paleta),
              Expanded(
                child: _construirContenidoLista(
                  context,
                  paleta: paleta,
                  acciones: acciones,
                  cargando: cargando,
                  cargandoMas: cargandoMas,
                  error: error,
                  hayMas: hayMas,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirPanelFiltros(BuildContext context, PaletaPsicobloom paleta) {
    final periodoActual = widget.controlador.periodoHistorial;
    final categoriaActual = widget.controlador.categoriaHistorial;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        border: Border(bottom: BorderSide(color: paleta.colorBorde)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('campoBusquedaHistorialAdmin'),
            controller: _controladorBusqueda,
            onChanged: widget.controlador.actualizarBusquedaHistorial,
            decoration: InputDecoration(
              hintText: context.tr(
                'Buscar por nombre o correo de la cuenta afectada',
                'Search by affected account name or email',
              ),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _controladorBusqueda.text.isNotEmpty
                  ? IconButton(
                      key: const Key('botonLimpiarBusquedaHistorial'),
                      tooltip: context.tr('Limpiar búsqueda', 'Clear search'),
                      onPressed: () {
                        _controladorBusqueda.clear();
                        widget.controlador.actualizarBusquedaHistorial(
                          '',
                          debounce: Duration.zero,
                        );
                      },
                      icon: const Icon(Icons.close_rounded),
                    )
                  : null,
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PopupMenuButton<PeriodoHistorialAdmin>(
                key: const Key('selectorPeriodoHistorialAdmin'),
                initialValue: periodoActual,
                onSelected: _seleccionarPeriodo,
                itemBuilder: (_) => PeriodoHistorialAdmin.values
                    .map(
                      (p) => PopupMenuItem<PeriodoHistorialAdmin>(
                        key: Key('opcionPeriodo_${p.name}'),
                        value: p,
                        child: Text(_etiquetaPeriodo(context, p)),
                      ),
                    )
                    .toList(),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: paleta.colorLavanda.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: paleta.colorBorde),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        size: 16,
                        color: paleta.colorPrincipalOscuro,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          _etiquetaPeriodo(context, periodoActual),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: paleta.colorPrincipalOscuro,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.arrow_drop_down_rounded,
                        size: 18,
                        color: paleta.colorPrincipalOscuro,
                      ),
                    ],
                  ),
                ),
              ),
              TextButton.icon(
                key: const Key('botonLimpiarFiltrosHistorialAdmin'),
                onPressed:
                    widget.controlador.tieneFiltrosHistorialPersonalizados
                    ? () {
                        _controladorBusqueda.clear();
                        widget.controlador.limpiarFiltrosHistorial();
                      }
                    : null,
                icon: const Icon(Icons.filter_alt_off_outlined, size: 17),
                label: Text(context.tr('Limpiar filtros', 'Clear filters')),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: CategoriaHistorialAdmin.values.map((categoria) {
                final seleccionada = categoriaActual == categoria;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: Key('chipCategoriaHistorial_${categoria.name}'),
                    label: Text(_etiquetaCategoria(context, categoria)),
                    selected: seleccionada,
                    selectedColor: paleta.colorPrincipal,
                    backgroundColor: paleta.colorFondo,
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: seleccionada
                          ? paleta.colorSobrePrincipal
                          : paleta.colorTexto,
                    ),
                    onSelected: (activo) {
                      if (activo && !seleccionada) {
                        widget.controlador.cambiarCategoriaHistorial(categoria);
                      }
                    },
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirContenidoLista(
    BuildContext context, {
    required PaletaPsicobloom paleta,
    required List<RegistroEstadoCuentaAdmin> acciones,
    required bool cargando,
    required bool cargandoMas,
    required String? error,
    required bool hayMas,
  }) {
    if (cargando && acciones.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: CircularProgressIndicator(color: paleta.colorPrincipal),
        ),
      );
    }

    if (error != null && acciones.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 42,
                color: paleta.colorError,
              ),
              const SizedBox(height: 10),
              Text(
                error,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: paleta.colorError,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                key: const Key('botonReintentarHistorialAdmin'),
                onPressed: () =>
                    widget.controlador.cargarHistorialAcciones(reiniciar: true),
                icon: const Icon(Icons.refresh_rounded),
                label: Text(context.tr('Reintentar', 'Retry')),
              ),
            ],
          ),
        ),
      );
    }

    if (acciones.isEmpty) {
      final conFiltros = widget.controlador.tieneFiltrosHistorialPersonalizados;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                conFiltros ? Icons.search_off_rounded : Icons.history_rounded,
                size: 44,
                color: paleta.colorTextoSecundario,
              ),
              const SizedBox(height: 10),
              Text(
                conFiltros
                    ? context.tr(
                        'No encontramos acciones con esos filtros.',
                        'No actions matched those filters.',
                      )
                    : context.tr(
                        'Aún no hay acciones administrativas registradas en este periodo.',
                        'There are no administrative actions recorded in this period yet.',
                      ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: paleta.colorTextoSecundario,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final elementosLista = <Widget>[];

    String? grupoActual;
    for (final accion in acciones) {
      final grupo = _etiquetaGrupoFecha(context, accion.fechaEvento);
      if (grupo != grupoActual) {
        grupoActual = grupo;
        elementosLista.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
            child: Text(
              grupo,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: paleta.colorPrincipalOscuro,
              ),
            ),
          ),
        );
      }
      elementosLista.add(
        _TarjetaAccionHistorial(
          accion: accion,
          paleta: paleta,
          horaTexto: _formatearHoraEcuador(accion.fechaEvento),
          alAbrirDetalle: () {
            Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => _PantallaDetalleAccionAdmin(
                  accion: accion,
                  fechaCompleta: accion.fechaEvento == null
                      ? context.tr('No registrada', 'Not recorded')
                      : '${_formatearFechaCorta(_aEcuador(accion.fechaEvento!))} · ${_formatearHoraEcuador(accion.fechaEvento)}',
                ),
              ),
            );
          },
        ),
      );
    }

    if (error != null) {
      elementosLista.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  error,
                  style: TextStyle(color: paleta.colorError, fontSize: 12.5),
                ),
              ),
              TextButton(
                onPressed: () => widget.controlador.cargarHistorialAcciones(
                  reiniciar: false,
                ),
                child: Text(context.tr('Reintentar', 'Retry')),
              ),
            ],
          ),
        ),
      );
    }

    if (hayMas) {
      elementosLista.add(
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 16),
          child: OutlinedButton.icon(
            key: const Key('botonCargarMasHistorialAdmin'),
            onPressed: cargandoMas
                ? null
                : () => widget.controlador.cargarHistorialAcciones(
                    reiniciar: false,
                  ),
            icon: cargandoMas
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: paleta.colorPrincipal,
                    ),
                  )
                : const Icon(Icons.expand_more_rounded),
            label: Text(context.tr('Cargar más', 'Load more')),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
          child: Text(
            acciones.length == 1
                ? context.tr('Mostrando 1 acción', 'Showing 1 action')
                : context.tr(
                    'Mostrando ${acciones.length} acciones',
                    'Showing ${acciones.length} actions',
                  ),
            key: const Key('textoConteoAccionesHistorial'),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: paleta.colorTextoSecundario,
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
            children: elementosLista,
          ),
        ),
      ],
    );
  }
}

({Color color, IconData icono}) _estiloVisualAccion(
  String accion,
  PaletaPsicobloom paleta,
) {
  final lower = accion.trim().toLowerCase();
  if (lower.contains('deshabilit') ||
      lower.contains('desactiv') ||
      lower.contains('rechaz')) {
    return (color: paleta.colorError, icono: Icons.block_rounded);
  }
  if (lower.contains('aprob') ||
      lower.contains('reactiv') ||
      (lower.contains('activ') && !lower.contains('desactiv'))) {
    return (
      color: paleta.colorExito,
      icono: Icons.check_circle_outline_rounded,
    );
  }
  if (lower.contains('administrador')) {
    return (
      color: paleta.colorPrincipal,
      icono: Icons.admin_panel_settings_outlined,
    );
  }
  return (color: paleta.colorPrincipal, icono: Icons.edit_outlined);
}

class _TarjetaAccionHistorial extends StatelessWidget {
  const _TarjetaAccionHistorial({
    required this.accion,
    required this.paleta,
    required this.horaTexto,
    required this.alAbrirDetalle,
  });

  final RegistroEstadoCuentaAdmin accion;
  final PaletaPsicobloom paleta;
  final String horaTexto;
  final VoidCallback alAbrirDetalle;

  @override
  Widget build(BuildContext context) {
    final estilo = _estiloVisualAccion(accion.accion, paleta);
    return Card(
      key: Key('tarjetaHistorialAccion_${accion.idAuditoria}'),
      margin: const EdgeInsets.only(bottom: 8),
      color: paleta.colorSuperficie,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: paleta.colorBorde),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alAbrirDetalle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: estilo.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(estilo.icono, color: estilo.color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      accion.accion,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: estilo.color,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      accion.nombreUsuarioAfectado,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: paleta.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${accion.nombreAdministrador} · $horaTexto',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: paleta.colorTextoSecundario,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                color: paleta.colorTextoSecundario,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PantallaDetalleAccionAdmin extends StatelessWidget {
  const _PantallaDetalleAccionAdmin({
    required this.accion,
    required this.fechaCompleta,
  });

  final RegistroEstadoCuentaAdmin accion;
  final String fechaCompleta;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final estilo = _estiloVisualAccion(accion.accion, paleta);

    return Scaffold(
      key: const Key('pantallaDetalleAccionAdmin'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        title: Text(context.tr('Detalle de acción', 'Action detail')),
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: paleta.colorSuperficie,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: paleta.colorBorde),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: estilo.color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            estilo.icono,
                            color: estilo.color,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            accion.accion,
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: estilo.color,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _FilaDetalleAccion(
                      etiqueta: context.tr('Fecha', 'Date'),
                      valor: fechaCompleta,
                      paleta: paleta,
                    ),
                    _FilaDetalleAccion(
                      etiqueta: context.tr('Entidad', 'Entity'),
                      valor: accion.entidad.isNotEmpty
                          ? accion.entidad
                          : context.tr('No registrada', 'Not recorded'),
                      paleta: paleta,
                    ),
                    _FilaDetalleAccion(
                      etiqueta: context.tr(
                        'Cuenta afectada',
                        'Affected account',
                      ),
                      valor: accion.correoUsuarioAfectado.isNotEmpty
                          ? '${accion.nombreUsuarioAfectado} (${accion.correoUsuarioAfectado})'
                          : accion.nombreUsuarioAfectado,
                      paleta: paleta,
                    ),
                    _FilaDetalleAccion(
                      etiqueta: context.tr(
                        'Administrador responsable',
                        'Responsible administrator',
                      ),
                      valor: accion.nombreAdministrador,
                      paleta: paleta,
                    ),
                    _FilaDetalleAccion(
                      etiqueta: context.tr('Motivo', 'Reason'),
                      valor: accion.motivo.isNotEmpty
                          ? accion.motivo
                          : context.tr('No registrado', 'Not recorded'),
                      paleta: paleta,
                    ),
                    _FilaDetalleAccion(
                      etiqueta: context.tr('Detalle', 'Detail'),
                      valor: accion.detalle.isNotEmpty
                          ? accion.detalle
                          : context.tr('No registrado', 'Not recorded'),
                      paleta: paleta,
                      esUltimo: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilaDetalleAccion extends StatelessWidget {
  const _FilaDetalleAccion({
    required this.etiqueta,
    required this.valor,
    required this.paleta,
    this.esUltimo = false,
  });

  final String etiqueta;
  final String valor;
  final PaletaPsicobloom paleta;
  final bool esUltimo;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: esUltimo ? 0 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            etiqueta,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: paleta.colorTextoSecundario,
            ),
          ),
          const SizedBox(height: 2),
          Text(valor, style: TextStyle(fontSize: 14, color: paleta.colorTexto)),
        ],
      ),
    );
  }
}
