import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:boom/modulos/paciente/componentes/mapa_consultorio_ruta.dart';
import 'package:boom/nucleo/componentes/mapa_geoapify.dart';

class _TeselasPrueba extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
        ),
      );
}

void main() {
  testWidgets(
    'Selecciona coordenadas con proyeccion real y muestra atribuciones',
    (probador) async {
      LatLng? elegido;
      await probador.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MapaGeoapify(
              centro: const LatLng(-1.67098, -78.64712),
              altura: 300,
              proveedorTeselas: _TeselasPrueba(),
              alTocar: (punto) => elegido = punto,
            ),
          ),
        ),
      );
      await probador.pumpAndSettle();
      await probador.tapAt(
        probador.getCenter(find.byKey(const Key('mapaGeoapify'))),
      );
      // El mapa distingue el toque simple del doble toque para acercar.
      await probador.pump(const Duration(milliseconds: 500));
      await probador.pumpAndSettle();
      expect(elegido, isNotNull);
      expect(elegido!.latitude, closeTo(-1.67098, 0.002));
      expect(elegido!.longitude, closeTo(-78.64712, 0.002));
      expect(find.text('Powered by Geoapify'), findsOneWidget);
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
      expect(probador.takeException(), isNull);
      await probador.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('Desplazar la ficha no mueve el mapa bloqueado', (
    probador,
  ) async {
    await probador.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            key: const Key('listaPruebaMapa'),
            children: [
              const SizedBox(height: 80),
              MapaGeoapify(
                centro: const LatLng(-1.67098, -78.64712),
                altura: 300,
                proveedorTeselas: _TeselasPrueba(),
              ),
              const SizedBox(height: 900),
            ],
          ),
        ),
      ),
    );
    await probador.pumpAndSettle();
    final mapa = find.byKey(const Key('mapaGeoapify'));
    final camara = probador.widget<FlutterMap>(mapa).mapController!;
    final centroAntes = camara.camera.center;
    await probador.drag(mapa, const Offset(0, -100));
    await probador.pumpAndSettle();
    final lista = find
        .descendant(
          of: find.byKey(const Key('listaPruebaMapa')),
          matching: find.byType(Scrollable),
        )
        .first;
    expect(
      probador.state<ScrollableState>(lista).position.pixels,
      greaterThan(0),
    );
    expect(
      camara.camera.center.latitude,
      closeTo(centroAntes.latitude, 0.000001),
    );
    expect(
      camara.camera.center.longitude,
      closeTo(centroAntes.longitude, 0.000001),
    );
    expect(probador.takeException(), isNull);
    await probador.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Centrar mapa encuadra toda la ruta despues de actualizarla', (
    probador,
  ) async {
    final proveedor = _TeselasPrueba();
    const ruta = [
      LatLng(-1.67275, -78.64830),
      LatLng(-1.67000, -78.65000),
      LatLng(-1.65000, -78.67000),
    ];
    Widget pantalla(List<LatLng> puntos) => MaterialApp(
      home: Scaffold(
        body: MapaGeoapify(
          centro: ruta.first,
          altura: 300,
          ruta: puntos,
          proveedorTeselas: proveedor,
        ),
      ),
    );
    await probador.pumpWidget(pantalla(const []));
    await probador.pumpAndSettle();
    await probador.pumpWidget(pantalla(ruta));
    await probador.pumpAndSettle();
    final camara = probador
        .widget<FlutterMap>(find.byKey(const Key('mapaGeoapify')))
        .mapController!;
    expect(camara.camera.visibleBounds.contains(ruta.first), isTrue);
    expect(camara.camera.visibleBounds.contains(ruta.last), isTrue);
    expect(find.byType(PolylineLayer), findsOneWidget);
    await probador.tap(find.byTooltip('Centrar mapa'));
    await probador.pumpAndSettle();
    expect(camara.camera.visibleBounds.contains(ruta.first), isTrue);
    expect(camara.camera.visibleBounds.contains(ruta.last), isTrue);
    expect(probador.takeException(), isNull);
    await probador.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Marcadores de ubicacion compartida muestran icono groups, burbuja con 2, 30 y 100 sin desbordar, responden al toque en icono y burbuja y se diferencian de grupos por cercania',
    (probador) async {
      final handleSemantica = probador.ensureSemantics();
      final seleccionados = <String>[];
      const marcadores = <MarcadorConsultorioMapa>[
        MarcadorConsultorioMapa(
          id: 'ubic_2',
          titulo: 'Centro Norte',
          subtitulo: '2 profesionales en esta ubicación',
          latitud: -1.67098,
          longitud: -78.64712,
          cantidadProfesionales: 2,
          cantidadUbicaciones: 1,
          agrupaMultiplesUbicaciones: false,
        ),
        MarcadorConsultorioMapa(
          id: 'ubic_30',
          titulo: 'Torre Central',
          subtitulo: '30 profesionales en esta ubicación',
          latitud: -1.66800,
          longitud: -78.64712,
          cantidadProfesionales: 30,
          cantidadUbicaciones: 1,
          agrupaMultiplesUbicaciones: false,
          seleccionado: true,
        ),
        MarcadorConsultorioMapa(
          id: 'ubic_100',
          titulo: 'Edificio Sur',
          subtitulo: '100 profesionales en esta ubicación',
          latitud: -1.67400,
          longitud: -78.64712,
          cantidadProfesionales: 100,
          cantidadUbicaciones: 1,
          agrupaMultiplesUbicaciones: false,
        ),
        MarcadorConsultorioMapa(
          id: 'area_multi',
          titulo: 'Área cercana · Parque Maldonado',
          subtitulo: '8 profesionales en 3 ubicaciones',
          latitud: -1.67098,
          longitud: -78.65100,
          cantidadProfesionales: 8,
          cantidadUbicaciones: 3,
          agrupaMultiplesUbicaciones: true,
        ),
        MarcadorConsultorioMapa(
          id: 'ind_1',
          titulo: 'Dra. Sara Altamirano',
          subtitulo: 'Psicología Clínica',
          latitud: -1.67098,
          longitud: -78.64300,
          cantidadProfesionales: 1,
          cantidadUbicaciones: 1,
          agrupaMultiplesUbicaciones: false,
        ),
      ];

      await probador.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MapaConsultorioRuta(
              altura: 420,
              zoomInicial: 14.5,
              marcadores: marcadores,
              alSeleccionarMarcador: seleccionados.add,
              proveedorTeselas: _TeselasPrueba(),
            ),
          ),
        ),
      );
      await probador.pumpAndSettle();

      // Contadores 2, 30 y 100 visibles junto con Icons.groups_rounded en cada ubicacion compartida.
      for (final caso in <(String, String)>[
        ('ubic_2', '2'),
        ('ubic_30', '30'),
        ('ubic_100', '100'),
      ]) {
        final id = caso.$1;
        final texto = caso.$2;
        expect(find.byKey(Key('iconoUbicacionCompartida_$id')), findsOneWidget);
        expect(find.byKey(Key('burbujaContadorUbicacion_$id')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(Key('burbujaContadorUbicacion_$id')),
            matching: find.text(texto),
          ),
          findsOneWidget,
        );
      }

      // El grupo de multiples ubicaciones tambien usa el diseno con Icons.groups_rounded y burbuja con su cantidad.
      expect(
        find.byKey(const Key('marcadorConsultorio_area_multi')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('iconoUbicacionCompartida_area_multi')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('burbujaContadorUbicacion_area_multi')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('burbujaContadorUbicacion_area_multi')),
          matching: find.text('8'),
        ),
        findsOneWidget,
      );

      // Descripciones accesibles diferenciadas.
      expect(
        find.bySemanticsLabel('30 profesionales en esta ubicación'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          '8 profesionales en 3 ubicaciones, Área cercana · Parque Maldonado',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Consultorio de Dra. Sara Altamirano'),
        findsOneWidget,
      );

      // Pulsacion tanto sobre el icono como sobre la burbuja del marcador de 100 y 30.
      await probador.tap(
        find.byKey(const Key('iconoUbicacionCompartida_ubic_100')),
      );
      await probador.pumpAndSettle();
      await probador.tap(
        find.byKey(const Key('burbujaContadorUbicacion_ubic_100')),
      );
      await probador.pumpAndSettle();
      await probador.tap(
        find.byKey(const Key('burbujaContadorUbicacion_ubic_30')),
      );
      await probador.pumpAndSettle();

      expect(seleccionados, <String>['ubic_100', 'ubic_100', 'ubic_30']);
      expect(probador.takeException(), isNull);
      await probador.pumpWidget(const SizedBox.shrink());
      handleSemantica.dispose();
    },
  );
}
