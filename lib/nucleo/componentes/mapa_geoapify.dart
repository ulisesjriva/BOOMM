import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/servicios/servicio_geoapify.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Mapa real, compartido por el directorio, perfil publico y selector del profesional.
class MapaGeoapify extends StatefulWidget {
  final LatLng centro;
  final double zoomInicial;
  final List<Marker> marcadores;
  final List<LatLng> ruta;
  final List<LatLng> puntosEncuadre;
  final LatLng? centroCirculoRadio;
  final double? radioCirculoMetros;
  final ValueChanged<LatLng>? alTocar;
  final ValueChanged<double>? alCambiarZoom;
  final void Function(LatLngBounds limites, bool porUsuario)?
  alCambiarZonaVisible;
  final bool movimientoInicialHabilitado;
  final bool permitirTocarSinAcceso;
  final double altura;
  final TileProvider? proveedorTeselas;
  final VoidCallback? alAmpliar;
  final VoidCallback? onMapReady;
  final VoidCallback? alInteractuarConMapa;
  final Widget? superposicionSuperiorIzquierda;
  final int versionEncuadre;
  const MapaGeoapify({
    super.key,
    required this.centro,
    this.zoomInicial = 15,
    this.marcadores = const [],
    this.ruta = const [],
    this.puntosEncuadre = const [],
    this.centroCirculoRadio,
    this.radioCirculoMetros,
    this.alTocar,
    this.alCambiarZoom,
    this.alCambiarZonaVisible,
    this.movimientoInicialHabilitado = false,
    this.permitirTocarSinAcceso = false,
    this.altura = 220,
    this.proveedorTeselas,
    this.alAmpliar,
    this.onMapReady,
    this.alInteractuarConMapa,
    this.superposicionSuperiorIzquierda,
    this.versionEncuadre = 0,
  });
  @override
  State<MapaGeoapify> createState() => _MapaGeoapifyState();
}

class _MapaGeoapifyState extends State<MapaGeoapify> {
  final _camara = MapController();
  final _reinicio = StreamController<void>.broadcast();
  late final TileProvider _proveedor;
  StreamSubscription<AuthState>? _sesion;
  bool _lista = false;
  bool _moverMapa = false;
  bool _movimientoProgramaticoEnCurso = false;
  double? _ultimoZoomNotificado;
  late final ClienteTeselasGeoapify _clienteTeselas;

  bool get _tieneAcceso =>
      widget.proveedorTeselas != null ||
      (ConfiguracionSupabase.estaConfigurado &&
          ServicioGeoapify.clienteActual?.auth.currentSession != null);

  @override
  void initState() {
    super.initState();
    _moverMapa = widget.movimientoInicialHabilitado;
    _clienteTeselas = ClienteTeselasGeoapify();
    _proveedor =
        widget.proveedorTeselas ??
        NetworkTileProvider(
          httpClient: _clienteTeselas,
          silenceExceptions: true,
          attemptDecodeOfHttpErrorResponses: false,
          abortObsoleteRequests: false,
        );
    _sesion = ServicioGeoapify.clienteActual?.auth.onAuthStateChange.listen((
      _,
    ) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void didUpdateWidget(covariant MapaGeoapify oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.movimientoInicialHabilitado !=
        widget.movimientoInicialHabilitado) {
      _moverMapa = widget.movimientoInicialHabilitado;
    }
    final cambioVersionEncuadre =
        oldWidget.versionEncuadre != widget.versionEncuadre;
    final cambioCentro =
        oldWidget.centro != widget.centro || cambioVersionEncuadre;
    final cambioZoom = oldWidget.zoomInicial != widget.zoomInicial;
    final esZoomProgramatico =
        cambioZoom &&
        (_ultimoZoomNotificado == null ||
            (widget.zoomInicial - _ultimoZoomNotificado!).abs() >= 0.01);
    final cambioRuta = !listEquals(oldWidget.ruta, widget.ruta);
    final cambioPuntosEncuadre = !listEquals(
      oldWidget.puntosEncuadre,
      widget.puntosEncuadre,
    );
    if (cambioCentro ||
        esZoomProgramatico ||
        cambioRuta ||
        cambioPuntosEncuadre) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _encuadrar(
            ajustarZoomObjetivo: esZoomProgramatico,
            forzarEncuadreRuta: cambioRuta,
            forzarEncuadrePuntos:
                cambioPuntosEncuadre ||
                (cambioVersionEncuadre && widget.puntosEncuadre.length >= 2),
          );
        }
      });
    }
  }

  bool _tienenCoordenadasDistintas(List<LatLng> coordenadas) {
    if (coordenadas.length < 2) return false;
    final base = coordenadas.first;
    for (var i = 1; i < coordenadas.length; i++) {
      final punto = coordenadas[i];
      if ((punto.latitude - base.latitude).abs() >= 1e-6 ||
          (punto.longitude - base.longitude).abs() >= 1e-6) {
        return true;
      }
    }
    return false;
  }

  void _encuadrar({
    bool ajustarZoomObjetivo = true,
    bool forzarEncuadreRuta = true,
    bool forzarEncuadrePuntos = true,
  }) {
    if (!_lista) {
      return;
    }
    _movimientoProgramaticoEnCurso = true;
    try {
      if (forzarEncuadreRuta && widget.ruta.length >= 2) {
        _camara.fitCamera(
          CameraFit.coordinates(
            coordinates: widget.ruta,
            padding: const EdgeInsets.all(36),
            maxZoom: 16,
          ),
        );
        _notificarCambioZoom(_camara.camera.zoom);
      } else if (forzarEncuadrePuntos && widget.puntosEncuadre.length >= 2) {
        if (_tienenCoordenadasDistintas(widget.puntosEncuadre)) {
          _camara.fitCamera(
            CameraFit.coordinates(
              coordinates: widget.puntosEncuadre,
              padding: const EdgeInsets.all(42),
              maxZoom: 16,
            ),
          );
          _notificarCambioZoom(_camara.camera.zoom);
        } else {
          _camara.move(widget.puntosEncuadre.first, 16.0);
          _notificarCambioZoom(16.0);
        }
      } else {
        final zoomBase = ajustarZoomObjetivo
            ? widget.zoomInicial
            : _camara.camera.zoom;
        final zoomDestino = zoomBase.clamp(10.0, 19.0).toDouble();
        _camara.move(widget.centro, zoomDestino);
        _notificarCambioZoom(zoomDestino);
      }
      _notificarZonaVisible(porUsuario: false);
    } finally {
      _movimientoProgramaticoEnCurso = false;
    }
  }

  void _notificarZonaVisible({required bool porUsuario}) {
    final callback = widget.alCambiarZonaVisible;
    if (!_lista || callback == null) return;
    final limites = _camara.camera.visibleBounds;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _lista) {
          callback(_camara.camera.visibleBounds, porUsuario);
        }
      });
      return;
    }
    callback(limites, porUsuario);
  }

  void _notificarCambioZoom(double nuevoZoom) {
    final callback = widget.alCambiarZoom;
    if (callback == null || !nuevoZoom.isFinite) return;
    if (_ultimoZoomNotificado != null &&
        (nuevoZoom - _ultimoZoomNotificado!).abs() < 0.25) {
      return;
    }
    _ultimoZoomNotificado = nuevoZoom;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          callback(nuevoZoom);
        }
      });
      return;
    }
    callback(nuevoZoom);
  }

  Future<void> _abrirCredito(String direccion) async {
    try {
      await launchUrl(
        Uri.parse(direccion),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      /* La atribucion permanece visible aunque no haya navegador. */
    }
  }

  @override
  void dispose() {
    _sesion?.cancel();
    _reinicio.close();
    _camara.dispose();
    _clienteTeselas.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: SizedBox(
      height: widget.altura,
      child: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  key: const Key('mapaGeoapify'),
                  mapController: _camara,
                  options: MapOptions(
                    initialCenter: widget.centro,
                    initialZoom: widget.zoomInicial
                        .clamp(10.0, 19.0)
                        .toDouble(),
                    minZoom: 10,
                    maxZoom: 19,
                    // En una ficha desplazable, un arrastre normal debe mover la pagina.
                    // La mano habilita deliberadamente el desplazamiento del mapa.
                    interactionOptions: InteractionOptions(
                      flags: _moverMapa
                          ? (InteractiveFlag.all &
                                ~InteractiveFlag.doubleTapZoom)
                          : InteractiveFlag.none,
                    ),
                    onPositionChanged: (camera, hasGesture) {
                      _notificarCambioZoom(camera.zoom);
                      if (!_movimientoProgramaticoEnCurso) {
                        if (hasGesture) {
                          widget.alInteractuarConMapa?.call();
                        }
                        widget.alCambiarZonaVisible?.call(
                          camera.visibleBounds,
                          hasGesture,
                        );
                      }
                    },
                    onMapReady: () {
                      _lista = true;
                      widget.onMapReady?.call();
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) {
                          _encuadrar();
                        }
                      });
                    },
                    onTap:
                        widget.alInteractuarConMapa != null ||
                            (widget.alTocar != null &&
                                (_tieneAcceso || widget.permitirTocarSinAcceso))
                        ? (_, punto) {
                            widget.alInteractuarConMapa?.call();
                            if (widget.alTocar != null &&
                                (_tieneAcceso ||
                                    widget.permitirTocarSinAcceso)) {
                              widget.alTocar!(punto);
                            }
                          }
                        : null,
                  ),
                  children: [
                    if (_tieneAcceso)
                      TileLayer(
                        urlTemplate: ServicioGeoapify.plantillaTeselas,
                        tileProvider: _proveedor,
                        maxNativeZoom: 19,
                        retinaMode: false,
                        panBuffer: 0,
                        keepBuffer: 0,
                        userAgentPackageName: 'com.example.boom',
                        reset: _reinicio.stream,
                      ),
                    if (widget.centroCirculoRadio != null &&
                        widget.radioCirculoMetros != null &&
                        widget.radioCirculoMetros! > 0)
                      CircleLayer(
                        key: const Key('capaCirculoRadioMapa'),
                        circles: [
                          CircleMarker(
                            point: widget.centroCirculoRadio!,
                            radius: widget.radioCirculoMetros!,
                            useRadiusInMeter: true,
                            color: context.paleta.colorPrincipal.withValues(
                              alpha: 0.10,
                            ),
                            borderColor: context.paleta.colorPrincipal
                                .withValues(alpha: 0.55),
                            borderStrokeWidth: 2.0,
                          ),
                        ],
                      ),
                    if (widget.ruta.length >= 2)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: widget.ruta,
                            color: context.paleta.colorPrincipal,
                            strokeWidth: 5,
                            borderColor: Colors.white,
                            borderStrokeWidth: 2,
                          ),
                        ],
                      ),
                    MarkerLayer(markers: widget.marcadores),
                  ],
                ),
                if (!_tieneAcceso)
                  const Positioned(
                    left: 8,
                    right: 8,
                    top: 8,
                    child: IgnorePointer(
                      child: Card(
                        child: Padding(
                          padding: EdgeInsets.all(8),
                          child: Text(
                            'Inicia sesión para cargar el mapa.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (_tieneAcceso)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Column(
                      children: [
                        _boton(Icons.add, 'Acercar mapa', () {
                          widget.alInteractuarConMapa?.call();
                          final destino = (_camara.camera.zoom + 1)
                              .clamp(10.0, 19.0)
                              .toDouble();
                          _camara.move(_camara.camera.center, destino);
                          _notificarCambioZoom(destino);
                          _notificarZonaVisible(porUsuario: true);
                        }),
                        _boton(Icons.remove, 'Alejar mapa', () {
                          widget.alInteractuarConMapa?.call();
                          final destino = (_camara.camera.zoom - 1)
                              .clamp(10.0, 19.0)
                              .toDouble();
                          _camara.move(_camara.camera.center, destino);
                          _notificarCambioZoom(destino);
                          _notificarZonaVisible(porUsuario: true);
                        }),
                        _boton(Icons.center_focus_strong, 'Centrar mapa', () {
                          widget.alInteractuarConMapa?.call();
                          _encuadrar(ajustarZoomObjetivo: false);
                        }),
                        _boton(
                          _moverMapa
                              ? Icons.lock_open
                              : Icons.pan_tool_outlined,
                          _moverMapa
                              ? 'Bloquear mapa para desplazar la página'
                              : 'Activar movimiento del mapa',
                          () {
                            widget.alInteractuarConMapa?.call();
                            setState(() => _moverMapa = !_moverMapa);
                          },
                        ),
                      ],
                    ),
                  ),
                if (widget.superposicionSuperiorIzquierda != null)
                  Positioned(
                    left: 8,
                    right: 52,
                    top: 8,
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: widget.superposicionSuperiorIzquierda!,
                    ),
                  ),
                if (_tieneAcceso)
                  Positioned(
                    left: 6,
                    right: 52,
                    top: 6,
                    child: ValueListenableBuilder<String?>(
                      valueListenable: _clienteTeselas.aviso,
                      builder: (_, mensaje, _) => mensaje == null
                          ? const SizedBox.shrink()
                          : Card(
                              key: const Key('avisoErrorTeselasMapa'),
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      mensaje,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    TextButton(
                                      key: const Key(
                                        'botonReintentarTeselasMapa',
                                      ),
                                      onPressed: () {
                                        _clienteTeselas.aviso.value = null;
                                        _reinicio.add(null);
                                      },
                                      child: Text(
                                        context.tr('Reintentar', 'Retry'),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                    ),
                  ),
                if (widget.alAmpliar != null)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Material(
                      color: context.paleta.colorSuperficie.withValues(
                        alpha: 0.96,
                      ),
                      elevation: 2,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        key: const Key('botonAmpliarMapa'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: widget.alAmpliar,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: context.paleta.colorBorde,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.open_in_full_rounded,
                                size: 15,
                                color: context.paleta.colorPrincipal,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Ampliar mapa',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: context.paleta.colorTexto,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Creditos siempre visibles: nunca ocultos detras de un boton o marcador.
          Container(
            color: Colors.white,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                _credito('Powered by Geoapify', 'https://www.geoapify.com/'),
                _credito(
                  '© OpenStreetMap contributors',
                  'https://www.openstreetmap.org/copyright',
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _credito(String texto, String direccion) => InkWell(
    onTap: () => _abrirCredito(direccion),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        texto,
        style: TextStyle(fontSize: 10, color: context.paleta.colorPrincipal),
      ),
    ),
  );
  Widget _boton(IconData icono, String ayuda, VoidCallback accion) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(8),
    child: IconButton(
      tooltip: ayuda,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
      padding: EdgeInsets.zero,
      onPressed: accion,
      icon: Icon(icono, size: 18),
    ),
  );
}
