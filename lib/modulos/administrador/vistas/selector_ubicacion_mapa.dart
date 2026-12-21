import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:boom/nucleo/componentes/mapa_geoapify.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/servicios/servicio_geoapify.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Resultado de la seleccion de ubicacion en el mapa administrativo.
class ResultadoUbicacion {
  final LatLng coordenadas;
  final String? direccion;

  const ResultadoUbicacion({required this.coordenadas, this.direccion});
}

/// Hoja modal para buscar y ajustar la ubicacion de un consultorio mediante
/// [ServicioGeoapify] (Edge Function `geoapify`, sin llamadas directas a
/// proveedores externos desde Flutter).
class SelectorUbicacionMapa extends StatefulWidget {
  final LatLng? ubicacionInicial;
  final String? direccionInicial;
  final ServicioGeoapify servicioGeoapify;
  final TileProvider? proveedorTeselas;

  const SelectorUbicacionMapa({
    super.key,
    this.ubicacionInicial,
    this.direccionInicial,
    this.servicioGeoapify = const ServicioGeoapify(),
    this.proveedorTeselas,
  });

  /// Abre la hoja modal y retorna las coordenadas y direccion seleccionadas.
  static Future<ResultadoUbicacion?> mostrar(
    BuildContext context, {
    LatLng? ubicacionInicial,
    String? direccionInicial,
    ServicioGeoapify servicioGeoapify = const ServicioGeoapify(),
    TileProvider? proveedorTeselas,
  }) {
    return showModalBottomSheet<ResultadoUbicacion>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SelectorUbicacionMapa(
        ubicacionInicial: ubicacionInicial,
        direccionInicial: direccionInicial,
        servicioGeoapify: servicioGeoapify,
        proveedorTeselas: proveedorTeselas,
      ),
    );
  }

  @override
  State<SelectorUbicacionMapa> createState() => _SelectorUbicacionMapaState();
}

class _SelectorUbicacionMapaState extends State<SelectorUbicacionMapa> {
  static const LatLng _centroRiobamba = LatLng(-1.6714, -78.6527);

  late final TextEditingController _controladorBusqueda;
  late LatLng _ubicacionActual;
  String? _direccionActual;
  bool _buscandoDireccion = false;
  String? _errorBusqueda;
  List<DireccionGeoapify> _sugerencias = const <DireccionGeoapify>[];

  @override
  void initState() {
    super.initState();
    _ubicacionActual = widget.ubicacionInicial ?? _centroRiobamba;
    _direccionActual = widget.direccionInicial?.trim().isNotEmpty == true
        ? widget.direccionInicial!.trim()
        : null;
    _controladorBusqueda = TextEditingController(text: _direccionActual ?? '');
  }

  @override
  void dispose() {
    _controladorBusqueda.dispose();
    super.dispose();
  }

  Future<void> _buscarDireccion() async {
    final consulta = _controladorBusqueda.text.trim();
    if (consulta.length < 4) {
      setState(() {
        _errorBusqueda = 'Escribe al menos 4 caracteres para buscar.';
        _sugerencias = const <DireccionGeoapify>[];
      });
      return;
    }

    setState(() {
      _buscandoDireccion = true;
      _errorBusqueda = null;
    });

    try {
      final resultados = await widget.servicioGeoapify.buscarDireccion(
        consulta,
      );
      if (!mounted) return;
      setState(() {
        _sugerencias = resultados;
        if (resultados.isEmpty) {
          _errorBusqueda = 'No se encontraron coincidencias en Riobamba. Intenta otra referencia o toca el mapa.';
        }
      });
    } on ErrorGeoapify catch (error) {
      if (!mounted) return;
      setState(() {
        _errorBusqueda = error.mensaje;
        _sugerencias = const <DireccionGeoapify>[];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorBusqueda = 'No se pudo consultar la dirección en este momento.';
        _sugerencias = const <DireccionGeoapify>[];
      });
    } finally {
      if (mounted) {
        setState(() => _buscandoDireccion = false);
      }
    }
  }

  void _seleccionarSugerencia(DireccionGeoapify sugerencia) {
    setState(() {
      _ubicacionActual = LatLng(sugerencia.latitud, sugerencia.longitud);
      _direccionActual = sugerencia.direccion;
      _controladorBusqueda.text = sugerencia.direccion;
      _sugerencias = const <DireccionGeoapify>[];
      _errorBusqueda = null;
    });
  }

  void _alTocarMapa(LatLng punto) {
    setState(() {
      _ubicacionActual = punto;
      _sugerencias = const <DireccionGeoapify>[];
      _errorBusqueda = null;
    });
  }

  void _confirmarUbicacion() {
    final direccionEscrita = _controladorBusqueda.text.trim();
    final direccionFinal = (_direccionActual?.trim().isNotEmpty ?? false)
        ? _direccionActual!.trim()
        : (direccionEscrita.isNotEmpty ? direccionEscrita : null);
    Navigator.of(context).pop(
      ResultadoUbicacion(
        coordenadas: _ubicacionActual,
        direccion: direccionFinal,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final alturaPantalla = MediaQuery.of(context).size.height;
    final alturaModal = alturaPantalla * 0.86;

    return Material(
      key: const Key('selectorUbicacionMapaAdmin'),
      color: context.paleta.colorSuperficie,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: alturaModal,
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: context.paleta.colorBorde,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
              child: Row(
                children: [
                  Icon(
                    Icons.location_on_rounded,
                    color: context.paleta.colorPrincipal,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(
                            'Ubicación del consultorio',
                            'Office location',
                          ),
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.bold,
                            color: context.paleta.colorTexto,
                          ),
                        ),
                        Text(
                          context.tr(
                            'Busca con Geoapify o toca el mapa para fijar el punto exacto',
                            'Search with Geoapify or tap the map to set the exact pin',
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: context.paleta.colorTextoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr(
                      'Cerrar selector de ubicación',
                      'Close location picker',
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('campoBuscarDireccionAdmin'),
                      controller: _controladorBusqueda,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _buscarDireccion(),
                      decoration: InputDecoration(
                        hintText: context.tr(
                          'Ej. Av. Daniel León Borja, Riobamba',
                          'E.g. Av. Daniel León Borja, Riobamba',
                        ),
                        prefixIcon: const Icon(Icons.search_rounded),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    key: const Key('botonBuscarDireccionAdmin'),
                    onPressed: _buscandoDireccion ? null : _buscarDireccion,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(88, 44),
                    ),
                    child: _buscandoDireccion
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(context.tr('Buscar', 'Search')),
                  ),
                ],
              ),
            ),
            if (_errorBusqueda != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _errorBusqueda!,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: context.paleta.colorError,
                    ),
                  ),
                ),
              ),
            if (_sugerencias.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 150),
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  itemCount: _sugerencias.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, indice) {
                    final sugerencia = _sugerencias[indice];
                    return ListTile(
                      key: Key('sugerenciaDireccionAdmin_$indice'),
                      dense: true,
                      leading: Icon(
                        Icons.place_outlined,
                        color: context.paleta.colorPrincipal,
                      ),
                      title: Text(
                        sugerencia.direccion,
                        style: const TextStyle(fontSize: 13),
                      ),
                      onTap: () => _seleccionarSugerencia(sugerencia),
                    );
                  },
                ),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: LayoutBuilder(
                  builder: (context, constraints) => MapaGeoapify(
                    centro: _ubicacionActual,
                    zoomInicial: 16,
                    altura: constraints.maxHeight,
                    proveedorTeselas: widget.proveedorTeselas,
                    alTocar: _alTocarMapa,
                    marcadores: [
                      Marker(
                        point: _ubicacionActual,
                        width: 44,
                        height: 44,
                        child: Icon(
                          Icons.location_pin,
                          color: context.paleta.colorPrincipal,
                          size: 40,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: context.paleta.colorFondo,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.paleta.colorBorde),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _direccionActual ??
                              context.tr(
                                'Punto seleccionado manualmente en el mapa',
                                'Point selected manually on the map',
                              ),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: context.paleta.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Lat: ${_ubicacionActual.latitude.toStringAsFixed(6)}, '
                          'Lon: ${_ubicacionActual.longitude.toStringAsFixed(6)}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: context.paleta.colorTextoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(context.tr('Cancelar', 'Cancel')),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          key: const Key('botonConfirmarUbicacionAdmin'),
                          onPressed: _confirmarUbicacion,
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: Text(
                            context.tr(
                              'Usar esta ubicación',
                              'Use this location',
                            ),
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
    );
  }
}
