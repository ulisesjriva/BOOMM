import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;

import 'package:boom/nucleo/componentes/mapa_geoapify.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Bottom-sheet para seleccionar ubicación en mapa interactivo.
/// Devuelve la coordenada seleccionada (LatLng) y opcionalmente la dirección.
class SelectorUbicacionMapa extends StatefulWidget {
  final LatLng? ubicacionInicial;
  final String? direccionInicial;

  const SelectorUbicacionMapa({
    super.key,
    this.ubicacionInicial,
    this.direccionInicial,
  });

  /// Abre el bottom-sheet y retorna la ubicación seleccionada.
  static Future<ResultadoUbicacion?> mostrar(
    BuildContext context, {
    LatLng? ubicacionInicial,
    String? direccionInicial,
  }) {
    return showModalBottomSheet<ResultadoUbicacion>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SelectorUbicacionMapa(
        ubicacionInicial: ubicacionInicial,
        direccionInicial: direccionInicial,
      ),
    );
  }

  @override
  State<SelectorUbicacionMapa> createState() => _SelectorUbicacionMapaState();
}

/// Resultado de la selección de ubicación en el mapa.
class ResultadoUbicacion {
  final LatLng coordenadas;
  final String? direccion;

  const ResultadoUbicacion({
    required this.coordenadas,
    this.direccion,
  });
}

class _SelectorUbicacionMapaState extends State<SelectorUbicacionMapa> {
  late LatLng _ubicacionActual;
  String? _direccionActual;
  bool _cargandoDireccion = false;
  bool _mapaListo = false;
  final _controladorMapa = MapController();

  @override
  void initState() {
    super.initState();
    // Default a Riobamba, Ecuador si no hay ubicación inicial
    _ubicacionActual = widget.ubicacionInicial ?? const LatLng(-1.6714, -78.6527);
    _direccionActual = widget.direccionInicial;
  }

  void _alTocarMapa(LatLng punto) {
    if (!_mapaListo) return;
    setState(() {
      _ubicacionActual = punto;
      _direccionActual = null;
      _cargandoDireccion = true;
    });
    _obtenerDireccionDesdeCoordenadas(punto);
    _controladorMapa.move(punto, 17);
  }

  Future<void> _obtenerDireccionDesdeCoordenadas(LatLng punto) async {
    // Usar Nominatim (OpenStreetMap) para reverse geocoding gratuito
    try {
      final uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/reverse',
        {
          'lat': punto.latitude.toString(),
          'lon': punto.longitude.toString(),
          'format': 'json',
          'addressdetails': '1',
          'accept-language': 'es',
        },
      );
      final respuesta = await http.get(uri);
      final datos = jsonDecode(respuesta.body);
      if (mounted) {
        setState(() {
          _direccionActual = datos['display_name'] as String?;
          _cargandoDireccion = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _cargandoDireccion = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final alturaPantalla = MediaQuery.of(context).size.height;
    final alturaBottomSheet = alturaPantalla * 0.85;

    return Container(
      height: alturaBottomSheet,
      decoration: const BoxDecoration(
        color: TemaPsicobloom.colorSuperficie,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // --- BARRA DE ARRASTRE ---
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: TemaPsicobloom.colorBorde,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // --- CABECERA ---
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                Icon(
                  Icons.map_outlined,
                  color: TemaPsicobloom.colorPrincipal,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Seleccionar ubicación',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: TemaPsicobloom.colorTexto,
                        ),
                      ),
                      Text(
                        'Toca en el mapa para elegir el consultorio',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: TemaPsicobloom.colorTextoSecundario,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),

          // --- MAPA ---
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: MapaGeoapify(
                  centro: _ubicacionActual,
                  marcadores: [
                    Marker(
                      point: _ubicacionActual,
                      width: 48,
                      height: 48,
                      child: Icon(
                        Icons.location_on_rounded,
                        color: TemaPsicobloom.colorError,
                        size: 40,
                        shadows: [
                          Shadow(
                            color: Colors.black.withValues(alpha: 0.3),
                            offset: const Offset(0, 2),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                    ),
                  ],
                  alTocar: _alTocarMapa,
                  altura: double.infinity,
                  onMapReady: () => setState(() => _mapaListo = true),
                ),
              ),
            ),
          ),

          // --- INFO DE UBICACIÓN SELECCIONADA ---
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: TemaPsicobloom.colorFondo,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              border: Border(
                top: BorderSide(color: TemaPsicobloom.colorBorde),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      color: TemaPsicobloom.colorPrincipal,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Coordenadas',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: TemaPsicobloom.colorTextoSecundario,
                            ),
                          ),
                          Text(
                            '${_ubicacionActual.latitude.toStringAsFixed(6)}, ${_ubicacionActual.longitude.toStringAsFixed(6)}',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontFamily: 'monospace',
                              color: TemaPsicobloom.colorTexto,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_cargandoDireccion)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                if (_direccionActual != null && !_cargandoDireccion) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: TemaPsicobloom.colorSuperficie,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: TemaPsicobloom.colorBorde),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.home_outlined,
                          color: TemaPsicobloom.colorTextoSecundario,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Dirección aproximada',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: TemaPsicobloom.colorTextoSecundario,
                                ),
                              ),
                              Text(
                                _direccionActual!,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: TemaPsicobloom.colorTexto,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // --- BOTONES ---
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Cancelar'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.pop(
                      context,
                      ResultadoUbicacion(
                        coordenadas: _ubicacionActual,
                        direccion: _direccionActual,
                      ),
                    ),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Confirmar ubicación'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: TemaPsicobloom.colorPrincipal,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}