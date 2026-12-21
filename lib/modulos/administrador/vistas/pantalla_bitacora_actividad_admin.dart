import 'package:flutter/material.dart';

import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/componentes/paginador_deslizante_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Pantalla dedicada de Bitacora de actividad y auditoria administrativa.
///
/// Consulta `listar_actividad_administracion` (script 43) y aplica respaldo
/// automatico con `actividadReciente` + historial de estado de cuenta si la
/// funcion aun no se ha desplegado en Supabase.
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

class _PantallaBitacoraActividadAdminState
    extends State<PantallaBitacoraActividadAdmin> {
  static const int _tamanoPagina = 5;

  final TextEditingController _controladorBusqueda = TextEditingController();
  List<EventoActividadAdmin> _eventos = const [];
  String _filtroTipo = 'todos';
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
      // Si hay eventos iniciales y falla el servidor, conservar los locales visibles.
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

  List<EventoActividadAdmin> get _eventosFiltrados {
    final termino = _busqueda.trim().toLowerCase();
    return _eventos.where((evento) {
      final coincideTipo = _filtroTipo == 'todos' || evento.tipo == _filtroTipo;
      if (!coincideTipo) return false;
      if (termino.isEmpty) return true;
      return evento.titulo.toLowerCase().contains(termino) ||
          evento.detalle.toLowerCase().contains(termino);
    }).toList();
  }

  String _formatearFechaHora(DateTime fecha) {
    final local = fecha.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$dd/$mm $hh:$min';
  }

  IconData _iconoPorTipo(String tipo) {
    switch (tipo) {
      case 'solicitud_cita':
        return Icons.calendar_month_outlined;
      case 'nuevo_profesional':
        return Icons.medical_services_outlined;
      default:
        return Icons.history_rounded;
    }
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
        title: Text(context.tr('Bitácora de actividad', 'Activity log')),
        actions: [
          IconButton(
            tooltip: context.tr('Actualizar', 'Refresh'),
            onPressed: _cargando ? null : _cargarBitacora,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: ContenedorRecargaBloom(
          alRecargar: _cargarBitacora,
          child: ListView(
            physics: ContenedorRecargaBloom.fisicaDesplazamiento,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            children: [
              Text(
                context.tr(
                  'Consulta cronológica de registros profesionales, solicitudes de cita y acciones administrativas.',
                  'Chronological record of specialist registrations, appointment requests, and admin actions.',
                ),
                style: TextStyle(
                  fontSize: 12.8,
                  color: paleta.colorTextoSecundario,
                ),
              ),
              if (_usandoRespaldoLocal) ...[
                const SizedBox(height: 10),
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
                            'Mostrando historial reciente disponible. Ejecuta el script SQL 43 para ampliar la bitácora completa en servidor.',
                            'Showing available recent history. Run SQL script 43 to enable the full server activity log.',
                          ),
                          style: TextStyle(
                            fontSize: 11.8,
                            color: paleta.colorTexto,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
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
                    'Filtrar por acción, nombre o detalle',
                    'Filter by action, name, or detail',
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
              Wrap(
                spacing: 8,
                runSpacing: 6,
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
                    ChoiceChip(
                      key: Key('filtroBitacora_${opcion.$1}'),
                      label: Text(opcion.$2),
                      selected: _filtroTipo == opcion.$1,
                      selectedColor: paleta.colorLavanda,
                      onSelected: (_) {
                        setState(() {
                          _filtroTipo = opcion.$1;
                          _paginaActual = 0;
                        });
                        _cargarBitacora();
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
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
                      'No hay eventos que coincidan con el filtro seleccionado.',
                      'No events match the selected filter.',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: paleta.colorTextoSecundario),
                  ),
                )
              else
                PaginadorDeslizanteBloom<EventoActividadAdmin>(
                  claveBase: 'paginadorBitacoraAdmin',
                  etiquetaSemantica: context.tr(
                    'Bitácora de actividad administrativa',
                    'Administrative activity log',
                  ),
                  etiquetaElementosEs: 'Eventos',
                  etiquetaElementosEn: 'Events',
                  elementosPagina: paginaItems,
                  paginaActual: paginaSegura,
                  totalElementos: filtrados.length,
                  elementosPorPagina: _tamanoPagina,
                  estaCargando: _cargando,
                  alCambiarPagina: (nuevaPagina) {
                    setState(() => _paginaActual = nuevaPagina);
                  },
                  constructorElemento: (context, evento, _) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    color: paleta.colorSuperficie,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: paleta.colorBorde),
                    ),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: paleta.colorLavanda,
                        child: Icon(
                          _iconoPorTipo(evento.tipo),
                          color: paleta.colorPrincipal,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        evento.tituloLocalizado(context),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (evento.detalle.isNotEmpty)
                            Text(
                              evento.detalleLocalizado(context),
                              style: const TextStyle(fontSize: 12.4),
                            ),
                          const SizedBox(height: 3),
                          Text(
                            _etiquetaTipo(context, evento.tipo),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: paleta.colorPrincipalOscuro,
                            ),
                          ),
                        ],
                      ),
                      trailing: evento.fecha != null
                          ? Text(
                              _formatearFechaHora(evento.fecha!),
                              style: TextStyle(
                                fontSize: 11,
                                color: paleta.colorTextoSecundario,
                              ),
                            )
                          : null,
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
