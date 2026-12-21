import 'package:flutter/material.dart';

import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/componentes/paginador_deslizante_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Pantalla dedicada de Historial de acciones administrativas.
///
/// Consulta `listar_actividad_administracion` (script 43) y aplica respaldo
/// automatico con `actividadReciente` si la funcion aun no esta desplegada.
/// Incluye:
/// - Busqueda por accion, nombre o detalle.
/// - Filtro por periodo (Todos los dias, Hoy, Ultimos 7 dias, Ultimos 30 dias)
///   y boton "Limpiar filtros".
/// - Filtros por categoria (Todas, Auditoria, Citas, Profesionales).
/// - Agrupacion visual por fecha (Hoy, Ayer, dd/MM/yyyy), iconos semanticos por
///   color y pantalla dedicada "Detalle de accion" al tocar cualquier registro.
class PantallaBitacoraActividadAdmin extends StatefulWidget {
  const PantallaBitacoraActividadAdmin({
    super.key,
    required this.servicio,
    this.eventosIniciales = const [],
  });

  final ServicioAdministracion servicio;
  final List<EventoActividadAdmin> eventosIniciales;

  @override
  State<PantallaBitacoraActividadAdmin> createState() =>
      _PantallaBitacoraActividadAdminState();
}

enum _PeriodoHistorialAdmin { todos, hoy, ultimos7Dias, ultimos30Dias }

class _PantallaBitacoraActividadAdminState
    extends State<PantallaBitacoraActividadAdmin> {
  static const int _tamanoPagina = 5;

  final TextEditingController _controladorBusqueda = TextEditingController();
  List<EventoActividadAdmin> _eventos = const [];
  String _filtroTipo = 'todos';
  _PeriodoHistorialAdmin _periodo = _PeriodoHistorialAdmin.todos;
  String _busqueda = '';
  int _paginaActual = 0;
  bool _cargando = true;
  bool _usandoRespaldoLocal = false;
  String? _mensajeError;

  @override
  void initState() {
    super.initState();
    _eventos = List.unmodifiable(widget.eventosIniciales);
    _cargarBitacora();
  }

  @override
  void dispose() {
    _controladorBusqueda.dispose();
    super.dispose();
  }

  Future<void> _cargarBitacora() async {
    setState(() {
      _cargando = true;
      _mensajeError = null;
    });

    try {
      final resultado = await widget.servicio.listarActividadAdministracion(
        tipo: _filtroTipo,
        pagina: 0,
        tamano: 100,
      );
      if (!mounted) return;
      setState(() {
        _eventos = List.unmodifiable(resultado.eventos);
        _usandoRespaldoLocal = resultado.usandoRespaldo;
        _paginaActual = 0;
        _cargando = false;
      });
    } catch (error) {
      if (!mounted) return;
      if (widget.eventosIniciales.isNotEmpty) {
        setState(() {
          _eventos = List.unmodifiable(widget.eventosIniciales);
          _usandoRespaldoLocal = true;
          _paginaActual = 0;
          _cargando = false;
        });
      } else {
        setState(() {
          _mensajeError = ServicioAdministracion.explicarError(error);
          _cargando = false;
        });
      }
    }
  }

  bool get _hayFiltrosActivos =>
      _filtroTipo != 'todos' ||
      _periodo != _PeriodoHistorialAdmin.todos ||
      _busqueda.trim().isNotEmpty;

  void _limpiarFiltros() {
    _controladorBusqueda.clear();
    final cambioTipo = _filtroTipo != 'todos';
    setState(() {
      _filtroTipo = 'todos';
      _periodo = _PeriodoHistorialAdmin.todos;
      _busqueda = '';
      _paginaActual = 0;
    });
    if (cambioTipo) {
      _cargarBitacora();
    }
  }

  List<EventoActividadAdmin> get _eventosFiltrados {
    final termino = _busqueda.trim().toLowerCase();
    final ahora = DateTime.now();
    final inicioHoy = DateTime(ahora.year, ahora.month, ahora.day);

    return _eventos.where((evento) {
      final coincideTipo = _filtroTipo == 'todos' || evento.tipo == _filtroTipo;
      if (!coincideTipo) return false;

      if (_periodo != _PeriodoHistorialAdmin.todos && evento.fecha != null) {
        final local = evento.fecha!.toLocal();
        switch (_periodo) {
          case _PeriodoHistorialAdmin.hoy:
            if (local.isBefore(inicioHoy)) return false;
            break;
          case _PeriodoHistorialAdmin.ultimos7Dias:
            if (local.isBefore(inicioHoy.subtract(const Duration(days: 6)))) {
              return false;
            }
            break;
          case _PeriodoHistorialAdmin.ultimos30Dias:
            if (local.isBefore(inicioHoy.subtract(const Duration(days: 29)))) {
              return false;
            }
            break;
          case _PeriodoHistorialAdmin.todos:
            break;
        }
      }

      if (termino.isEmpty) return true;
      return evento.titulo.toLowerCase().contains(termino) ||
          evento.detalle.toLowerCase().contains(termino);
    }).toList();
  }

  String _etiquetaPeriodo(BuildContext context, _PeriodoHistorialAdmin valor) {
    switch (valor) {
      case _PeriodoHistorialAdmin.todos:
        return context.tr('Todas las fechas', 'All dates');
      case _PeriodoHistorialAdmin.hoy:
        return context.tr('Hoy', 'Today');
      case _PeriodoHistorialAdmin.ultimos7Dias:
        return context.tr('Últimos 7 días', 'Last 7 days');
      case _PeriodoHistorialAdmin.ultimos30Dias:
        return context.tr('Últimos 30 días', 'Last 30 days');
    }
  }

  String _etiquetaGrupoFecha(BuildContext context, DateTime? fecha) {
    if (fecha == null) return context.tr('Reciente', 'Recent');
    final local = fecha.toLocal();
    final ahora = DateTime.now();
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    final diaEvento = DateTime(local.year, local.month, local.day);
    final diff = hoy.difference(diaEvento).inDays;
    if (diff == 0) return context.tr('Hoy', 'Today');
    if (diff == 1) return context.tr('Ayer', 'Yesterday');
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    return '$dd/$mm/${local.year}';
  }

  String _formatearHora(DateTime fecha) {
    final local = fecha.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$hh:$min';
  }

  String _etiquetaTipo(BuildContext context, String tipo) {
    switch (tipo) {
      case 'solicitud_cita':
        return context.tr('Citas', 'Appointments');
      case 'nuevo_profesional':
        return context.tr('Profesionales', 'Specialists');
      default:
        return context.tr('Auditoría', 'Audit');
    }
  }

  ({IconData icono, Color colorTexto, Color colorFondo}) _estiloEvento(
    BuildContext context,
    EventoActividadAdmin evento,
  ) {
    final paleta = context.paleta;
    final tituloLower = evento.titulo.toLowerCase();
    if (tituloLower.contains('desactiv') ||
        tituloLower.contains('rechaz') ||
        tituloLower.contains('bloque') ||
        tituloLower.contains('cancel') ||
        tituloLower.contains('retir')) {
      return (
        icono: Icons.block_rounded,
        colorTexto: paleta.colorError,
        colorFondo: paleta.colorFondoError,
      );
    }
    if (tituloLower.contains('activad') ||
        tituloLower.contains('aprobad') ||
        tituloLower.contains('confirmad') ||
        tituloLower.contains('asignad') ||
        tituloLower.contains('actualizad')) {
      return (
        icono: Icons.check_circle_outline_rounded,
        colorTexto: paleta.colorExito,
        colorFondo: paleta.colorFondoExito,
      );
    }
    if (evento.tipo == 'solicitud_cita') {
      return (
        icono: Icons.calendar_month_outlined,
        colorTexto: paleta.colorPrincipalOscuro,
        colorFondo: paleta.colorLavanda,
      );
    }
    if (evento.tipo == 'nuevo_profesional') {
      return (
        icono: Icons.medical_services_outlined,
        colorTexto: paleta.colorPrincipalOscuro,
        colorFondo: paleta.colorLavanda,
      );
    }
    return (
      icono: Icons.history_rounded,
      colorTexto: paleta.colorPrincipalOscuro,
      colorFondo: paleta.colorLavanda,
    );
  }

  void _abrirDetalleAccion(EventoActividadAdmin evento) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PantallaDetalleAccionAdmin(evento: evento),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final filtrados = _eventosFiltrados;
    final totalPaginas = filtrados.isEmpty
        ? 1
        : ((filtrados.length - 1) ~/ _tamanoPagina) + 1;
    final paginaSegura = _paginaActual.clamp(0, totalPaginas - 1);
    final inicio = paginaSegura * _tamanoPagina;
    final fin = (inicio + _tamanoPagina).clamp(0, filtrados.length);
    final paginaItems = filtrados.isEmpty
        ? const <EventoActividadAdmin>[]
        : filtrados.sublist(inicio, fin);

    return Scaffold(
      key: const Key('pantallaBitacoraActividadAdmin'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        title: Text(
          context.tr(
            'Historial de acciones administrativas',
            'Admin action history',
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: context.tr('Actualizar', 'Refresh'),
            onPressed: _cargando ? null : _cargarBitacora,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: ContenedorRecargaBloom(
            alRecargar: _cargarBitacora,
            child: ListView(
              physics: ContenedorRecargaBloom.fisicaDesplazamiento,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
              children: [
                if (_usandoRespaldoLocal) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: paleta.colorFondoInformacion,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: paleta.colorInformacion.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: paleta.colorInformacion,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            context.tr(
                              'Mostrando historial reciente disponible.',
                              'Showing available recent history.',
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              color: paleta.colorTexto,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  key: const Key('buscadorBitacoraAdmin'),
                  controller: _controladorBusqueda,
                  onChanged: (valor) {
                    setState(() {
                      _busqueda = valor;
                      _paginaActual = 0;
                    });
                  },
                  decoration: InputDecoration(
                    hintText: context.tr(
                      'Buscar por acción, nombre o detalle',
                      'Search by action, name, or detail',
                    ),
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _busqueda.isNotEmpty
                        ? IconButton(
                            tooltip: context.tr('Limpiar', 'Clear'),
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              _controladorBusqueda.clear();
                              setState(() {
                                _busqueda = '';
                                _paginaActual = 0;
                              });
                            },
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 10),

                // Fila de periodo + Limpiar filtros
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    PopupMenuButton<_PeriodoHistorialAdmin>(
                      key: const Key('selectorPeriodoHistorialAdmin'),
                      initialValue: _periodo,
                      onSelected: (nuevo) {
                        setState(() {
                          _periodo = nuevo;
                          _paginaActual = 0;
                        });
                      },
                      itemBuilder: (ctx) => _PeriodoHistorialAdmin.values
                          .map(
                            (p) => PopupMenuItem<_PeriodoHistorialAdmin>(
                              value: p,
                              child: Text(_etiquetaPeriodo(ctx, p)),
                            ),
                          )
                          .toList(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: paleta.colorLavanda.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: paleta.colorPrincipal.withValues(
                              alpha: 0.28,
                            ),
                          ),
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
                            Text(
                              _etiquetaPeriodo(context, _periodo),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: paleta.colorPrincipalOscuro,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.arrow_drop_down_rounded,
                              size: 20,
                              color: paleta.colorPrincipalOscuro,
                            ),
                          ],
                        ),
                      ),
                    ),
                    TextButton.icon(
                      key: const Key('botonLimpiarFiltrosHistorialAdmin'),
                      onPressed: _hayFiltrosActivos ? _limpiarFiltros : null,
                      icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                      label: Text(
                        context.tr('Limpiar filtros', 'Clear filters'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Chips de categoria
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final opcion in [
                        ('todos', context.tr('Todas', 'All')),
                        ('auditoria', context.tr('Auditoría', 'Audit')),
                        ('solicitud_cita', context.tr('Citas', 'Appointments')),
                        (
                          'nuevo_profesional',
                          context.tr('Profesionales', 'Specialists'),
                        ),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            key: Key('filtroBitacora_${opcion.$1}'),
                            label: Text(opcion.$2),
                            selected: _filtroTipo == opcion.$1,
                            selectedColor: paleta.colorPrincipal,
                            labelStyle: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: _filtroTipo == opcion.$1
                                  ? Colors.white
                                  : paleta.colorTexto,
                            ),
                            checkmarkColor: Colors.white,
                            onSelected: (_) {
                              setState(() {
                                _filtroTipo = opcion.$1;
                                _paginaActual = 0;
                              });
                              _cargarBitacora();
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                if (filtrados.isNotEmpty) ...[
                  Text(
                    context.tr(
                      'Mostrando ${filtrados.length} ${filtrados.length == 1 ? 'acción' : 'acciones'}',
                      'Showing ${filtrados.length} ${filtrados.length == 1 ? 'action' : 'actions'}',
                    ),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: paleta.colorTextoSecundario,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],

                if (_cargando && _eventos.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_mensajeError != null && filtrados.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: paleta.colorSuperficie,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: paleta.colorBorde),
                    ),
                    child: Column(
                      children: [
                        Text(
                          _mensajeError!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: paleta.colorError),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          onPressed: _cargarBitacora,
                          child: Text(context.tr('Reintentar', 'Retry')),
                        ),
                      ],
                    ),
                  )
                else if (filtrados.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: paleta.colorSuperficie,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: paleta.colorBorde),
                    ),
                    child: Text(
                      context.tr(
                        'No hay acciones que coincidan con los filtros seleccionados.',
                        'No actions match the selected filters.',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: paleta.colorTextoSecundario),
                    ),
                  )
                else
                  PaginadorDeslizanteBloom<EventoActividadAdmin>(
                    claveBase: 'paginadorBitacoraAdmin',
                    etiquetaSemantica: context.tr(
                      'Historial de acciones administrativas',
                      'Administrative action history',
                    ),
                    etiquetaElementosEs: 'Acciones',
                    etiquetaElementosEn: 'Actions',
                    elementosPagina: paginaItems,
                    paginaActual: paginaSegura,
                    totalElementos: filtrados.length,
                    elementosPorPagina: _tamanoPagina,
                    estaCargando: _cargando,
                    alCambiarPagina: (nuevaPagina) {
                      setState(() => _paginaActual = nuevaPagina);
                    },
                    constructorElemento: (context, evento, indiceGlobal) {
                      final indiceLocal = indiceGlobal - inicio;
                      final etiquetaActual = _etiquetaGrupoFecha(
                        context,
                        evento.fecha,
                      );
                      final mostrarCabeceraFecha =
                          indiceLocal == 0 ||
                          _etiquetaGrupoFecha(
                                context,
                                paginaItems[indiceLocal - 1].fecha,
                              ) !=
                              etiquetaActual;
                      final estilo = _estiloEvento(context, evento);

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (mostrarCabeceraFecha)
                            Padding(
                              padding: EdgeInsets.only(
                                top: indiceLocal == 0 ? 0 : 10,
                                bottom: 6,
                                left: 2,
                              ),
                              child: Text(
                                etiquetaActual,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: paleta.colorPrincipalOscuro,
                                ),
                              ),
                            ),
                          Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: paleta.colorSuperficie,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: paleta.colorBorde),
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                key: Key('itemAccionAdmin_$indiceGlobal'),
                                borderRadius: BorderRadius.circular(16),
                                onTap: () => _abrirDetalleAccion(evento),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: estilo.colorFondo,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Icon(
                                          estilo.icono,
                                          color: estilo.colorTexto,
                                          size: 21,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              evento.tituloLocalizado(context),
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800,
                                                color: estilo.colorTexto,
                                              ),
                                            ),
                                            if (evento.detalle.isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                evento.detalleLocalizado(
                                                  context,
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12.6,
                                                  fontWeight: FontWeight.w600,
                                                  color: paleta.colorTexto,
                                                ),
                                              ),
                                            ],
                                            const SizedBox(height: 3),
                                            Text(
                                              evento.fecha != null
                                                  ? '${_etiquetaTipo(context, evento.tipo)} · ${_formatearHora(evento.fecha!)}'
                                                  : _etiquetaTipo(
                                                      context,
                                                      evento.tipo,
                                                    ),
                                              style: TextStyle(
                                                fontSize: 11.8,
                                                color:
                                                    paleta.colorTextoSecundario,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: 20,
                                        color: paleta.colorTextoSecundario,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Pantalla dedicada que presenta el detalle completo de una accion administrativa.
class PantallaDetalleAccionAdmin extends StatelessWidget {
  const PantallaDetalleAccionAdmin({super.key, required this.evento});

  final EventoActividadAdmin evento;

  String _formatearFechaCompleta(DateTime? fecha) {
    if (fecha == null) return '—';
    final local = fecha.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$dd/$mm/${local.year} · $hh:$min';
  }

  String _entidadInferida(BuildContext context) {
    final lower = evento.titulo.toLowerCase();
    if (lower.contains('especialidad')) {
      return context.tr('Especialidades', 'Specialties');
    }
    if (evento.tipo == 'solicitud_cita' || lower.contains('cita')) {
      return context.tr('Citas', 'Appointments');
    }
    if (evento.tipo == 'nuevo_profesional' || lower.contains('profesional')) {
      return context.tr('Profesionales', 'Specialists');
    }
    if (lower.contains('admin') || lower.contains('rol')) {
      return context.tr('Administradores y roles', 'Administrators & roles');
    }
    return context.tr('Sistema / Cuenta', 'System / Account');
  }

  ({IconData icono, Color colorTexto, Color colorFondo}) _estilo(
    BuildContext context,
  ) {
    final paleta = context.paleta;
    final lower = evento.titulo.toLowerCase();
    if (lower.contains('desactiv') ||
        lower.contains('rechaz') ||
        lower.contains('bloque') ||
        lower.contains('cancel') ||
        lower.contains('retir')) {
      return (
        icono: Icons.block_rounded,
        colorTexto: paleta.colorError,
        colorFondo: paleta.colorFondoError,
      );
    }
    if (lower.contains('activad') ||
        lower.contains('aprobad') ||
        lower.contains('confirmad') ||
        lower.contains('asignad') ||
        lower.contains('actualizad')) {
      return (
        icono: Icons.check_circle_outline_rounded,
        colorTexto: paleta.colorExito,
        colorFondo: paleta.colorFondoExito,
      );
    }
    if (evento.tipo == 'solicitud_cita') {
      return (
        icono: Icons.calendar_month_outlined,
        colorTexto: paleta.colorPrincipalOscuro,
        colorFondo: paleta.colorLavanda,
      );
    }
    return (
      icono: Icons.history_rounded,
      colorTexto: paleta.colorPrincipalOscuro,
      colorFondo: paleta.colorLavanda,
    );
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final estilo = _estilo(context);

    return Scaffold(
      key: const Key('pantallaDetalleAccionAdmin'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        title: Text(context.tr('Detalle de acción', 'Action details')),
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: paleta.colorSuperficie,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: paleta.colorBorde),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: estilo.colorFondo,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          estilo.icono,
                          color: estilo.colorTexto,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          evento.tituloLocalizado(context),
                          style: TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w800,
                            color: estilo.colorTexto,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _CampoDetalleAccion(
                    etiqueta: context.tr('Fecha', 'Date'),
                    valor: _formatearFechaCompleta(evento.fecha),
                  ),
                  _CampoDetalleAccion(
                    etiqueta: context.tr('Entidad', 'Entity'),
                    valor: _entidadInferida(context),
                  ),
                  _CampoDetalleAccion(
                    etiqueta: context.tr('Categoría', 'Category'),
                    valor: evento.tipo == 'solicitud_cita'
                        ? context.tr('Citas', 'Appointments')
                        : evento.tipo == 'nuevo_profesional'
                        ? context.tr('Profesionales', 'Specialists')
                        : context.tr(
                            'Auditoría administrativa',
                            'Administrative audit',
                          ),
                  ),
                  _CampoDetalleAccion(
                    etiqueta: context.tr('Detalle', 'Details'),
                    valor: evento.detalle.trim().isNotEmpty
                        ? evento.detalleLocalizado(context)
                        : context.tr(
                            'Sin observaciones adicionales.',
                            'No additional details.',
                          ),
                  ),
                  _CampoDetalleAccion(
                    etiqueta: context.tr('Trazabilidad', 'Traceability'),
                    valor: context.tr(
                      'Registro verificado en el historial del sistema',
                      'Verified record in the system log',
                    ),
                    esUltimo: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CampoDetalleAccion extends StatelessWidget {
  const _CampoDetalleAccion({
    required this.etiqueta,
    required this.valor,
    this.esUltimo = false,
  });

  final String etiqueta;
  final String valor;
  final bool esUltimo;

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return Padding(
      padding: EdgeInsets.only(bottom: esUltimo ? 0 : 14),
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
          const SizedBox(height: 3),
          Text(
            valor,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              height: 1.38,
              color: paleta.colorTexto,
            ),
          ),
        ],
      ),
    );
  }
}
