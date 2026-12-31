import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:boom/nucleo/componentes/mapa_geoapify.dart';
import 'package:boom/modulos/paciente/controladores/controlador_ruta_consultorio.dart';
import 'package:boom/modulos/paciente/modelos/ruta_consultorio.dart';
import 'package:boom/modulos/paciente/servicios/servicio_rutas_consultorio.dart';
import 'package:boom/modulos/profesional/servicios/servicio_ubicacion_consultorio.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Marcador individual o agrupado de consultorios con coordenadas validas.
class MarcadorConsultorioMapa {
  final String id;
  final String titulo;
  final String subtitulo;
  final double latitud;
  final double longitud;
  final String? fotoUrl;
  final bool seleccionado;
  final int cantidadProfesionales;
  final int cantidadUbicaciones;
  final bool agrupaMultiplesUbicaciones;

  const MarcadorConsultorioMapa({
    required this.id,
    required this.titulo,
    required this.subtitulo,
    required this.latitud,
    required this.longitud,
    this.fotoUrl,
    this.seleccionado = false,
    this.cantidadProfesionales = 1,
    this.cantidadUbicaciones = 1,
    this.agrupaMultiplesUbicaciones = false,
  });

  bool get esAgrupado => cantidadProfesionales > 1;
}

/// Visualiza consultorios reales, agrupaciones por area y la ruta calculada.
class MapaConsultorioRuta extends StatelessWidget {
  final List<MarcadorConsultorioMapa> marcadores;
  final CoordenadaMapa? ubicacionPaciente;
  final CoordenadaMapa? puntoBusqueda;
  final RutaConsultorio? rutaActiva;
  final ValueChanged<String>? alSeleccionarMarcador;
  final ValueChanged<LatLng>? alTocarMapa;
  final ValueChanged<double>? alCambiarZoom;
  final void Function(LatLngBounds limites, bool porUsuario)?
  alCambiarZonaVisible;
  final bool movimientoInicialHabilitado;
  final bool permitirTocarSinAcceso;
  final TileProvider? proveedorTeselas;
  final VoidCallback? alAmpliar;
  final VoidCallback? onMapReady;
  final VoidCallback? alInteractuarConMapa;
  final Widget? superposicionSuperiorIzquierda;
  final double altura;
  final double zoomInicial;
  final CoordenadaMapa? centroInicial;
  final List<CoordenadaMapa> puntosEncuadre;
  final CoordenadaMapa? centroCirculoRadio;
  final double? radioCirculoMetros;
  final int versionEncuadre;
  const MapaConsultorioRuta({
    super.key,
    required this.marcadores,
    this.ubicacionPaciente,
    this.puntoBusqueda,
    this.rutaActiva,
    this.alSeleccionarMarcador,
    this.alTocarMapa,
    this.alCambiarZoom,
    this.alCambiarZonaVisible,
    this.movimientoInicialHabilitado = false,
    this.permitirTocarSinAcceso = false,
    this.proveedorTeselas,
    this.alAmpliar,
    this.onMapReady,
    this.alInteractuarConMapa,
    this.superposicionSuperiorIzquierda,
    this.altura = 220,
    this.zoomInicial = 15,
    this.centroInicial,
    this.puntosEncuadre = const <CoordenadaMapa>[],
    this.centroCirculoRadio,
    this.radioCirculoMetros,
    this.versionEncuadre = 0,
  });

  @override
  Widget build(BuildContext context) {
    final foco =
        marcadores.where((punto) => punto.seleccionado).firstOrNull ??
        marcadores.firstOrNull;
    final centro = centroInicial?.esValida == true
        ? LatLng(centroInicial!.latitud, centroInicial!.longitud)
        : (puntoBusqueda?.esValida == true
              ? LatLng(puntoBusqueda!.latitud, puntoBusqueda!.longitud)
              : (ubicacionPaciente?.esValida == true
                    ? LatLng(
                        ubicacionPaciente!.latitud,
                        ubicacionPaciente!.longitud,
                      )
                    : (foco == null
                          ? const LatLng(
                              ServicioUbicacionConsultorio
                                  .latitudReferenciaRiobamba,
                              ServicioUbicacionConsultorio
                                  .longitudReferenciaRiobamba,
                            )
                          : LatLng(foco.latitud, foco.longitud))));
    return MapaGeoapify(
      centro: centro,
      zoomInicial: zoomInicial,
      versionEncuadre: versionEncuadre,
      altura: altura,
      alTocar: alTocarMapa,
      alCambiarZonaVisible: alCambiarZonaVisible,
      movimientoInicialHabilitado: movimientoInicialHabilitado,
      permitirTocarSinAcceso: permitirTocarSinAcceso,
      proveedorTeselas: proveedorTeselas,
      alAmpliar: alAmpliar,
      onMapReady: onMapReady,
      alInteractuarConMapa: alInteractuarConMapa,
      superposicionSuperiorIzquierda: superposicionSuperiorIzquierda,
      alCambiarZoom: alCambiarZoom,
      ruta: rutaActiva?.esRutaCalleValida == true
          ? rutaActiva!.puntosPolilinea
                .map((punto) => LatLng(punto.latitud, punto.longitud))
                .toList()
          : const [],
      puntosEncuadre: puntosEncuadre
          .where((p) => p.esValida)
          .map((p) => LatLng(p.latitud, p.longitud))
          .toList(growable: false),
      centroCirculoRadio: centroCirculoRadio?.esValida == true
          ? LatLng(centroCirculoRadio!.latitud, centroCirculoRadio!.longitud)
          : null,
      radioCirculoMetros: radioCirculoMetros,
      marcadores: [
        for (final punto in marcadores)
          Marker(
            point: LatLng(punto.latitud, punto.longitud),
            width: punto.esAgrupado
                ? (punto.seleccionado ? 66 : 58)
                : (punto.seleccionado ? 60 : 48),
            height: punto.esAgrupado
                ? (punto.seleccionado ? 68 : 60)
                : (punto.seleccionado ? 68 : 56),
            alignment: Alignment.topCenter,
            child: Semantics(
              label: punto.esAgrupado
                  ? (punto.agrupaMultiplesUbicaciones
                        ? '${punto.cantidadProfesionales} profesionales en ${punto.cantidadUbicaciones} ubicaciones, ${punto.titulo}'
                        : '${punto.cantidadProfesionales} profesionales en esta ubicación')
                  : 'Consultorio de ${punto.titulo}',
              button: true,
              selected: punto.seleccionado,
              excludeSemantics: true,
              child: GestureDetector(
                key: Key('marcadorConsultorio_${punto.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: alSeleccionarMarcador == null
                    ? null
                    : () => alSeleccionarMarcador!(punto.id),
                child: Tooltip(
                  message: '${punto.titulo} • ${punto.subtitulo}',
                  child: punto.esAgrupado
                      ? _MarcadorUbicacionCompartidaMapa(
                          idMarcador: punto.id,
                          cantidadProfesionales: punto.cantidadProfesionales,
                          agrupaMultiplesUbicaciones:
                              punto.agrupaMultiplesUbicaciones,
                          seleccionado: punto.seleccionado,
                        )
                      : _MarcadorFotoProfesional(
                          nombre: punto.titulo,
                          fotoUrl: punto.fotoUrl,
                          seleccionado: punto.seleccionado,
                        ),
                ),
              ),
            ),
          ),
        if (ubicacionPaciente?.esValida == true)
          Marker(
            point: LatLng(
              ubicacionPaciente!.latitud,
              ubicacionPaciente!.longitud,
            ),
            width: 112,
            height: 80,
            alignment: Alignment.topCenter,
            child: const IgnorePointer(child: _MarcadorUbicacionPaciente()),
          ),
        if (puntoBusqueda?.esValida == true)
          Marker(
            point: LatLng(puntoBusqueda!.latitud, puntoBusqueda!.longitud),
            width: 40,
            height: 44,
            alignment: Alignment.topCenter,
            child: IgnorePointer(
              child: Semantics(
                label: 'Punto de búsqueda seleccionado',
                child: Container(
                  key: const Key('marcadorPuntoBusquedaMapa'),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: context.paleta.colorSuperficie,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: context.paleta.colorSecundario,
                      width: 2.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: context.paleta.colorSecundario.withValues(
                          alpha: 0.28,
                        ),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.push_pin_rounded,
                    color: context.paleta.colorSecundario,
                    size: 22,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Avatar circular reutilizable para marcadores y tarjetas del mapa.
class AvatarFotoProfesional extends StatelessWidget {
  final String nombre;
  final String? fotoUrl;
  final double diametro;
  final Color? colorBorde;
  final double anchoBorde;

  const AvatarFotoProfesional({
    super.key,
    required this.nombre,
    this.fotoUrl,
    this.diametro = 44,
    this.colorBorde,
    this.anchoBorde = 1.5,
  });

  String _obtenerIniciales(String texto) {
    final partes = texto
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (partes.isEmpty) return '';
    if (partes.length == 1) return partes.first[0].toUpperCase();
    return '${partes[0][0]}${partes[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final url = fotoUrl?.trim() ?? '';
    final tieneFoto = url.isNotEmpty;
    final iniciales = _obtenerIniciales(nombre);

    Widget respaldo() => Container(
      color: context.paleta.colorLavanda,
      alignment: Alignment.center,
      child: iniciales.isNotEmpty
          ? Text(
              iniciales,
              style: TextStyle(
                fontSize: diametro * 0.34,
                fontWeight: FontWeight.bold,
                color: context.paleta.colorPrincipalOscuro,
              ),
            )
          : Icon(
              Icons.person_rounded,
              size: diametro * 0.54,
              color: context.paleta.colorPrincipal,
            ),
    );

    return Container(
      width: diametro,
      height: diametro,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: context.paleta.colorLavanda,
        border: Border.all(
          color: colorBorde ?? context.paleta.colorBorde,
          width: anchoBorde,
        ),
      ),
      child: ClipOval(
        child: tieneFoto
            ? Image.network(
                url,
                width: diametro,
                height: diametro,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => respaldo(),
              )
            : respaldo(),
      ),
    );
  }
}

class _MarcadorUbicacionPaciente extends StatelessWidget {
  const _MarcadorUbicacionPaciente();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Tu ubicación actual',
      container: true,
      child: Column(
        key: const Key('marcadorOrigenPaciente'),
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: context.paleta.colorPrincipal,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.16),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: const Text(
              'Estás aquí',
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                height: 1.15,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Image.asset(
            'assets/imagenes/mapa/marcador_paciente.png',
            width: 48,
            height: 48,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => Container(
              key: const Key('respaldoMarcadorPaciente'),
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: context.paleta.colorPrincipal,
                border: Border.all(color: Colors.white, width: 2.2),
              ),
              child: const Icon(
                Icons.person_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MarcadorFotoProfesional extends StatelessWidget {
  final String nombre;
  final String? fotoUrl;
  final bool seleccionado;

  const _MarcadorFotoProfesional({
    required this.nombre,
    required this.fotoUrl,
    required this.seleccionado,
  });

  @override
  Widget build(BuildContext context) {
    final diametro = seleccionado ? 46.0 : 36.0;
    final colorBorde = seleccionado
        ? context.paleta.colorPrincipal
        : context.paleta.colorPrincipalOscuro;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: EdgeInsets.all(seleccionado ? 3 : 1),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: seleccionado
                ? context.paleta.colorLavanda.withValues(alpha: 0.9)
                : Colors.transparent,
            boxShadow: [
              BoxShadow(
                color: context.paleta.colorPrincipal.withValues(
                  alpha: seleccionado ? 0.35 : 0.18,
                ),
                blurRadius: seleccionado ? 8 : 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: AvatarFotoProfesional(
            nombre: nombre,
            fotoUrl: fotoUrl,
            diametro: diametro,
            colorBorde: colorBorde,
            anchoBorde: seleccionado ? 3.0 : 2.0,
          ),
        ),
        CustomPaint(
          size: Size(seleccionado ? 14 : 11, seleccionado ? 9 : 7),
          painter: _PuntaMarcadorPainter(color: colorBorde),
        ),
      ],
    );
  }
}

class _MarcadorUbicacionCompartidaMapa extends StatelessWidget {
  final String idMarcador;
  final int cantidadProfesionales;
  final bool agrupaMultiplesUbicaciones;
  final bool seleccionado;

  const _MarcadorUbicacionCompartidaMapa({
    required this.idMarcador,
    required this.cantidadProfesionales,
    required this.agrupaMultiplesUbicaciones,
    required this.seleccionado,
  });

  @override
  Widget build(BuildContext context) {
    final textoCantidad = '$cantidadProfesionales';
    final anchoCaja = seleccionado ? 66.0 : 58.0;
    final altoCaja = seleccionado ? 58.0 : 52.0;
    final radioEsquina = seleccionado ? 15.0 : 13.0;
    final colorBase = agrupaMultiplesUbicaciones
        ? context.paleta.colorPrincipalOscuro
        : context.paleta.colorPrincipal;
    final coloresGradiente = agrupaMultiplesUbicaciones
        ? (seleccionado
              ? <Color>[
                  Color.lerp(
                    context.paleta.colorPrincipal,
                    Colors.white,
                    0.22,
                  )!,
                  context.paleta.colorPrincipalOscuro,
                ]
              : <Color>[
                  Color.lerp(
                    context.paleta.colorPrincipal,
                    Colors.white,
                    0.12,
                  )!,
                  context.paleta.colorPrincipalOscuro,
                ])
        : (seleccionado
              ? <Color>[
                  Color.lerp(
                    context.paleta.colorPrincipal,
                    Colors.white,
                    0.34,
                  )!,
                  context.paleta.colorPrincipal,
                ]
              : <Color>[
                  Color.lerp(
                    context.paleta.colorPrincipal,
                    Colors.white,
                    0.24,
                  )!,
                  context.paleta.colorPrincipal,
                ]);

    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        SizedBox(
          width: anchoCaja,
          height: altoCaja,
          child: Stack(
            children: [
              Positioned(
                left: 4,
                top: 6,
                right: 8,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: coloresGradiente,
                    ),
                    borderRadius: BorderRadius.circular(radioEsquina),
                    border: Border.all(
                      color: Colors.white,
                      width: seleccionado ? 2.6 : 2.1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: context.paleta.colorPrincipalOscuro.withValues(
                          alpha: seleccionado ? 0.34 : 0.22,
                        ),
                        blurRadius: seleccionado ? 10 : 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.groups_rounded,
                    key: Key('iconoUbicacionCompartida_$idMarcador'),
                    color: Colors.white,
                    size: seleccionado ? 27 : 23,
                  ),
                ),
              ),
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  key: Key('burbujaContadorUbicacion_$idMarcador'),
                  constraints: const BoxConstraints(
                    minWidth: 22,
                    minHeight: 22,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: context.paleta.colorPrincipalOscuro,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: Colors.white, width: 1.8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Text(
                    textoCantidad,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: textoCantidad.length >= 3 ? 10.0 : 11.5,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        CustomPaint(
          size: Size(seleccionado ? 14 : 12, seleccionado ? 8 : 6),
          painter: _PuntaMarcadorPainter(color: colorBase),
        ),
      ],
    );
  }
}

class _PuntaMarcadorPainter extends CustomPainter {
  final Color color;
  const _PuntaMarcadorPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final path = ui.Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _PuntaMarcadorPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Panel interactivo reutilizable que muestra el selector de transporte,
/// el boton para calcular ruta, el resultado destacado y el manejo de errores.
class PanelResultadoRutaConsultorio extends StatelessWidget {
  final ControladorRutaConsultorio controlador;
  final VoidCallback alSolicitarRuta;
  final Key? claveBotonCalcular;
  final VoidCallback? alVerPerfil;

  const PanelResultadoRutaConsultorio({
    super.key,
    required this.controlador,
    required this.alSolicitarRuta,
    this.claveBotonCalcular,
    this.alVerPerfil,
  });

  @override
  Widget build(BuildContext context) {
    final ruta = controlador.ruta;
    final mensaje = controlador.mensajeEstado;

    final paleta = TemaPsicobloom.paleta(context);
    final botonCalcular = alVerPerfil != null
        ? LayoutBuilder(
            builder: (context, constraints) {
              final textoEscalado = MediaQuery.textScalerOf(context).scale(13);
              final apilar = constraints.maxWidth < 250 || textoEscalado > 16.5;
              final botonPerfil = OutlinedButton(
                key: const Key('botonVerPerfilMapa'),
                onPressed: alVerPerfil,
                style: OutlinedButton.styleFrom(
                  backgroundColor: paleta.colorLavanda.withValues(alpha: 0.45),
                  foregroundColor: paleta.colorPrincipalOscuro,
                  side: BorderSide(
                    color: paleta.colorPrincipal.withValues(alpha: 0.4),
                  ),
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: const StadiumBorder(),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        context.tr('Ver perfil', 'View profile'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Icon(Icons.arrow_forward_rounded, size: 15),
                  ],
                ),
              );
              final botonRuta = ElevatedButton.icon(
                key:
                    claveBotonCalcular ??
                    const Key('botonCalcularRutaConsultorio'),
                onPressed: controlador.estaCalculando ? null : alSolicitarRuta,
                style: ElevatedButton.styleFrom(
                  backgroundColor: paleta.colorPrincipal,
                  foregroundColor: paleta.colorSobrePrincipal,
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: const StadiumBorder(),
                  elevation: 0,
                ),
                icon: controlador.estaCalculando
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.directions_outlined, size: 17),
                label: Text(
                  controlador.estaCalculando
                      ? 'Calculando...'
                      : ruta != null
                      ? 'Actualizar ruta'
                      : 'Cómo llegar',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
              if (apilar) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [botonPerfil, const SizedBox(height: 8), botonRuta],
                );
              }
              return Row(
                children: [
                  Expanded(child: botonPerfil),
                  const SizedBox(width: 8),
                  Expanded(child: botonRuta),
                ],
              );
            },
          )
        : OutlinedButton.icon(
            key:
                claveBotonCalcular ?? const Key('botonCalcularRutaConsultorio'),
            onPressed: controlador.estaCalculando ? null : alSolicitarRuta,
            icon: controlador.estaCalculando
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: context.paleta.colorPrincipal,
                    ),
                  )
                : Icon(
                    controlador.medioTransporte == MedioTransporte.auto
                        ? Icons.directions_car_outlined
                        : Icons.directions_walk,
                    size: 18,
                  ),
            label: Text(
              controlador.estaCalculando
                  ? 'Calculando ruta hacia el consultorio...'
                  : ruta != null
                  ? 'Actualizar ruta desde mi ubicación'
                  : 'Cómo llegar (calcular ruta, distancia y tiempo)',
            ),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final medio in MedioTransporte.values)
              ChoiceChip(
                key: Key('transporte_${medio.valorApi}'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                selectedColor: context.paleta.colorPrincipal,
                backgroundColor: medio == MedioTransporte.auto
                    ? context.paleta.colorMenta.withValues(alpha: 0.6)
                    : context.paleta.colorLavanda.withValues(alpha: 0.6),
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: controlador.medioTransporte == medio
                      ? Colors.white
                      : context.paleta.colorTexto,
                ),
                avatar: Icon(
                  medio == MedioTransporte.auto
                      ? Icons.directions_car_outlined
                      : Icons.directions_walk,
                  size: 18,
                  color: controlador.medioTransporte == medio
                      ? Colors.white
                      : context.paleta.colorTexto,
                ),
                label: Text(medio.etiqueta),
                selected: controlador.medioTransporte == medio,
                onSelected: controlador.estaCalculando
                    ? null
                    : (_) {
                        if (controlador.cambiarMedioTransporte(medio)) {
                          alSolicitarRuta();
                        }
                      },
              ),
          ],
        ),
        if (ruta != null &&
            controlador.estado == EstadoCalculoRuta.rutaObtenida) ...[
          const SizedBox(height: 10),
          Container(
            key: const Key('tarjetaResumenRutaConsultorio'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.paleta.colorLavanda.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: context.paleta.colorPrincipal.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: context.paleta.colorSuperficie,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    ruta.medioTransporte == MedioTransporte.auto
                        ? Icons.directions_car_rounded
                        : Icons.directions_walk_rounded,
                    color: context.paleta.colorPrincipal,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${ruta.medioTransporte.etiqueta} · ${ruta.tiempoEstimadoTexto}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: context.paleta.colorTexto,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Recorrido: ${ruta.distanciaTexto}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: context.paleta.colorTexto,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        ruta.avisoNaturalezaTiempo,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: context.paleta.colorTextoSecundario,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        botonCalcular,
        if (mensaje != null && mensaje.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            key: const Key('avisoErrorRutaConsultorio'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.paleta.colorFondoAdvertencia,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: context.paleta.colorAdvertencia.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: context.paleta.colorAdvertencia,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    mensaje,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: context.paleta.colorTexto,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
