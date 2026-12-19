import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:boom/modelos/filtro_profesional.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/componentes/mapa_consultorio_ruta.dart';
import 'package:boom/modulos/paciente/componentes/panel_profesionales_area_mapa.dart';
import 'package:boom/modulos/paciente/componentes/tarjeta_profesional.dart';
import 'package:boom/modulos/paciente/controladores/gestor_favoritos.dart';
import 'package:boom/modulos/paciente/modelos/area_mapa_profesionales.dart';
import 'package:boom/modulos/paciente/modelos/ruta_consultorio.dart';
import 'package:boom/modulos/paciente/servicios/servicio_favoritos_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_rutas_consultorio.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_mapa_profesionales.dart';
import 'package:boom/modulos/profesional/servicios/servicio_ubicacion_consultorio.dart';
import 'package:boom/nucleo/servicios/servicio_geoapify.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/repositorios/repositorio_profesionales.dart';
import 'package:boom/repositorios/repositorio_profesionales_simulado.dart';

class _RepositorioConError implements RepositorioProfesionales {
  bool fallar = true;
  List<Profesional> profesionalesRespaldo;

  _RepositorioConError({required this.profesionalesRespaldo});

  @override
  Future<List<Profesional>> obtenerProfesionales() async {
    if (fallar) {
      throw Exception('PostgrestException: internal technical detail 42P01');
    }
    return profesionalesRespaldo;
  }

  @override
  Future<List<Profesional>> buscarProfesionales(FiltroProfesional filtro) =>
      obtenerProfesionales();

  @override
  Future<Profesional?> obtenerProfesionalPorId(String id) async => null;

  @override
  Future<List<String>> obtenerDisponibilidades() async => const ['Todas'];

  @override
  Future<List<String>> obtenerEspecialidades() async => const ['Todas'];

  @override
  Future<List<String>> obtenerModalidades() async => const ['Todas'];
}

class _ServicioFavoritosMapaSimulado extends ServicioFavoritosPaciente {
  final Set<String> _ids = <String>{};

  @override
  bool get tieneBackendDisponible => true;

  @override
  String? obtenerUsuarioActualId() => 'pac-mapa-1';

  @override
  Future<List<RegistroFavoritoPaciente>> listarFavoritos() async {
    return _ids
        .map((id) => RegistroFavoritoPaciente(idProfesional: id))
        .toList(growable: false);
  }

  @override
  Future<RegistroFavoritoPaciente> agregarFavorito(String idProfesional) async {
    _ids.add(idProfesional);
    return RegistroFavoritoPaciente(idProfesional: idProfesional);
  }

  @override
  Future<RegistroFavoritoPaciente> quitarFavorito(String idProfesional) async {
    _ids.remove(idProfesional);
    return RegistroFavoritoPaciente(idProfesional: idProfesional);
  }
}

void main() {
  const profesionalesAprobadosPrueba = [
    Profesional(
      id: 'prof-1',
      nombre: 'Dra. Valeria Andrade',
      especialidad: 'Psicología Clínica',
      especialidades: ['Psicología Clínica', 'Terapia Cognitiva'],
      modalidad: 'Presencial',
      descripcion: 'Atención clínica integral en Riobamba.',
      servicios: 'Psicoterapia individual, Evaluación psicológica',
      disponibilidadTexto: 'Consulta disponible',
      distanciaTexto: '1.2 km',
      direccionConsultorio: 'Av. Daniel León Borja y Lavalle, Riobamba',
      latitud: -1.6685,
      longitud: -78.6512,
    ),
    Profesional(
      id: 'prof-2',
      nombre: 'Dr. Mateo Salazar',
      especialidad: 'Psicología Familiar',
      especialidades: ['Psicología Familiar'],
      modalidad: 'Híbrida',
      descripcion: 'Orientación familiar y de pareja.',
      servicios: 'Terapia familiar',
      disponibilidadTexto: 'Consulta disponible',
      distanciaTexto: '2.0 km',
      direccionConsultorio: 'Calle Primera Constituyente, Riobamba',
      latitud: -1.6710,
      longitud: -78.6475,
    ),
  ];

  setUp(() {
    GestorFavoritos.instancia.limpiar();
    GestorFavoritos.instancia.restablecerServicio();
  });

  tearDown(() {
    GestorFavoritos.instancia.limpiar();
    GestorFavoritos.instancia.restablecerServicio();
  });

  testWidgets(
    'Al entrar no muestra nombres ni ficha ni listado duplicado, y al tocar una ubicacion individual abre el panel y su perfil',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final repositorio = RepositorioProfesionalesSimulado(
        fuenteDatos: profesionalesAprobadosPrueba,
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(repositorio: repositorio),
        ),
      );
      await probador.pumpAndSettle();

      // A. Encabezado e indicador inicial
      expect(find.byKey(const Key('bannerMapaProfesionales')), findsOneWidget);
      expect(find.text('Encuentra atención cerca de ti'), findsOneWidget);
      expect(find.byKey(const Key('areaPreliminarMapa')), findsOneWidget);
      expect(find.byKey(const Key('franjaResultadosMapa')), findsNothing);
      expect(find.byKey(const Key('botonAmpliarMapa')), findsOneWidget);
      expect(
        find.text('Toca un punto del mapa para ver quién atiende ahí.'),
        findsOneWidget,
      );

      // B. Sin carrusel horizontal, sin listado duplicado y sin ficha preseleccionada
      expect(find.byType(TarjetaProfesional), findsNothing);
      expect(find.text('Profesionales disponibles'), findsNothing);
      expect(find.byKey(const Key('tarjetaSelectorMapa_prof-1')), findsNothing);
      expect(
        find.byKey(const Key('tarjetaProfesionalSeleccionadoMapa')),
        findsNothing,
      );
      expect(find.text('Dra. Valeria Andrade'), findsNothing);
      expect(find.text('Dr. Mateo Salazar'), findsNothing);

      // C. Tocar ubicacion individual abre el panel con el profesional y sin buscador (<= 5)
      await probador.tap(find.byKey(const Key('marcadorConsultorio_prof-1')));
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('panelProfesionalesAreaMapa')),
        findsOneWidget,
      );
      expect(find.text('1 profesional'), findsOneWidget);
      expect(find.byKey(const Key('buscadorPanelAreaMapa')), findsNothing);
      expect(find.text('Dra. Valeria Andrade'), findsOneWidget);
      // Un unico control de favorito por profesional en la fila del panel.
      expect(find.byKey(const Key('botonFavoritoArea_prof-1')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('itemProfesionalArea_prof-1')),
          matching: find.byType(BotonFavoritoProfesional),
        ),
        findsOneWidget,
      );

      // D. Barra de navegacion inferior conservada
      await probador.tap(find.byKey(const Key('botonCerrarPanelAreaMapa')));
      await probador.pumpAndSettle();
      expect(find.text('Inicio'), findsOneWidget);
      expect(find.text('Buscar'), findsOneWidget);
      expect(find.text('Mapa'), findsOneWidget);
      expect(find.text('Citas'), findsOneWidget);
      expect(find.text('Perfil'), findsOneWidget);

      // E. Volver a abrir y entrar al perfil publico
      await probador.tap(find.byKey(const Key('marcadorConsultorio_prof-1')));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonVerPerfilArea_prof-1')));
      await probador.pumpAndSettle();

      expect(find.text('Perfil del profesional'), findsOneWidget);
      expect(
        find.text('Atención clínica integral en Riobamba.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'PantallaMapaProfesionales muestra estado vacio amigable cuando no hay profesionales aprobados',
    (WidgetTester probador) async {
      final repositorioVacio = RepositorioProfesionalesSimulado(
        fuenteDatos: const <Profesional>[],
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(repositorio: repositorioVacio),
        ),
      );
      await probador.pumpAndSettle();

      expect(
        find.text('Por ahora no hay profesionales disponibles para mostrar.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'PantallaMapaProfesionales oculta detalles tecnicos ante un error y permite reintentar',
    (WidgetTester probador) async {
      final repositorioError = _RepositorioConError(
        profesionalesRespaldo: profesionalesAprobadosPrueba,
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(repositorio: repositorioError),
        ),
      );
      await probador.pumpAndSettle();

      expect(
        find.textContaining(
          'No pudimos cargar los profesionales. Inténtalo otra vez.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('PostgrestException'), findsNothing);
      expect(find.text('Volver a intentar'), findsOneWidget);

      repositorioError.fallar = false;
      await probador.ensureVisible(find.text('Volver a intentar'));
      await probador.pumpAndSettle();
      await probador.tap(find.text('Volver a intentar'));
      await probador.pumpAndSettle();

      expect(find.byKey(const Key('franjaResultadosMapa')), findsNothing);
      expect(
        find.text('Toca un punto del mapa para ver quién atiende ahí.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Permite seleccionar profesional, guardar en favoritos, calcular ruta en auto/caminando, limpiar al cambiar y ampliar mapa',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final servicioFavoritos = _ServicioFavoritosMapaSimulado();
      GestorFavoritos.instancia.configurarServicioParaPruebas(
        servicioFavoritos,
      );

      final modosSolicitados = <String>[];
      final repositorio = RepositorioProfesionalesSimulado(
        fuenteDatos: profesionalesAprobadosPrueba,
      );
      final servicioUbicacion = _ServicioUbicacionPacientePrueba();
      final servicioRutas = ServicioRutasConsultorio(
        invocadorPorTransporte:
            ({
              required origenLatitud,
              required origenLongitud,
              required destinoLatitud,
              required destinoLongitud,
              required medioTransporte,
            }) async {
              modosSolicitados.add(medioTransporte);
              return <String, dynamic>{
                'puntosRuta': <Map<String, double>>[
                  {'latitud': origenLatitud, 'longitud': origenLongitud},
                  {'latitud': -1.6698, 'longitud': -78.6495},
                  {'latitud': destinoLatitud, 'longitud': destinoLongitud},
                ],
                'distanciaMetros': 1450.0,
                'duracionEstimadaSegundos': medioTransporte == 'caminando'
                    ? 900
                    : 310,
                'incluyeTraficoTiempoReal': false,
                'proveedor': 'openrouteservice',
                'medioTransporte': medioTransporte,
              };
            },
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: repositorio,
            servicioUbicacion: servicioUbicacion,
            servicioRutas: servicioRutas,
          ),
        ),
      );
      await probador.pumpAndSettle();

      // Al iniciar no hay calculos de ruta ni ficha detallada.
      expect(modosSolicitados, isEmpty);
      expect(
        find.byKey(const Key('tarjetaProfesionalSeleccionadoMapa')),
        findsNothing,
      );

      // 1. Tocar marcador 1 abre el panel y muestra iniciales DV ante foto ausente.
      await probador.tap(find.byKey(const Key('marcadorConsultorio_prof-1')));
      await probador.pumpAndSettle();
      expect(find.text('DV'), findsWidgets);

      // Elegir explicitamente a prof-1 abre su ficha detallada sin calcular ruta aun.
      await probador.tap(find.byKey(const Key('itemProfesionalArea_prof-1')));
      await probador.pumpAndSettle();
      expect(modosSolicitados, isEmpty);
      expect(
        find.byKey(const Key('tarjetaProfesionalSeleccionadoMapa')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('tarjetaProfesionalSeleccionadoMapa')),
          matching: find.text('Dra. Valeria Andrade'),
        ),
        findsOneWidget,
      );

      // 2. Guardar en favoritos desde la ficha seleccionada.
      final botonFavorito = find.byKey(const Key('botonFavorito_prof-1'));
      await probador.ensureVisible(botonFavorito);
      await probador.pumpAndSettle();
      await probador.tap(botonFavorito);
      await probador.pumpAndSettle();
      expect(
        find.text('Guardado en tus profesionales favoritos'),
        findsOneWidget,
      );
      expect(GestorFavoritos.instancia.esFavorito('prof-1'), isTrue);

      // 3. Calcular ruta explicita en auto y cambiar a caminando.
      final botonRuta = find.byKey(const Key('botonCalcularRutaMapa'));
      await probador.ensureVisible(botonRuta);
      await probador.pumpAndSettle();
      await probador.tap(botonRuta.hitTestable());
      await probador.pumpAndSettle();

      expect(modosSolicitados, <String>['auto']);
      expect(find.text('En auto · 6 min aprox.'), findsOneWidget);
      expect(find.text('Recorrido: 1.5 km'), findsOneWidget);
      expect(
        find.text(
          'Tiempo estimado según la vía (no incluye tráfico en tiempo real).',
        ),
        findsOneWidget,
      );

      await probador.tap(find.byKey(const Key('transporte_caminando')));
      await probador.pumpAndSettle();
      expect(modosSolicitados, <String>['auto', 'caminando']);
      expect(find.text('Caminando · 15 min aprox.'), findsOneWidget);

      // 4. Cambiar a prof-2 desde su ubicacion limpia la ruta anterior y actualiza la ficha.
      final marcadorProf2 = find.byKey(const Key('marcadorConsultorio_prof-2'));
      await probador.ensureVisible(marcadorProf2);
      await probador.pumpAndSettle();
      await probador.tap(marcadorProf2);
      await probador.pumpAndSettle();
      expect(find.text('DM'), findsWidgets);
      await probador.tap(find.byKey(const Key('itemProfesionalArea_prof-2')));
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('tarjetaResumenRutaConsultorio')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('tarjetaProfesionalSeleccionadoMapa')),
          matching: find.text('Dr. Mateo Salazar'),
        ),
        findsOneWidget,
      );

      // 5. Abrir mapa ampliado conserva la seleccion, muestra Ver perfil/Como llegar y atribuciones.
      final botonAmpliar = find.byKey(const Key('botonAmpliarMapa'));
      await probador.ensureVisible(botonAmpliar);
      await probador.pumpAndSettle();
      await probador.tap(botonAmpliar);
      await probador.pumpAndSettle();

      expect(find.byKey(const Key('vistaMapaAmpliado')), findsOneWidget);
      expect(
        find.byKey(const Key('botonVerPerfilMapaAmpliado')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('botonCalcularRutaMapaAmpliado')),
        findsOneWidget,
      );
      expect(find.text('Powered by Geoapify'), findsOneWidget);
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);

      await probador.tap(find.byKey(const Key('botonCerrarMapaAmpliado')));
      await probador.pumpAndSettle();
      expect(find.byKey(const Key('vistaMapaAmpliado')), findsNothing);
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Con 30 profesionales en una ubicacion: no satura el mapa, busca sin tildes/mayusculas, limpia filtros y llega hasta el ultimo',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final treintaProfesionales = List<Profesional>.generate(30, (indice) {
        final numero = 30 - indice;
        final numeroTexto = numero.toString().padLeft(2, '0');
        final esInfantil = numero == 17;
        return Profesional(
          id: 'ed-prof-$numeroTexto',
          nombre: esInfantil
              ? 'Dra. Sofía Núñez $numeroTexto'
              : 'Especialista $numeroTexto',
          especialidad: esInfantil
              ? 'Psicología Infantil'
              : 'Psicología Clínica',
          especialidades: esInfantil
              ? const ['Psicología Infantil']
              : const ['Psicología Clínica'],
          modalidad: 'Presencial',
          descripcion: 'Perfil detallado del profesional $numeroTexto.',
          disponibilidadTexto: 'Consulta disponible',
          distanciaTexto: 'Centro de Salud Borja',
          direccionConsultorio:
              'Av. Daniel León Borja 450, Cons. $numeroTexto, Riobamba',
          latitud: -1.66850,
          longitud: -78.65120,
        );
      });

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: treintaProfesionales,
            ),
            servicioUbicacion: _ServicioUbicacionPacientePrueba(),
          ),
        ),
      );
      await probador.pumpAndSettle();

      // Al entrar: sin nombres ni 30 tarjetas en la pantalla principal.
      expect(find.byKey(const Key('franjaResultadosMapa')), findsNothing);
      expect(
        find.text('Toca un punto del mapa para ver quién atiende ahí.'),
        findsOneWidget,
      );
      expect(find.byType(TarjetaProfesional), findsNothing);
      expect(find.text('Especialista 01'), findsNothing);
      expect(find.text('Especialista 30'), findsNothing);

      final marcador30 = find.byKey(
        const Key('marcadorConsultorio_ubicacion_-1.66850_-78.65120'),
      );
      expect(
        find.descendant(of: marcador30, matching: find.text('30')),
        findsOneWidget,
      );

      // Tocar la ubicacion abre el panel con 30 profesionales y buscador local (> 5).
      await probador.tap(marcador30);
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('panelProfesionalesAreaMapa')),
        findsOneWidget,
      );
      expect(find.text('30 profesionales'), findsOneWidget);
      expect(find.textContaining('Ver más'), findsNothing);
      expect(find.byKey(const Key('buscadorPanelAreaMapa')), findsOneWidget);

      // Buscar por nombre ignorando mayusculas y tildes ("sofia nunez").
      await probador.enterText(
        find.byKey(const Key('buscadorPanelAreaMapa')),
        'SOFIA NUNEZ',
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('conteoFiltradoPanelAreaMapa')),
        findsOneWidget,
      );
      expect(find.text('Mostrando 1 de 30 profesionales'), findsOneWidget);
      expect(find.text('Dra. Sofía Núñez 17'), findsOneWidget);

      // Buscar por especialidad sin tildes ("INFANTIL").
      await probador.enterText(
        find.byKey(const Key('buscadorPanelAreaMapa')),
        'infantil',
      );
      await probador.pumpAndSettle();
      expect(find.text('Mostrando 1 de 30 profesionales'), findsOneWidget);

      // Cero coincidencias y boton Limpiar busqueda.
      await probador.enterText(
        find.byKey(const Key('buscadorPanelAreaMapa')),
        'inexistente_xyz',
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('estadoVacioBusquedaPanelAreaMapa')),
        findsOneWidget,
      );
      expect(find.text('Mostrando 0 de 30 profesionales'), findsOneWidget);
      expect(
        find.text(
          'No encontramos coincidencias. Prueba con otro nombre o especialidad.',
        ),
        findsOneWidget,
      );

      await probador.tap(find.byKey(const Key('limpiarBusquedaPanelAreaMapa')));
      await probador.pumpAndSettle();
      expect(find.text('30 profesionales'), findsOneWidget);
      expect(
        find.byKey(const Key('conteoFiltradoPanelAreaMapa')),
        findsNothing,
      );

      // Desplazar hasta el ultimo (#30) y abrir su perfil.
      final listaPanel = find.descendant(
        of: find.byKey(const Key('listaProfesionalesAreaMapa')),
        matching: find.byType(Scrollable),
      );
      final ultimo = find.byKey(const Key('itemProfesionalArea_ed-prof-30'));
      await probador.scrollUntilVisible(
        ultimo,
        280,
        scrollable: listaPanel,
        maxScrolls: 45,
      );
      await probador.pumpAndSettle();
      expect(ultimo, findsOneWidget);

      final botonPerfil30 = find.byKey(
        const Key('botonVerPerfilArea_ed-prof-30'),
      );
      await probador.ensureVisible(botonPerfil30);
      await probador.pumpAndSettle();
      await probador.tap(botonPerfil30);
      await probador.pumpAndSettle();

      expect(find.text('Perfil del profesional'), findsOneWidget);
      expect(find.text('Perfil detallado del profesional 30.'), findsOneWidget);
    },
  );

  testWidgets(
    'El panel se adapta sin desbordamientos a pantallas pequenas y teclado abierto',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(720, 1280);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final lista = List<Profesional>.generate(
        10,
        (i) => Profesional(
          id: 'small-$i',
          nombre: 'Profesional $i',
          especialidad: 'Psicología Clínica',
          especialidades: const ['Psicología Clínica'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Consulta disponible',
          distanciaTexto: '0.5 km',
          direccionConsultorio: 'Av. Central $i, Riobamba',
          latitud: -1.6700,
          longitud: -78.6500,
        ),
      );

      final area = AreaMapaProfesionales(
        id: 'ubicacion_small',
        titulo: 'Av. Central, Riobamba',
        latitud: -1.6700,
        longitud: -78.6500,
        ubicaciones: [
          UbicacionProfesionalesMapa(
            id: 'u_small',
            titulo: 'Av. Central, Riobamba',
            direccionNormalizada: 'av central riobamba',
            latitud: -1.6700,
            longitud: -78.6500,
            profesionales: lista,
          ),
        ],
        profesionales: lista,
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 560),
              viewInsets: EdgeInsets.only(bottom: 240),
            ),
            child: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: PanelProfesionalesAreaMapa(
                  area: area,
                  alVerPerfil: (_) {},
                  alComoLlegar: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('panelProfesionalesAreaMapa')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('buscadorPanelAreaMapa')), findsOneWidget);
      await probador.enterText(
        find.byKey(const Key('buscadorPanelAreaMapa')),
        'inexistente',
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('estadoVacioBusquedaPanelAreaMapa')),
        findsOneWidget,
      );
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Soporta 50 profesionales en una ubicacion con scroll diferido y sin ubicacion del paciente',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(820, 1800);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final cincuentaProfesionales = List<Profesional>.generate(50, (i) {
        final codigo = (50 - i).toString().padLeft(2, '0');
        return Profesional(
          id: 'p50-$codigo',
          nombre: 'Psicólogo $codigo',
          especialidad: 'Psicología Familiar',
          especialidades: const ['Psicología Familiar'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Consulta disponible',
          distanciaTexto: 'Centro Médico Riobamba',
          direccionConsultorio: 'Centro Médico Riobamba, Of. $codigo',
          latitud: -1.67120,
          longitud: -78.64810,
        );
      });

      final servicioSinPermiso = _ServicioUbicacionRechazadaPrueba();
      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: cincuentaProfesionales,
            ),
            servicioUbicacion: servicioSinPermiso,
          ),
        ),
      );
      await probador.pumpAndSettle();

      expect(servicioSinPermiso.cantidadConsultas, 1);
      expect(find.byKey(const Key('franjaResultadosMapa')), findsNothing);

      final marcador50 = find.byKey(
        const Key('marcadorConsultorio_ubicacion_-1.67120_-78.64810'),
      );
      expect(
        find.descendant(of: marcador50, matching: find.text('50')),
        findsOneWidget,
      );

      await probador.tap(marcador50);
      await probador.pumpAndSettle();

      expect(find.text('50 profesionales'), findsOneWidget);
      final listaPanel = find.descendant(
        of: find.byKey(const Key('listaProfesionalesAreaMapa')),
        matching: find.byType(Scrollable),
      );
      final item50 = find.byKey(const Key('itemProfesionalArea_p50-50'));
      await probador.scrollUntilVisible(
        item50,
        360,
        scrollable: listaPanel,
        maxScrolls: 60,
      );
      await probador.pumpAndSettle();
      expect(item50, findsOneWidget);
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Tocar un grupo de multiples ubicaciones acerca el mapa para distinguirlas sin seleccionar profesional',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      const dosUbicacionesCercanas = [
        Profesional(
          id: 'ed-a-1',
          nombre: 'Dra. Beatriz León',
          especialidad: 'Psicología Clínica',
          especialidades: ['Psicología Clínica'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Consulta disponible',
          distanciaTexto: 'Calle Olmedo 100',
          direccionConsultorio: 'Calle Olmedo 100',
          latitud: -1.67000,
          longitud: -78.64700,
        ),
        Profesional(
          id: 'ed-b-1',
          nombre: 'Dr. Andrés Vega',
          especialidad: 'Psicología Educativa',
          especialidades: ['Psicología Educativa'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Consulta disponible',
          distanciaTexto: 'Calle Guayaquil 210',
          direccionConsultorio: 'Calle Guayaquil 210',
          latitud: -1.67080,
          longitud: -78.64700,
        ),
      ];

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: dosUbicacionesCercanas,
            ),
            servicioUbicacion: _ServicioUbicacionPacientePrueba(),
          ),
        ),
      );
      await probador.pumpAndSettle();

      expect(find.byKey(const Key('franjaResultadosMapa')), findsNothing);

      final marcadorGrupo = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key as ValueKey<String>).value.startsWith(
              'marcadorConsultorio_area_',
            ),
      );
      expect(marcadorGrupo, findsOneWidget);

      // Tocar el grupo acerca automaticamente, sin abrir ficha ni panel.
      await probador.tap(marcadorGrupo);
      await probador.pumpAndSettle();

      expect(find.byKey(const Key('panelProfesionalesAreaMapa')), findsNothing);
      expect(
        find.byKey(const Key('tarjetaProfesionalSeleccionadoMapa')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('marcadorConsultorio_ed-a-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('marcadorConsultorio_ed-b-1')),
        findsOneWidget,
      );

      // Ahora tocar una ubicacion individual ya separada abre su panel.
      await probador.tap(find.byKey(const Key('marcadorConsultorio_ed-a-1')));
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('panelProfesionalesAreaMapa')),
        findsOneWidget,
      );
      expect(find.text('Dra. Beatriz León'), findsOneWidget);
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Conserva seleccion al recargar si sigue disponible y limpia seleccion y ruta cuando deja de estarlo',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final repositorio = _RepositorioConError(
        profesionalesRespaldo: profesionalesAprobadosPrueba,
      )..fallar = false;
      final servicioRutas = ServicioRutasConsultorio(
        invocadorFuncionRuta:
            ({
              required origenLatitud,
              required origenLongitud,
              required destinoLatitud,
              required destinoLongitud,
              medioTransporte = 'auto',
            }) async {
              return <String, dynamic>{
                'puntosRuta': <Map<String, double>>[
                  {'latitud': origenLatitud, 'longitud': origenLongitud},
                  {'latitud': destinoLatitud, 'longitud': destinoLongitud},
                ],
                'distanciaMetros': 1000.0,
                'duracionEstimadaSegundos': 180,
                'incluyeTraficoTiempoReal': false,
                'proveedor': 'openrouteservice',
              };
            },
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: repositorio,
            servicioUbicacion: _ServicioUbicacionPacientePrueba(),
            servicioRutas: servicioRutas,
          ),
        ),
      );
      await probador.pumpAndSettle();

      // Seleccionar a prof-1 y calcular ruta.
      await probador.tap(find.byKey(const Key('marcadorConsultorio_prof-1')));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonComoLlegarArea_prof-1')));
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('tarjetaProfesionalSeleccionadoMapa')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('tarjetaResumenRutaConsultorio')),
        findsOneWidget,
      );

      // Primera recarga: prof-1 sigue disponible -> conserva seleccion y ruta.
      await probador.fling(
        find.byType(SingleChildScrollView).first,
        const Offset(0, 350),
        900,
      );
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('tarjetaProfesionalSeleccionadoMapa')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('tarjetaResumenRutaConsultorio')),
        findsOneWidget,
      );

      // Segunda recarga: prof-1 deja de estar disponible -> limpia seleccion y ruta sin elegir a prof-2.
      repositorio.profesionalesRespaldo = [profesionalesAprobadosPrueba[1]];
      await probador.fling(
        find.byType(SingleChildScrollView).first,
        const Offset(0, 350),
        900,
      );
      await probador.pumpAndSettle();

      expect(find.byKey(const Key('franjaResultadosMapa')), findsNothing);
      expect(
        find.byKey(const Key('tarjetaProfesionalSeleccionadoMapa')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('tarjetaResumenRutaConsultorio')),
        findsNothing,
      );
      expect(
        find.text('Toca un punto del mapa para ver quién atiende ahí.'),
        findsOneWidget,
      );
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'No calcula rutas automaticamente y permite pulsar Como llegar desde el panel del area',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      var invocacionesRuta = 0;
      const mismoEdificio = [
        Profesional(
          id: 'ruta-b',
          nombre: 'Dr. Bruno Paz',
          especialidad: 'Psicología Clínica',
          especialidades: ['Psicología Clínica'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Consulta disponible',
          distanciaTexto: 'Edificio Central',
          direccionConsultorio: 'Edificio Central, Cons. 2',
          latitud: -1.66850,
          longitud: -78.65120,
        ),
        Profesional(
          id: 'ruta-a',
          nombre: 'Dra. Alina Cruz',
          especialidad: 'Psicología Familiar',
          especialidades: ['Psicología Familiar'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Consulta disponible',
          distanciaTexto: 'Edificio Central',
          direccionConsultorio: 'Edificio Central, Cons. 1',
          latitud: -1.66850,
          longitud: -78.65120,
        ),
      ];

      final servicioRutas = ServicioRutasConsultorio(
        invocadorFuncionRuta:
            ({
              required origenLatitud,
              required origenLongitud,
              required destinoLatitud,
              required destinoLongitud,
              medioTransporte = 'auto',
            }) async {
              invocacionesRuta++;
              return <String, dynamic>{
                'puntosRuta': <Map<String, double>>[
                  {'latitud': origenLatitud, 'longitud': origenLongitud},
                  {'latitud': -1.6700, 'longitud': -78.6490},
                  {'latitud': destinoLatitud, 'longitud': destinoLongitud},
                ],
                'distanciaMetros': 980.0,
                'duracionEstimadaSegundos': 240,
                'incluyeTraficoTiempoReal': false,
                'proveedor': 'openrouteservice',
              };
            },
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: mismoEdificio,
            ),
            servicioUbicacion: _ServicioUbicacionPacientePrueba(),
            servicioRutas: servicioRutas,
          ),
        ),
      );
      await probador.pumpAndSettle();

      expect(invocacionesRuta, 0);

      final marcador = find.byKey(
        const Key('marcadorConsultorio_ubicacion_-1.66850_-78.65120'),
      );
      await probador.tap(marcador);
      await probador.pumpAndSettle();

      expect(invocacionesRuta, 0);

      await probador.tap(find.byKey(const Key('botonComoLlegarArea_ruta-b')));
      await probador.pumpAndSettle();

      expect(invocacionesRuta, 1);
      expect(
        find.byKey(const Key('tarjetaResumenRutaConsultorio')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('tarjetaProfesionalSeleccionadoMapa')),
          matching: find.text('Dr. Bruno Paz'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Actualiza la ruta reactivamente dentro del mapa ampliado sin duplicar solicitudes',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      var invocacionesRuta = 0;
      const mismoEdificio = [
        Profesional(
          id: 'amp-b',
          nombre: 'Dr. Bruno Paz',
          especialidad: 'Psicología Clínica',
          especialidades: ['Psicología Clínica'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Consulta disponible',
          distanciaTexto: 'Edificio Central',
          direccionConsultorio: 'Edificio Central, Cons. 2',
          latitud: -1.66850,
          longitud: -78.65120,
        ),
        Profesional(
          id: 'amp-a',
          nombre: 'Dra. Alina Cruz',
          especialidad: 'Psicología Familiar',
          especialidades: ['Psicología Familiar'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Consulta disponible',
          distanciaTexto: 'Edificio Central',
          direccionConsultorio: 'Edificio Central, Cons. 1',
          latitud: -1.66850,
          longitud: -78.65120,
        ),
      ];

      final servicioRutas = ServicioRutasConsultorio(
        invocadorPorTransporte:
            ({
              required origenLatitud,
              required origenLongitud,
              required destinoLatitud,
              required destinoLongitud,
              required medioTransporte,
            }) async {
              invocacionesRuta++;
              return <String, dynamic>{
                'puntosRuta': <Map<String, double>>[
                  {'latitud': origenLatitud, 'longitud': origenLongitud},
                  {'latitud': -1.6700, 'longitud': -78.6490},
                  {'latitud': destinoLatitud, 'longitud': destinoLongitud},
                ],
                'distanciaMetros': 980.0,
                'duracionEstimadaSegundos': medioTransporte == 'caminando'
                    ? 720
                    : 240,
                'incluyeTraficoTiempoReal': false,
                'proveedor': 'openrouteservice',
                'medioTransporte': medioTransporte,
              };
            },
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: mismoEdificio,
            ),
            servicioUbicacion: _ServicioUbicacionPacientePrueba(),
            servicioRutas: servicioRutas,
          ),
        ),
      );
      await probador.pumpAndSettle();

      await probador.ensureVisible(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();
      expect(find.byKey(const Key('vistaMapaAmpliado')), findsOneWidget);
      expect(
        find.byKey(const Key('avisoSeleccionMapaAmpliado')),
        findsOneWidget,
      );

      final marcadorAmpliado = find.byKey(
        const Key('marcadorConsultorio_ubicacion_-1.66850_-78.65120'),
      );
      await probador.tap(marcadorAmpliado);
      await probador.pumpAndSettle();

      await probador.tap(find.byKey(const Key('botonComoLlegarArea_amp-b')));
      await probador.pumpAndSettle();

      expect(invocacionesRuta, 1);
      expect(find.byKey(const Key('resumenRutaMapaAmpliado')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('resumenRutaMapaAmpliado')),
          matching: find.text('En auto · 4 min aprox.'),
        ),
        findsOneWidget,
      );

      await probador.tap(find.byKey(const Key('transporteAmpliado_caminando')));
      await probador.pumpAndSettle();
      expect(invocacionesRuta, 2);
      expect(
        find.descendant(
          of: find.byKey(const Key('resumenRutaMapaAmpliado')),
          matching: find.text('Caminando · 12 min aprox.'),
        ),
        findsOneWidget,
      );

      await probador.tap(find.byKey(const Key('botonCerrarMapaAmpliado')));
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('tarjetaResumenRutaConsultorio')),
        findsOneWidget,
      );
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Con permiso de ubicacion denegado no insiste en solicitar permiso y permite buscar en Riobamba',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final servicioSinPermiso = _ServicioUbicacionRechazadaPrueba();
      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: profesionalesAprobadosPrueba,
            ),
            servicioUbicacion: servicioSinPermiso,
          ),
        ),
      );
      await probador.pumpAndSettle();

      expect(servicioSinPermiso.cantidadConsultas, 1);
      expect(
        find.byKey(const Key('encabezadoBusquedaUbicacionMapa')),
        findsOneWidget,
      );
      expect(find.text('¿Dónde te gustaría recibir atención?'), findsOneWidget);
      expect(find.byKey(const Key('marcadorOrigenPaciente')), findsNothing);
      expect(find.byKey(const Key('franjaResultadosMapa')), findsNothing);

      // Pulsar Cerca de mi no vuelve a lanzar el dialogo del sistema.
      await probador.tap(find.byKey(const Key('botonCercaDeMiMapa')));
      await probador.pump();
      await probador.pump(const Duration(milliseconds: 100));
      expect(servicioSinPermiso.cantidadConsultas, 1);
      expect(
        find.textContaining('No tenemos permiso de ubicación.'),
        findsOneWidget,
      );
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Busca direcciones con debounce, descarta respuestas antiguas y mantiene separada la ubicacion real para calcular rutas',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final consultasRecibidas = <String>[];
      final completadores = <String, Completer<List<DireccionGeoapify>>>{};
      final origenesRuta = <LatLng>[];

      final servicioGeoapify = _ServicioGeoapifySimulado((texto) {
        consultasRecibidas.add(texto);
        final completador = Completer<List<DireccionGeoapify>>();
        completadores[texto] = completador;
        return completador.future;
      });

      final servicioRutas = ServicioRutasConsultorio(
        invocadorPorTransporte:
            ({
              required origenLatitud,
              required origenLongitud,
              required destinoLatitud,
              required destinoLongitud,
              required medioTransporte,
            }) async {
              origenesRuta.add(LatLng(origenLatitud, origenLongitud));
              return <String, dynamic>{
                'puntosRuta': <Map<String, double>>[
                  {'latitud': origenLatitud, 'longitud': origenLongitud},
                  {'latitud': destinoLatitud, 'longitud': destinoLongitud},
                ],
                'distanciaMetros': 1200.0,
                'duracionEstimadaSegundos': 240,
                'incluyeTraficoTiempoReal': false,
                'proveedor': 'openrouteservice',
                'medioTransporte': medioTransporte,
              };
            },
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: profesionalesAprobadosPrueba,
            ),
            servicioUbicacion: _ServicioUbicacionPacientePrueba(),
            servicioRutas: servicioRutas,
            servicioGeoapify: servicioGeoapify,
            proveedorTeselas: _TeselasPruebaMapa(),
          ),
        ),
      );
      await probador.pumpAndSettle();

      // Debounce: escribir pulsaciones rapidas o < 4 caracteres no dispara por tecla.
      await probador.enterText(
        find.byKey(const Key('campoBuscarDireccionMapa')),
        'Av.',
      );
      await probador.pump(const Duration(milliseconds: 500));
      expect(consultasRecibidas, isEmpty);

      await probador.enterText(
        find.byKey(const Key('campoBuscarDireccionMapa')),
        'Av. Borja',
      );
      await probador.pump(const Duration(milliseconds: 200));
      expect(consultasRecibidas, isEmpty);
      await probador.pump(const Duration(milliseconds: 250));
      expect(consultasRecibidas, <String>['Av. Borja']);

      // Lanza segunda consulta antes de que responda la primera.
      await probador.enterText(
        find.byKey(const Key('campoBuscarDireccionMapa')),
        'Parque Maldonado',
      );
      await probador.pump(const Duration(milliseconds: 450));
      expect(consultasRecibidas, <String>['Av. Borja', 'Parque Maldonado']);

      // Responde primero la segunda consulta (vigente).
      completadores['Parque Maldonado']!.complete(const <DireccionGeoapify>[
        DireccionGeoapify(
          direccion: 'Parque Maldonado, Riobamba',
          latitud: -1.6711,
          longitud: -78.6476,
        ),
      ]);
      await probador.pumpAndSettle();
      expect(find.text('Parque Maldonado, Riobamba'), findsOneWidget);

      // Respuesta tardia de la primera consulta (fuera de orden) debe descartarse.
      completadores['Av. Borja']!.complete(const <DireccionGeoapify>[
        DireccionGeoapify(
          direccion: 'Sugerencia obsoleta que no debe mostrarse',
          latitud: -1.6685,
          longitud: -78.6512,
        ),
      ]);
      await probador.pumpAndSettle();
      expect(
        find.text('Sugerencia obsoleta que no debe mostrarse'),
        findsNothing,
      );
      expect(find.text('Parque Maldonado, Riobamba'), findsOneWidget);

      // Seleccionar la sugerencia vigente centra en el punto, ejecuta radio progresivo y ofrece Explorar todo el directorio.
      await probador.tap(find.byKey(const Key('sugerenciaDireccionMapa_0')));
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('marcadorPuntoBusquedaMapa')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('marcadorOrigenPaciente')), findsOneWidget);
      expect(find.byKey(const Key('bannerRadioEfectivoMapa')), findsOneWidget);
      expect(
        find.text('Encontramos 2 profesionales a menos de 1 km.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('botonVerTodoRiobambaMapa')), findsOneWidget);

      // Elegir a prof-2 y calcular ruta: origen sigue siendo la ubicacion REAL (-1.6725, -78.6460), no Parque Maldonado (-1.6711, -78.6476).
      await probador.tap(find.byKey(const Key('marcadorConsultorio_prof-2')));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonComoLlegarArea_prof-2')));
      await probador.pumpAndSettle();

      expect(origenesRuta, hasLength(1));
      expect(origenesRuta.first.latitude, closeTo(-1.6725, 0.0001));
      expect(origenesRuta.first.longitude, closeTo(-78.6460, 0.0001));

      // Buscar error en direccion muestra mensaje amigable y sin resultados tras limpiar.
      await probador.tap(find.byKey(const Key('botonLimpiarDireccionMapa')));
      await probador.pumpAndSettle();
      await probador.enterText(
        find.byKey(const Key('campoBuscarDireccionMapa')),
        'Sector Inexistente',
      );
      await probador.pump(const Duration(milliseconds: 450));
      completadores['Sector Inexistente']!.complete(
        const <DireccionGeoapify>[],
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('sinResultadosDireccionMapa')),
        findsOneWidget,
      );

      await probador.enterText(
        find.byKey(const Key('campoBuscarDireccionMapa')),
        'Sector Error',
      );
      await probador.pump(const Duration(milliseconds: 450));
      completadores['Sector Error']!.completeError(
        const ErrorGeoapify('No se pudo buscar la dirección.'),
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('errorBusquedaDireccionMapa')),
        findsOneWidget,
      );
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Elegir en el mapa, filtrar por area visible, manejar cero resultados, ampliar zona, limpiar ficha al cambiar y volver a Riobamba',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      const lejosYCentro = [
        Profesional(
          id: 'prof-centro',
          nombre: 'Dra. Valeria Andrade',
          especialidad: 'Psicología Clínica',
          especialidades: ['Psicología Clínica'],
          modalidad: 'Presencial',
          descripcion: 'Centro.',
          disponibilidadTexto: 'Consulta disponible',
          distanciaTexto: '0.3 km',
          direccionConsultorio: 'Parque Maldonado, Riobamba',
          latitud: -1.67098,
          longitud: -78.64712,
        ),
        Profesional(
          id: 'prof-norte',
          nombre: 'Dr. Mateo Salazar',
          especialidad: 'Psicología Familiar',
          especialidades: ['Psicología Familiar'],
          modalidad: 'Presencial',
          descripcion: 'Norte.',
          disponibilidadTexto: 'Consulta disponible',
          distanciaTexto: '2.4 km',
          direccionConsultorio: 'Sector Norte Riobamba',
          latitud: -1.65200,
          longitud: -78.65200,
        ),
      ];

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: lejosYCentro,
            ),
            servicioUbicacion: _ServicioUbicacionPacientePrueba(),
            proveedorTeselas: _TeselasPruebaMapa(),
          ),
        ),
      );
      await probador.pumpAndSettle();

      // Seleccionar manualmente en el mapa.
      await probador.tap(find.byKey(const Key('botonElegirEnMapa')));
      await probador.pumpAndSettle();

      await probador.tapAt(
        probador.getCenter(find.byKey(const Key('mapaGeoapify'))),
      );
      await probador.pump(const Duration(milliseconds: 500));
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('marcadorPuntoBusquedaMapa')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('botonBuscarEnEstaZona')), findsOneWidget);

      // Filtrar por zona visible centrada cerca de Parque Maldonado (debe quedar solo prof-centro).
      await probador.tap(find.byKey(const Key('botonBuscarEnEstaZona')));
      await probador.pumpAndSettle();

      expect(
        find.text('1 profesional encontrado cerca de este lugar'),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('marcadorConsultorio_prof-centro')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('marcadorConsultorio_prof-norte')),
        findsNothing,
      );

      // Seleccionar a prof-centro dentro de la zona.
      await probador.tap(
        find.byKey(const Key('marcadorConsultorio_prof-centro')),
      );
      await probador.pumpAndSettle();
      await probador.tap(
        find.byKey(const Key('itemProfesionalArea_prof-centro')),
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('tarjetaProfesionalSeleccionadoMapa')),
        findsOneWidget,
      );

      // Abrir mapa ampliado, mover manualmente la camara sin recalcular hasta confirmar y explorar todo el directorio.
      await probador.ensureVisible(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();

      await probador.drag(
        find.byKey(const Key('mapaGeoapify')),
        const Offset(-500, -500),
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('botonBuscarEnEstaZonaAmpliado')),
        findsOneWidget,
      );
      await probador.tap(
        find.byKey(const Key('botonBuscarEnEstaZonaAmpliado')),
      );
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('botonVerTodoRiobambaAmpliado')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('capaCirculoRadioMapa')), findsOneWidget);

      // Volver a explorar todo el directorio desde el mapa ampliado.
      await probador.tap(find.byKey(const Key('botonVerTodoRiobambaAmpliado')));
      await probador.pumpAndSettle();

      expect(find.byKey(const Key('capaCirculoRadioMapa')), findsNothing);
      expect(find.byKey(const Key('marcadorPuntoBusquedaMapa')), findsNothing);

      await probador.tap(find.byKey(const Key('botonCerrarMapaAmpliado')));
      await probador.pumpAndSettle();

      expect(
        find.text('2 profesionales encontrados en Riobamba'),
        findsOneWidget,
      );
      // Como prof-centro siguio siendo valido dentro del radio ampliado y al volver al directorio, conserva su seleccion.
      expect(
        find.byKey(const Key('tarjetaProfesionalSeleccionadoMapa')),
        findsOneWidget,
      );
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'El encabezado de busqueda y sugerencias no desbordan en pantalla pequena con teclado abierto',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(720, 1120);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final servicioGeoapify = _ServicioGeoapifySimulado((_) async {
        return const <DireccionGeoapify>[
          DireccionGeoapify(
            direccion: 'Av. Daniel León Borja y Lavalle, Riobamba',
            latitud: -1.6685,
            longitud: -78.6512,
          ),
        ];
      });

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 560),
              viewInsets: EdgeInsets.only(bottom: 240),
            ),
            child: PantallaMapaProfesionales(
              repositorio: RepositorioProfesionalesSimulado(
                fuenteDatos: profesionalesAprobadosPrueba,
              ),
              servicioUbicacion: _ServicioUbicacionPacientePrueba(),
              servicioGeoapify: servicioGeoapify,
            ),
          ),
        ),
      );
      await probador.pumpAndSettle();

      await probador.enterText(
        find.byKey(const Key('campoBuscarDireccionMapa')),
        'Daniel Leon Borja',
      );
      await probador.pump(const Duration(milliseconds: 500));
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('listaSugerenciasDireccionMapa')),
        findsOneWidget,
      );
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Marcador de ubicacion actual del paciente usa marcador_paciente.png con etiqueta Estas aqui y anclaje inferior en mapa normal y ampliado',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: profesionalesAprobadosPrueba,
            ),
            servicioUbicacion: _ServicioUbicacionPacientePrueba(),
            proveedorTeselas: _TeselasPruebaMapa(),
          ),
        ),
      );
      await probador.pumpAndSettle();

      void verificarMarcadorPaciente() {
        final marcadorFinder = find.byKey(const Key('marcadorOrigenPaciente'));
        expect(marcadorFinder, findsOneWidget);
        expect(
          find.descendant(
            of: marcadorFinder,
            matching: find.text('Estás aquí'),
          ),
          findsOneWidget,
        );
        final semantica = probador.widget<Semantics>(
          find.ancestor(
            of: marcadorFinder,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is Semantics && w.properties.label == 'Tu ubicación actual',
            ),
          ),
        );
        expect(semantica.properties.label, 'Tu ubicación actual');
        expect(
          find.ancestor(
            of: marcadorFinder,
            matching: find.byType(IgnorePointer),
          ),
          findsWidgets,
        );

        final imagenFinder = find.descendant(
          of: marcadorFinder,
          matching: find.byType(Image),
        );
        expect(imagenFinder, findsOneWidget);
        final imagen = probador.widget<Image>(imagenFinder);
        expect(
          (imagen.image as AssetImage).assetName,
          'assets/imagenes/mapa/marcador_paciente.png',
        );
        expect(imagen.width, 48);
        expect(imagen.fit, BoxFit.contain);

        // El borde inferior de la imagen coincide con el anclaje inferior del Marker.
        final rectMarcador = probador.getRect(marcadorFinder);
        final rectImagen = probador.getRect(imagenFinder);
        final rectEtiqueta = probador.getRect(
          find.descendant(
            of: marcadorFinder,
            matching: find.text('Estás aquí'),
          ),
        );
        expect(rectImagen.bottom, closeTo(rectMarcador.bottom, 0.1));
        expect(rectEtiqueta.bottom, lessThan(rectImagen.top));

        final capaMarcadores = probador.widget<MarkerLayer>(
          find.byType(MarkerLayer),
        );
        final markerPaciente = capaMarcadores.markers.firstWhere(
          (m) => m.alignment == Alignment.topCenter && m.width == 112,
        );
        expect(markerPaciente.alignment, Alignment.topCenter);
        expect(markerPaciente.point.latitude, closeTo(-1.6725, 0.0001));
        expect(markerPaciente.point.longitude, closeTo(-78.6460, 0.0001));
      }

      verificarMarcadorPaciente();

      await probador.ensureVisible(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();
      expect(find.byKey(const Key('vistaMapaAmpliado')), findsOneWidget);
      verificarMarcadorPaciente();

      await probador.tap(find.byKey(const Key('botonCerrarMapaAmpliado')));
      await probador.pumpAndSettle();
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Marcador del paciente muestra icono de persona como respaldo si falla la imagen',
    (WidgetTester probador) async {
      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: Scaffold(
            body: DefaultAssetBundle(
              bundle: _BundleSinMarcadorPaciente(),
              child: const MapaConsultorioRuta(
                marcadores: <MarcadorConsultorioMapa>[],
                ubicacionPaciente: CoordenadaMapa(
                  latitud: -1.6725,
                  longitud: -78.6460,
                ),
                altura: 320,
              ),
            ),
          ),
        ),
      );
      await probador.pumpAndSettle();

      expect(find.byKey(const Key('marcadorOrigenPaciente')), findsOneWidget);
      expect(find.text('Estás aquí'), findsOneWidget);
      expect(find.byKey(const Key('respaldoMarcadorPaciente')), findsOneWidget);
      expect(find.byIcon(Icons.person_rounded), findsOneWidget);
    },
  );

  testWidgets(
    'Al encuadrar ruta y agrupar ubicaciones distintas por zoom distingue multiples ubicaciones en la ficha normal y ampliada',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      const dosUbicacionesDistintas = [
        Profesional(
          id: 'area-a',
          nombre: 'Dra. Sara Prueba',
          especialidad: 'Psicología Clínica',
          especialidades: ['Psicología Clínica'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Consulta disponible',
          distanciaTexto: 'Calle Olmedo 100',
          direccionConsultorio: 'Calle Olmedo 100',
          latitud: -1.67000,
          longitud: -78.64700,
        ),
        Profesional(
          id: 'area-b',
          nombre: 'Dr. Andrés Vega',
          especialidad: 'Psicología Educativa',
          especialidades: ['Psicología Educativa'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Consulta disponible',
          distanciaTexto: 'Calle Guayaquil 210',
          direccionConsultorio: 'Calle Guayaquil 210',
          latitud: -1.67080,
          longitud: -78.64700,
        ),
      ];

      final servicioRutas = ServicioRutasConsultorio(
        invocadorPorTransporte:
            ({
              required origenLatitud,
              required origenLongitud,
              required destinoLatitud,
              required destinoLongitud,
              required medioTransporte,
            }) async => <String, dynamic>{
              'puntosRuta': <Map<String, double>>[
                {'latitud': origenLatitud, 'longitud': origenLongitud},
                {'latitud': -1.6600, 'longitud': -78.6480},
                {'latitud': destinoLatitud, 'longitud': destinoLongitud},
              ],
              'distanciaMetros': 2400.0,
              'duracionEstimadaSegundos': 420,
              'incluyeTraficoTiempoReal': false,
              'proveedor': 'openrouteservice',
              'medioTransporte': medioTransporte,
            },
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: dosUbicacionesDistintas,
            ),
            servicioUbicacion: _ServicioUbicacionPacientePrueba(),
            servicioRutas: servicioRutas,
          ),
        ),
      );
      await probador.pumpAndSettle();

      // Acercar primero el grupo de 2 ubicaciones para seleccionar a Dra. Sara Prueba.
      final marcadorGrupo = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key as ValueKey<String>).value.startsWith(
              'marcadorConsultorio_area_',
            ),
      );
      expect(marcadorGrupo, findsOneWidget);
      await probador.tap(marcadorGrupo);
      await probador.pumpAndSettle();

      await probador.tap(find.byKey(const Key('marcadorConsultorio_area-a')));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonComoLlegarArea_area-a')));
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('botonVerTodosProfesionalesArea')),
        findsOneWidget,
      );
      expect(
        find.text('Ver los 2 profesionales en 2 ubicaciones'),
        findsOneWidget,
      );
      expect(
        find.text('Ver los 2 profesionales de esta ubicación'),
        findsNothing,
      );

      // Comprobar también en el mapa ampliado.
      await probador.ensureVisible(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('botonVerTodosProfesionalesMapaAmpliado')),
        findsOneWidget,
      );
      expect(
        find.text('Ver los 2 profesionales en 2 ubicaciones'),
        findsWidgets,
      );
      expect(
        find.text('Ver los 2 profesionales de esta ubicación'),
        findsNothing,
      );
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Mantiene Riobamba mientras obtiene GPS y centra inicialmente una sola vez sin interaccion',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final gpsCompleter = Completer<ResultadoUbicacionDispositivo>();
      final servicioUbicacion = _ServicioUbicacionControladoPrueba(
        () => gpsCompleter.future,
      );

      const profesionalesAlejadosDeRiobamba = [
        Profesional(
          id: 'prof-norte-gps',
          nombre: 'Dra. Camila Norte',
          especialidad: 'Psicología Clínica',
          especialidades: ['Psicología Clínica'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Consulta disponible',
          distanciaTexto: 'Av. Lizarzaburu Norte',
          direccionConsultorio: 'Av. Lizarzaburu Norte',
          latitud: -1.6560,
          longitud: -78.6550,
        ),
      ];

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: profesionalesAlejadosDeRiobamba,
            ),
            servicioUbicacion: servicioUbicacion,
          ),
        ),
      );

      // Dejar resolver repositorio y montaje inicial sin esperar al GPS.
      await probador.pump();
      await probador.pump();

      // Indicador discreto visible y mapa centrado en Riobamba (no salta al profesional).
      expect(
        find.byKey(const Key('indicadorObteniendoUbicacionMapa')),
        findsOneWidget,
      );
      expect(find.text('Buscando tu ubicación…'), findsOneWidget);

      final mapaAntesGps = probador.widget<FlutterMap>(
        find.byKey(const Key('mapaGeoapify')),
      );
      final centroAntes = mapaAntesGps.mapController!.camera.center;
      expect(
        centroAntes.latitude,
        closeTo(ServicioUbicacionConsultorio.latitudReferenciaRiobamba, 1e-4),
      );
      expect(
        centroAntes.longitude,
        closeTo(ServicioUbicacionConsultorio.longitudReferenciaRiobamba, 1e-4),
      );
      expect(find.byKey(const Key('marcadorOrigenPaciente')), findsNothing);

      // Llega el GPS sin que el usuario haya interactuado -> centra una vez.
      gpsCompleter.complete(
        const ResultadoUbicacionDispositivo.obtenida(
          latitud: -1.6742,
          longitud: -78.6445,
        ),
      );
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('indicadorObteniendoUbicacionMapa')),
        findsNothing,
      );
      final centroDespues = mapaAntesGps.mapController!.camera.center;
      expect(centroDespues.latitude, closeTo(-1.6742, 1e-4));
      expect(centroDespues.longitude, closeTo(-78.6445, 1e-4));
      expect(find.byKey(const Key('marcadorOrigenPaciente')), findsOneWidget);
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Una respuesta GPS tardia despues de una busqueda manual actualiza el marcador sin mover la camara hasta pulsar Cerca de mi',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final gpsCompleter = Completer<ResultadoUbicacionDispositivo>();
      final servicioUbicacion = _ServicioUbicacionControladoPrueba(
        () => gpsCompleter.future,
      );
      final servicioGeoapify = _ServicioGeoapifySimulado((texto) async {
        if (texto.toLowerCase().contains('maldonado')) {
          return const [
            DireccionGeoapify(
              direccion: 'Parque Maldonado, Riobamba',
              latitud: -1.6745,
              longitud: -78.6530,
            ),
          ];
        }
        return const [];
      });

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: profesionalesAprobadosPrueba,
            ),
            servicioUbicacion: servicioUbicacion,
            servicioGeoapify: servicioGeoapify,
          ),
        ),
      );
      await probador.pump();
      await probador.pump();

      expect(find.text('Buscando tu ubicación…'), findsOneWidget);

      // Usuario realiza una busqueda manual antes de que responda el GPS.
      await probador.enterText(
        find.byKey(const Key('campoBuscarDireccionMapa')),
        'Parque Maldonado',
      );
      await probador.pump(const Duration(milliseconds: 500));
      await probador.pump();

      expect(find.text('Parque Maldonado, Riobamba'), findsOneWidget);
      await probador.tap(find.text('Parque Maldonado, Riobamba'));
      await probador.pump();
      await probador.pump(const Duration(milliseconds: 50));

      final mapa = probador.widget<FlutterMap>(
        find.byKey(const Key('mapaGeoapify')),
      );
      expect(
        mapa.mapController!.camera.center.latitude,
        closeTo(-1.6745, 1e-4),
      );
      expect(
        mapa.mapController!.camera.center.longitude,
        closeTo(-78.6530, 1e-4),
      );

      // Respuesta GPS tardia en otra coordenada cercana visible: actualiza marcador, NO mueve camara.
      gpsCompleter.complete(
        const ResultadoUbicacionDispositivo.obtenida(
          latitud: -1.6762,
          longitud: -78.6512,
        ),
      );
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('indicadorObteniendoUbicacionMapa')),
        findsNothing,
      );
      expect(
        mapa.mapController!.camera.center.latitude,
        closeTo(-1.6745, 1e-4),
      );
      expect(
        mapa.mapController!.camera.center.longitude,
        closeTo(-78.6530, 1e-4),
      );

      final mapaWidget = probador.widget<MapaConsultorioRuta>(
        find.byType(MapaConsultorioRuta),
      );
      expect(mapaWidget.ubicacionPaciente?.latitud, closeTo(-1.6762, 1e-4));
      expect(mapaWidget.ubicacionPaciente?.longitud, closeTo(-78.6512, 1e-4));
      expect(find.byKey(const Key('marcadorOrigenPaciente')), findsOneWidget);

      // Al pulsar explicitamente "Cerca de mi", la camara si vuelve a la ubicacion del paciente.
      await probador.tap(find.byKey(const Key('botonCercaDeMiMapa')));
      await probador.pumpAndSettle();

      expect(
        mapa.mapController!.camera.center.latitude,
        closeTo(-1.6762, 1e-4),
      );
      expect(
        mapa.mapController!.camera.center.longitude,
        closeTo(-78.6512, 1e-4),
      );
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Autocompletado con texto parcial muestra hasta 5 sugerencias con nombre y direccion, descarta respuestas fuera de orden, distingue cero resultados con Elegir en el mapa frente a error de conexion y conserva origen GPS',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final consultas = <String>[];
      final completadores = <String, Completer<List<DireccionGeoapify>>>{};
      final origenesRuta = <LatLng>[];

      final servicioGeoapify = _ServicioGeoapifySimulado((texto) {
        consultas.add(texto);
        final c = Completer<List<DireccionGeoapify>>();
        completadores[texto] = c;
        return c.future;
      });

      final servicioRutas = ServicioRutasConsultorio(
        invocadorPorTransporte:
            ({
              required origenLatitud,
              required origenLongitud,
              required destinoLatitud,
              required destinoLongitud,
              required medioTransporte,
            }) async {
              origenesRuta.add(LatLng(origenLatitud, origenLongitud));
              return <String, dynamic>{
                'puntosRuta': <Map<String, double>>[
                  {'latitud': origenLatitud, 'longitud': origenLongitud},
                  {'latitud': destinoLatitud, 'longitud': destinoLongitud},
                ],
                'distanciaMetros': 950.0,
                'duracionEstimadaSegundos': 240,
                'incluyeTraficoTiempoReal': false,
                'proveedor': 'openrouteservice',
                'medioTransporte': medioTransporte,
              };
            },
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: profesionalesAprobadosPrueba,
            ),
            servicioUbicacion: _ServicioUbicacionPacientePrueba(),
            servicioGeoapify: servicioGeoapify,
            servicioRutas: servicioRutas,
          ),
        ),
      );
      await probador.pumpAndSettle();

      // 1. Texto parcial de 3 letras ("Dol") dispara autocompletado tras debounce.
      await probador.enterText(
        find.byKey(const Key('campoBuscarDireccionMapa')),
        'Dol',
      );
      await probador.pump(const Duration(milliseconds: 450));
      expect(consultas, <String>['Dol']);

      // 2. El usuario completa "Dolorosa" antes de que responda "Dol".
      await probador.enterText(
        find.byKey(const Key('campoBuscarDireccionMapa')),
        'Dolorosa',
      );
      await probador.pump(const Duration(milliseconds: 450));
      expect(consultas, <String>['Dol', 'Dolorosa']);

      // Responde primero "Dolorosa" con 6 sugerencias (debe mostrar hasta 5 con nombre y direccion).
      completadores['Dolorosa']!.complete(const <DireccionGeoapify>[
        DireccionGeoapify(
          nombre: 'Unidad Educativa La Dolorosa',
          direccion: 'Primera Constituyente y Eloy Alfaro, Riobamba',
          latitud: -1.6712,
          longitud: -78.6478,
        ),
        DireccionGeoapify(
          nombre: 'Barrio La Dolorosa',
          direccion: 'Sector Sur, Riobamba',
          latitud: -1.6860,
          longitud: -78.6440,
        ),
        DireccionGeoapify(
          nombre: 'Capilla La Dolorosa',
          direccion: 'Calle Guayaquil, Riobamba',
          latitud: -1.6705,
          longitud: -78.6485,
        ),
        DireccionGeoapify(
          nombre: 'Farmacia Dolorosa',
          direccion: 'Av. Eloy Alfaro, Riobamba',
          latitud: -1.6718,
          longitud: -78.6472,
        ),
        DireccionGeoapify(
          nombre: 'Parque La Dolorosa',
          direccion: 'Parroquia Maldonado, Riobamba',
          latitud: -1.6855,
          longitud: -78.6438,
        ),
        DireccionGeoapify(
          nombre: 'Sexta sugerencia excedente',
          direccion: 'No debe mostrarse, Riobamba',
          latitud: -1.6720,
          longitud: -78.6468,
        ),
      ]);
      await probador.pumpAndSettle();

      expect(find.text('Unidad Educativa La Dolorosa'), findsOneWidget);
      expect(
        find.text('Primera Constituyente y Eloy Alfaro, Riobamba'),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('sugerenciaDireccionMapa_4')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('sugerenciaDireccionMapa_5')), findsNothing);
      expect(find.text('Sexta sugerencia excedente'), findsNothing);

      // Respuesta tardia fuera de orden ("Dol") se descarta.
      completadores['Dol']!.complete(const <DireccionGeoapify>[
        DireccionGeoapify(
          nombre: 'Respuesta antigua descartada',
          direccion: 'Calle Antigua, Riobamba',
          latitud: -1.6690,
          longitud: -78.6500,
        ),
      ]);
      await probador.pumpAndSettle();
      expect(find.text('Respuesta antigua descartada'), findsNothing);
      expect(find.text('Unidad Educativa La Dolorosa'), findsOneWidget);

      // 3. Seleccionar sugerencia centra exactamente en coordenadas del proveedor y mantiene flujo de zona + GPS.
      await probador.tap(find.byKey(const Key('sugerenciaDireccionMapa_0')));
      await probador.pumpAndSettle();

      final mapa = probador.widget<FlutterMap>(
        find.byKey(const Key('mapaGeoapify')),
      );
      expect(
        mapa.mapController!.camera.center.latitude,
        closeTo(-1.6712, 1e-4),
      );
      expect(
        mapa.mapController!.camera.center.longitude,
        closeTo(-78.6478, 1e-4),
      );
      expect(find.byKey(const Key('bannerRadioEfectivoMapa')), findsOneWidget);

      await probador.tap(find.byKey(const Key('marcadorConsultorio_prof-2')));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonComoLlegarArea_prof-2')));
      await probador.pumpAndSettle();
      expect(origenesRuta.single.latitude, closeTo(-1.6725, 1e-4));
      expect(origenesRuta.single.longitude, closeTo(-78.6460, 1e-4));

      // 4. Cero resultados: estado distinto de error + ofrece "Elegir en el mapa".
      await probador.tap(find.byKey(const Key('botonLimpiarDireccionMapa')));
      await probador.pumpAndSettle();
      await probador.enterText(
        find.byKey(const Key('campoBuscarDireccionMapa')),
        'LugarSinCoincidencia',
      );
      await probador.pump(const Duration(milliseconds: 450));
      completadores['LugarSinCoincidencia']!.complete(
        const <DireccionGeoapify>[],
      );
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('sinResultadosDireccionMapa')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('errorBusquedaDireccionMapa')), findsNothing);
      expect(
        find.byKey(const Key('botonElegirEnMapaSinResultados')),
        findsOneWidget,
      );

      await probador.tap(
        find.byKey(const Key('botonElegirEnMapaSinResultados')),
      );
      await probador.pumpAndSettle();
      expect(
        find.text('Toca el mapa para elegir dónde buscar.'),
        findsOneWidget,
      );
      expect(
        probador.getSemantics(
          find
              .ancestor(
                of: find.byKey(const Key('botonElegirEnMapa')),
                matching: find.byType(MergeSemantics),
              )
              .first,
        ),
        matchesSemantics(
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
          hasSelectedState: true,
          isSelected: true,
        ),
      );

      // 5. Error de conexion: muestra errorBusquedaDireccionMapa, nunca cero resultados.
      await probador.enterText(
        find.byKey(const Key('campoBuscarDireccionMapa')),
        'FalloDeRed',
      );
      await probador.pump(const Duration(milliseconds: 450));
      completadores['FalloDeRed']!.completeError(
        const ErrorGeoapify(
          'No se pudo buscar la dirección. Comprueba tu conexión.',
        ),
      );
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('errorBusquedaDireccionMapa')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('sinResultadosDireccionMapa')), findsNothing);
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Zona sin coincidencias muestra hasta 5 cercanos ordenados, excluye no elegibles, encuadra, mantiene origen GPS y limpia al restablecer',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final servicioFavoritos = _ServicioFavoritosMapaSimulado();
      GestorFavoritos.instancia.configurarServicioParaPruebas(
        servicioFavoritos,
      );

      final origenesRuta = <LatLng>[];
      int llamadasRutas = 0;

      final servicioRutas = ServicioRutasConsultorio(
        invocadorPorTransporte:
            ({
              required origenLatitud,
              required origenLongitud,
              required destinoLatitud,
              required destinoLongitud,
              required medioTransporte,
            }) async {
              llamadasRutas++;
              origenesRuta.add(LatLng(origenLatitud, origenLongitud));
              return <String, dynamic>{
                'puntosRuta': <Map<String, double>>[
                  {'latitud': origenLatitud, 'longitud': origenLongitud},
                  {'latitud': destinoLatitud, 'longitud': destinoLongitud},
                ],
                'distanciaMetros': 1850.0,
                'duracionEstimadaSegundos': 360,
                'incluyeTraficoTiempoReal': false,
                'proveedor': 'openrouteservice',
                'medioTransporte': medioTransporte,
              };
            },
      );

      final servicioGeoapify = _ServicioGeoapifySimulado((texto) async {
        if (texto.toLowerCase().contains('zona vacia')) {
          return const <DireccionGeoapify>[
            DireccionGeoapify(
              nombre: 'Sector Extremo Norte',
              direccion: 'Sector Extremo Norte, Riobamba',
              latitud: -1.54000,
              longitud: -78.64700,
            ),
          ];
        }
        return const <DireccionGeoapify>[];
      });

      const profesionalesMixtos = <Profesional>[
        // Excluidos: no disponible, coordenadas invalidas y fuera de Riobamba.
        Profesional(
          id: 'no-disp',
          nombre: 'Dr. Inactivo Cercano',
          especialidad: 'Psicología Clínica',
          especialidades: ['Psicología Clínica'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'No disponible',
          distanciaTexto: 'Norte',
          direccionConsultorio: 'Av. Lizarzaburu',
          latitud: -1.64010,
          longitud: -78.64700,
          estaDisponible: false,
        ),
        Profesional(
          id: 'coord-invalida',
          nombre: 'Dra. Coordenada Cero',
          especialidad: 'Psicología Clínica',
          especialidades: ['Psicología Clínica'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: 'Sin coords',
          direccionConsultorio: 'Riobamba',
          latitud: 0.0,
          longitud: 0.0,
        ),
        Profesional(
          id: 'quito-fuera',
          nombre: 'Dr. Quito Excluido',
          especialidad: 'Psicología Familiar',
          especialidades: ['Psicología Familiar'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: 'Quito',
          direccionConsultorio: 'Quito',
          latitud: -0.18065,
          longitud: -78.46784,
        ),
        // 6 elegibles al sur de -1.64000 (ninguno dentro del cuadro zoom 16 alrededor de -1.64000).
        // Empate exacto de distancia entre cerca-2b y cerca-2a para verificar desempate por nombre.
        Profesional(
          id: 'cerca-6-fuera',
          nombre: 'Dr. Sexto Lejano',
          especialidad: 'Psicología Clínica',
          especialidades: ['Psicología Clínica'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: 'Sur',
          direccionConsultorio: 'Sector Sur, Riobamba',
          latitud: -1.69500,
          longitud: -78.64700,
        ),
        Profesional(
          id: 'cerca-5',
          nombre: 'Dra. Quinto Sur',
          especialidad: 'Psicología Educativa',
          especialidades: ['Psicología Educativa'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: 'Sur',
          direccionConsultorio: 'Av. 9 de Octubre',
          latitud: -1.68500,
          longitud: -78.64700,
        ),
        Profesional(
          id: 'cerca-2b',
          nombre: 'Dr. Zacarías Empate',
          especialidad: 'Psicología Clínica',
          especialidades: ['Psicología Clínica'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: 'Centro',
          direccionConsultorio: 'Calle Guayaquil',
          latitud: -1.66800,
          longitud: -78.64700,
        ),
        Profesional(
          id: 'cerca-2a',
          nombre: 'Dra. Ana Empate',
          especialidad: 'Psicología Clínica',
          especialidades: ['Psicología Clínica'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: 'Centro',
          direccionConsultorio: 'Calle Primera Constituyente',
          latitud: -1.66800,
          longitud: -78.64700,
        ),
        Profesional(
          id: 'cerca-1',
          nombre: 'Dra. Más Cercana',
          especialidad: 'Psicología Infantil',
          especialidades: ['Psicología Infantil'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: 'Centro Norte',
          direccionConsultorio: 'Av. Daniel León Borja',
          latitud: -1.66100,
          longitud: -78.64700,
        ),
        Profesional(
          id: 'cerca-4',
          nombre: 'Dr. Cuarto Centro',
          especialidad: 'Psicología Familiar',
          especialidades: ['Psicología Familiar'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: 'Centro',
          direccionConsultorio: 'Parque Maldonado',
          latitud: -1.67400,
          longitud: -78.64700,
        ),
      ];

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: profesionalesMixtos,
            ),
            servicioUbicacion: _ServicioUbicacionPacientePrueba(),
            servicioGeoapify: servicioGeoapify,
            servicioRutas: servicioRutas,
            proveedorTeselas: _TeselasPruebaMapa(),
          ),
        ),
      );
      await probador.pumpAndSettle();

      // Buscar un lugar sin profesionales en esa zona.
      await probador.enterText(
        find.byKey(const Key('campoBuscarDireccionMapa')),
        'Zona Vacia Norte',
      );
      await probador.pump(const Duration(milliseconds: 500));
      await probador.pumpAndSettle();

      await probador.tap(find.byKey(const Key('sugerenciaDireccionMapa_0')));
      await probador.pumpAndSettle();

      // No debe consultar rutas para ordenar resultados cercanos y no dibuja circulo fuera de 10 km.
      expect(llamadasRutas, 0);
      expect(find.byKey(const Key('capaCirculoRadioMapa')), findsNothing);

      expect(
        find.text('Estas son las opciones que encontramos.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('La distancia por calles puede ser diferente.'),
        findsOneWidget,
      );
      expect(
        find.text('Encontramos 5 profesionales un poco más lejos'),
        findsOneWidget,
      );

      // Verifica los 5 elegibles (orden ascendente + desempate alfabetico) y que excluyo no elegibles.
      await probador.ensureVisible(
        find.byKey(const Key('listaCercanosAlternativaMapa')),
      );
      await probador.pumpAndSettle();
      expect(find.textContaining('km del lugar elegido.'), findsWidgets);

      final idsOrdenados = <String>[
        'cerca-1',
        'cerca-2a',
        'cerca-2b',
        'cerca-4',
        'cerca-5',
      ];
      for (final idEsperado in idsOrdenados) {
        expect(
          find.byKey(Key('itemProfesionalCercano_$idEsperado')),
          findsOneWidget,
        );
      }
      for (var i = 1; i < idsOrdenados.length; i++) {
        final yAnterior = probador
            .getTopLeft(
              find.byKey(Key('itemProfesionalCercano_${idsOrdenados[i - 1]}')),
            )
            .dy;
        final yActual = probador
            .getTopLeft(
              find.byKey(Key('itemProfesionalCercano_${idsOrdenados[i]}')),
            )
            .dy;
        expect(yAnterior, lessThan(yActual));
      }

      expect(
        find.byKey(const Key('itemProfesionalCercano_cerca-6-fuera')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('itemProfesionalCercano_no-disp')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('itemProfesionalCercano_coord-invalida')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('itemProfesionalCercano_quito-fuera')),
        findsNothing,
      );

      // Verifica encuadre con el punto buscado y los 5 cercanos + conservacion de marcador del punto buscado.
      final mapaWidget = probador.widget<MapaConsultorioRuta>(
        find.byType(MapaConsultorioRuta),
      );
      expect(mapaWidget.puntosEncuadre, hasLength(6));
      expect(
        find.byKey(const Key('marcadorPuntoBusquedaMapa')),
        findsOneWidget,
      );

      // Acciones en resultado cercano: favorito y Como llegar desde GPS real (-1.6725, -78.6460), no -1.64000.
      await probador.ensureVisible(
        find.byKey(const Key('botonFavoritoCercano_cerca-1')),
      );
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonFavoritoCercano_cerca-1')));
      await probador.pumpAndSettle();
      expect(GestorFavoritos.instancia.esFavorito('cerca-1'), isTrue);

      await probador.ensureVisible(
        find.byKey(const Key('botonComoLlegarCercano_cerca-1')),
      );
      await probador.pumpAndSettle();
      await probador.tap(
        find.byKey(const Key('botonComoLlegarCercano_cerca-1')),
      );
      await probador.pumpAndSettle();

      expect(llamadasRutas, 1);
      expect(origenesRuta.single.latitude, closeTo(-1.6725, 1e-4));
      expect(origenesRuta.single.longitude, closeTo(-78.6460, 1e-4));

      // Al restablecer busqueda se limpian resultados alternativos y vuelve a mostrar los 6 elegibles.
      await probador.ensureVisible(
        find.byKey(const Key('botonLimpiarZonaVaciaMapa')),
      );
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonLimpiarZonaVaciaMapa')));
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('listaCercanosAlternativaMapa')),
        findsNothing,
      );
      expect(
        find.text('6 profesionales encontrados en Riobamba'),
        findsOneWidget,
      );
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Alternativa por zona muestra menos de 5 si solo hay 3 disponibles y estado vacio real si no hay elegibles',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      // Caso 1: exactamente 3 profesionales elegibles en Riobamba.
      const tresDisponibles = <Profesional>[
        Profesional(
          id: 'tres-1',
          nombre: 'Dra. Uno',
          especialidad: 'Psicología Clínica',
          especialidades: ['Psicología Clínica'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: 'Sur',
          direccionConsultorio: 'Sector Sur',
          latitud: -1.68500,
          longitud: -78.64700,
        ),
        Profesional(
          id: 'tres-2',
          nombre: 'Dr. Dos',
          especialidad: 'Psicología Clínica',
          especialidades: ['Psicología Clínica'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: 'Centro',
          direccionConsultorio: 'Centro',
          latitud: -1.67098,
          longitud: -78.64712,
        ),
        Profesional(
          id: 'tres-3',
          nombre: 'Dra. Tres',
          especialidad: 'Psicología Clínica',
          especialidades: ['Psicología Clínica'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: 'Este',
          direccionConsultorio: 'Sector Este',
          latitud: -1.67200,
          longitud: -78.63500,
        ),
      ];

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: tresDisponibles,
            ),
            servicioUbicacion: _ServicioUbicacionPacientePrueba(),
            servicioGeoapify: _ServicioGeoapifySimulado((_) async {
              return const <DireccionGeoapify>[
                DireccionGeoapify(
                  nombre: 'Punto Norte Exterior',
                  direccion: 'Norte Exterior, Riobamba',
                  latitud: -1.54000,
                  longitud: -78.64700,
                ),
              ];
            }),
            proveedorTeselas: _TeselasPruebaMapa(),
          ),
        ),
      );
      await probador.pumpAndSettle();

      await probador.enterText(
        find.byKey(const Key('campoBuscarDireccionMapa')),
        'Punto Norte',
      );
      await probador.pump(const Duration(milliseconds: 500));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('sugerenciaDireccionMapa_0')));
      await probador.pumpAndSettle();

      expect(
        find.text('Encontramos 3 profesionales un poco más lejos'),
        findsOneWidget,
      );
      await probador.ensureVisible(
        find.byKey(const Key('listaCercanosAlternativaMapa')),
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('itemProfesionalCercano_tres-2')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('itemProfesionalCercano_tres-3')),
        findsOneWidget,
      );
      await probador.scrollUntilVisible(
        find.byKey(const Key('itemProfesionalCercano_tres-1')),
        120,
        scrollable: find.descendant(
          of: find.byKey(const Key('listaCercanosAlternativaMapa')),
          matching: find.byType(Scrollable),
        ),
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('itemProfesionalCercano_tres-1')),
        findsOneWidget,
      );

      // Caso 2: 0 elegibles (solo inactivo / fuera de Riobamba) muestra estado vacio real.
      const sinElegibles = <Profesional>[
        Profesional(
          id: 'solo-inactivo',
          nombre: 'Dr. Inactivo',
          especialidad: 'Psicología Clínica',
          especialidades: ['Psicología Clínica'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'No disponible',
          distanciaTexto: 'Riobamba',
          direccionConsultorio: 'Riobamba',
          latitud: -1.67098,
          longitud: -78.64712,
          estaDisponible: false,
        ),
      ];

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            key: const ValueKey<String>('mapaSinElegibles'),
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: sinElegibles,
            ),
            servicioUbicacion: _ServicioUbicacionPacientePrueba(),
            proveedorTeselas: _TeselasPruebaMapa(),
          ),
        ),
      );
      await probador.pumpAndSettle();

      expect(find.byKey(const Key('estadoVacioMapa')), findsOneWidget);
      expect(
        find.text('Por ahora no hay profesionales disponibles para mostrar.'),
        findsNothing,
      );
      expect(
        find.text('Sin ubicaciones registradas en el mapa'),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('listaCercanosAlternativaMapa')),
        findsNothing,
      );
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Busqueda por radio progresivo amplia a 3, 5 y 10 km sin llamadas a Geoapify ni rutas, dibuja circulo, agrupa 30 y conserva seleccion vigente',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      int llamadasGeoapify = 0;
      int llamadasRutas = 0;
      final origenesRuta = <LatLng>[];

      final servicioGeoapify = _ServicioGeoapifySimulado((texto) async {
        llamadasGeoapify++;
        if (texto.toLowerCase().contains('punto tres')) {
          return const <DireccionGeoapify>[
            DireccionGeoapify(
              nombre: 'Sector Tres Km',
              direccion: 'Sector Tres Km, Riobamba',
              latitud: -1.67000,
              longitud: -78.64700,
            ),
          ];
        }
        return const <DireccionGeoapify>[];
      });

      final servicioRutas = ServicioRutasConsultorio(
        invocadorPorTransporte:
            ({
              required origenLatitud,
              required origenLongitud,
              required destinoLatitud,
              required destinoLongitud,
              required medioTransporte,
            }) async {
              llamadasRutas++;
              origenesRuta.add(LatLng(origenLatitud, origenLongitud));
              return <String, dynamic>{
                'puntosRuta': <Map<String, double>>[
                  {'latitud': origenLatitud, 'longitud': origenLongitud},
                  {'latitud': destinoLatitud, 'longitud': destinoLongitud},
                ],
                'distanciaMetros': 2100.0,
                'duracionEstimadaSegundos': 360,
                'incluyeTraficoTiempoReal': false,
                'proveedor': 'openrouteservice',
                'medioTransporte': medioTransporte,
              };
            },
      );

      // 30 profesionales en una ubicacion compartida a ~2.2 km (dentro de 3 km, fuera de 1 km)
      // y 1 profesional lejano a ~6.0 km (dentro de 10 km, fuera de 5 km).
      final treintaEnTresKm = List<Profesional>.generate(
        30,
        (i) => Profesional(
          id: 'r3-${i + 1}',
          nombre: 'Dra. Radio ${i + 1}',
          especialidad: 'Psicología Clínica',
          especialidades: const ['Psicología Clínica'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: 'Sector 2.2 km',
          direccionConsultorio: 'Edificio Norte, Riobamba',
          latitud: -1.65000,
          longitud: -78.64700,
        ),
      );
      const lejanoEnDiezKm = Profesional(
        id: 'r10-unico',
        nombre: 'Dr. Lejano Diez Km',
        especialidad: 'Psicología Familiar',
        especialidades: ['Psicología Familiar'],
        modalidad: 'Presencial',
        disponibilidadTexto: 'Disponible',
        distanciaTexto: 'Sector 6 km',
        direccionConsultorio: 'Sector Sur, Riobamba',
        latitud: -1.73000,
        longitud: -78.64700,
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: <Profesional>[...treintaEnTresKm, lejanoEnDiezKm],
            ),
            servicioUbicacion: _ServicioUbicacionPacientePrueba(),
            servicioGeoapify: servicioGeoapify,
            servicioRutas: servicioRutas,
            proveedorTeselas: _TeselasPruebaMapa(),
          ),
        ),
      );
      await probador.pumpAndSettle();

      await probador.enterText(
        find.byKey(const Key('campoBuscarDireccionMapa')),
        'Punto Tres',
      );
      await probador.pump(const Duration(milliseconds: 500));
      await probador.pumpAndSettle();
      expect(llamadasGeoapify, 1);

      await probador.tap(find.byKey(const Key('sugerenciaDireccionMapa_0')));
      await probador.pumpAndSettle();

      // Amplia localmente a 3 km sin consultas extras a Geoapify ni rutas.
      expect(llamadasGeoapify, 1);
      expect(llamadasRutas, 0);
      expect(
        find.text('Encontramos 30 profesionales a menos de 3 km.'),
        findsOneWidget,
      );
      expect(
        find.text('Ampliamos la búsqueda para darte opciones.'),
        findsOneWidget,
      );
      expect(
        find.text('Encontramos 30 profesionales un poco más lejos'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('capaCirculoRadioMapa')), findsOneWidget);
      expect(
        find.byKey(const Key('marcadorConsultorio_r10-unico')),
        findsNothing,
      );

      final capaCirculo = probador.widget<CircleLayer>(
        find.byKey(const Key('capaCirculoRadioMapa')),
      );
      expect(capaCirculo.circles.single.radius, 3000.0);

      // Conserva los 30 profesionales agrupados en su ubicacion compartida.
      final marcador30 = find.byKey(
        const Key('marcadorConsultorio_ubicacion_-1.65000_-78.64700'),
      );
      await probador.tap(marcador30);
      await probador.pumpAndSettle();
      expect(find.text('30 profesionales'), findsOneWidget);

      await probador.tap(find.byKey(const Key('itemProfesionalArea_r3-1')));
      await probador.pumpAndSettle();
      await probador.ensureVisible(
        find.byKey(const Key('botonCalcularRutaMapa')),
      );
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonCalcularRutaMapa')));
      await probador.pumpAndSettle();
      expect(llamadasRutas, 1);
      expect(origenesRuta.single.latitude, closeTo(-1.6725, 1e-4));

      // Confirmar Cerca de mi (GPS en -1.6725, -78.6460 -> 2.5 km de r3-1) mantiene en 3 km y conserva seleccion y ruta.
      await probador.ensureVisible(find.byKey(const Key('botonCercaDeMiMapa')));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonCercaDeMiMapa')));
      await probador.pumpAndSettle();
      expect(llamadasGeoapify, 1);
      expect(
        find.byKey(const Key('tarjetaProfesionalSeleccionadoMapa')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('tarjetaResumenRutaConsultorio')),
        findsOneWidget,
      );

      // Explorar todo el directorio vuelve a mostrar tambien al profesional lejano de 10 km.
      await probador.ensureVisible(
        find.byKey(const Key('botonVerTodoRiobambaMapa')),
      );
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonVerTodoRiobambaMapa')));
      await probador.pumpAndSettle();
      expect(find.byKey(const Key('capaCirculoRadioMapa')), findsNothing);
      expect(
        find.text('31 profesionales encontrados en Riobamba'),
        findsOneWidget,
      );
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Alternativa exterior fuera de 10 km preserva los 30 profesionales de una ubicacion compartida con marcador 30 y panel buscable',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      int llamadasRutas = 0;
      final origenesRuta = <LatLng>[];
      final servicioRutas = ServicioRutasConsultorio(
        invocadorPorTransporte:
            ({
              required origenLatitud,
              required origenLongitud,
              required destinoLatitud,
              required destinoLongitud,
              required medioTransporte,
            }) async {
              llamadasRutas++;
              origenesRuta.add(LatLng(origenLatitud, origenLongitud));
              return <String, dynamic>{
                'puntosRuta': <Map<String, double>>[
                  {'latitud': origenLatitud, 'longitud': origenLongitud},
                  {'latitud': destinoLatitud, 'longitud': destinoLongitud},
                ],
                'distanciaMetros': 1850.0,
                'duracionEstimadaSegundos': 320,
                'incluyeTraficoTiempoReal': false,
                'proveedor': 'openrouteservice',
                'medioTransporte': medioTransporte,
              };
            },
      );

      final treintaExterior = List<Profesional>.generate(
        30,
        (i) => Profesional(
          id: 'ext30-${i + 1}',
          nombre: 'Dra. Exterior ${(i + 1).toString().padLeft(2, '0')}',
          especialidad: i == 29
              ? 'Neuropsicología Exterior'
              : 'Psicología Clínica',
          especialidades: <String>[
            i == 29 ? 'Neuropsicología Exterior' : 'Psicología Clínica',
          ],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: 'Edificio Sur Exterior',
          direccionConsultorio: 'Edificio Sur Exterior, Riobamba',
          latitud: -1.67000,
          longitud: -78.64700,
        ),
      );
      const individualCercanoExterior = Profesional(
        id: 'ext-ind',
        nombre: 'Dr. Exterior Cercano',
        especialidad: 'Psicología Familiar',
        especialidades: ['Psicología Familiar'],
        modalidad: 'Presencial',
        disponibilidadTexto: 'Disponible',
        distanciaTexto: 'Sector Noroeste',
        direccionConsultorio: 'Av. Los Álamos y Circunvalación, Riobamba',
        latitud: -1.64000,
        longitud: -78.72000,
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: <Profesional>[
                individualCercanoExterior,
                ...treintaExterior,
              ],
            ),
            servicioUbicacion: _ServicioUbicacionPacientePrueba(),
            servicioGeoapify: _ServicioGeoapifySimulado((_) async {
              return const <DireccionGeoapify>[
                DireccionGeoapify(
                  nombre: 'Zona Norte Lejana',
                  direccion: 'Zona Norte Lejana, Riobamba',
                  latitud: -1.54000, // > 12 km del individual y > 14 km del edificio de 30
                  longitud: -78.64700,
                ),
              ];
            }),
            servicioRutas: servicioRutas,
            proveedorTeselas: _TeselasPruebaMapa(),
          ),
        ),
      );
      await probador.pumpAndSettle();

      await probador.enterText(
        find.byKey(const Key('campoBuscarDireccionMapa')),
        'Zona Norte Lejana',
      );
      await probador.pump(const Duration(milliseconds: 500));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('sugerenciaDireccionMapa_0')));
      await probador.pumpAndSettle();

      expect(
        find.text('Estas son las opciones que encontramos.'),
        findsOneWidget,
      );
      expect(
        find.text('Encontramos 31 profesionales un poco más lejos'),
        findsOneWidget,
      );

      // No vuelca 30 tarjetas individuales en la lista exterior: muestra una tarjeta compacta agrupada.
      expect(
        find.byKey(const Key('itemProfesionalCercano_ext30-1')),
        findsNothing,
      );
      expect(
        find.byKey(
          const Key('itemUbicacionCercana_ubicacion_-1.67000_-78.64700'),
        ),
        findsOneWidget,
      );
      expect(find.text('30 profesionales atienden aquí.'), findsOneWidget);

      // En el mapa conserva el marcador agrupado con el numero 30.
      final marcador30 = find.byKey(
        const Key('marcadorConsultorio_ubicacion_-1.67000_-78.64700'),
      );
      expect(marcador30, findsOneWidget);
      expect(
        find.descendant(of: marcador30, matching: find.text('30')),
        findsOneWidget,
      );

      // Tocar "Ver 30 profesionales" en la tarjeta agrupada abre el panel desplazable y buscable con todos los 30.
      final botonVer30 = find.byKey(
        const Key(
          'botonVerProfesionalesUbicacionCercana_ubicacion_-1.67000_-78.64700',
        ),
      );
      await probador.ensureVisible(botonVer30);
      await probador.pumpAndSettle();
      await probador.tap(botonVer30);
      await probador.pumpAndSettle();

      expect(find.text('30 profesionales'), findsOneWidget);
      expect(find.byKey(const Key('buscadorPanelAreaMapa')), findsOneWidget);

      // El buscador local del panel encuentra al profesional 30 ("Dra. Exterior 30").
      await probador.enterText(
        find.byKey(const Key('buscadorPanelAreaMapa')),
        'Exterior 30',
      );
      await probador.pumpAndSettle();
      expect(find.text('Mostrando 1 de 30 profesionales'), findsOneWidget);

      await probador.tap(find.byKey(const Key('itemProfesionalArea_ext30-30')));
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('tarjetaProfesionalSeleccionadoMapa')),
        findsOneWidget,
      );
      expect(find.text('Dra. Exterior 30'), findsWidgets);

      // Calcular ruta desde el profesional seleccionado usa el GPS real (-1.6725, -78.6460), no -1.54000.
      await probador.ensureVisible(
        find.byKey(const Key('botonCalcularRutaMapa')),
      );
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonCalcularRutaMapa')));
      await probador.pumpAndSettle();

      expect(llamadasRutas, 1);
      expect(origenesRuta.single.latitude, closeTo(-1.6725, 1e-4));
      expect(origenesRuta.single.longitude, closeTo(-78.6460, 1e-4));
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Botones de busqueda sin seleccion inicial, seleccion exclusiva con Semantics y colores, busqueda escrita sin seleccion, GPS tardio sin sobrescribir y coherencia con mapa ampliado',
    (WidgetTester probador) async {
      final handleSemantica = probador.ensureSemantics();
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final completerGps = Completer<ResultadoUbicacionDispositivo>();
      final servicioUbicacionTardio = _ServicioUbicacionControladoPrueba(
        () => completerGps.future,
      );

      bool estaSeleccionadoVisual(Key clave) {
        final boton = probador.widget<OutlinedButton>(find.byKey(clave));
        final estilo = boton.style!;
        final fondo = estilo.backgroundColor?.resolve(<WidgetState>{});
        final texto = estilo.foregroundColor?.resolve(<WidgetState>{});
        return fondo == TemaPsicobloom.colorPrincipal && texto == Colors.white;
      }

      void verificarSeleccionExclusiva({
        Key? claveSeleccionada,
        required List<Key> todas,
      }) {
        for (final clave in todas) {
          final esperado = clave == claveSeleccionada;
          expect(estaSeleccionadoVisual(clave), esperado);
          expect(
            probador.getSemantics(
              find
                  .ancestor(
                    of: find.byKey(clave),
                    matching: find.byType(MergeSemantics),
                  )
                  .first,
            ),
            matchesSemantics(
              isButton: true,
              hasEnabledState: true,
              isEnabled: true,
              isFocusable: true,
              hasTapAction: true,
              hasFocusAction: true,
              hasSelectedState: true,
              isSelected: esperado,
            ),
          );
        }
      }

      const clavesNormales = <Key>[
        Key('botonCercaDeMiMapa'),
        Key('botonElegirEnMapa'),
        Key('botonVerTodoRiobambaMapa'),
      ];
      const clavesAmpliadas = <Key>[
        Key('botonCercaDeMiMapaAmpliado'),
        Key('botonElegirEnMapaAmpliado'),
        Key('botonVerTodoRiobambaAmpliado'),
      ];

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(),
            servicioUbicacion: servicioUbicacionTardio,
            servicioGeoapify: _ServicioGeoapifySimulado((_) async {
              return const <DireccionGeoapify>[
                DireccionGeoapify(
                  nombre: 'Parque Maldonado',
                  direccion: 'Parque Maldonado, Riobamba',
                  latitud: -1.67098,
                  longitud: -78.64712,
                ),
              ];
            }),
            proveedorTeselas: _TeselasPruebaMapa(),
          ),
        ),
      );
      await probador.pumpAndSettle();

      // 1. Al inicio ninguna opcion aparece seleccionada.
      verificarSeleccionExclusiva(
        claveSeleccionada: null,
        todas: clavesNormales,
      );

      // 2. Pulsar "Seleccionar en el mapa" lo resalta y un GPS tardio no sobrescribe la eleccion.
      await probador.ensureVisible(find.byKey(const Key('botonElegirEnMapa')));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonElegirEnMapa')));
      await probador.pumpAndSettle();

      verificarSeleccionExclusiva(
        claveSeleccionada: const Key('botonElegirEnMapa'),
        todas: clavesNormales,
      );

      // GPS tardio llega despues de la eleccion manual del usuario: mantiene Seleccionar en el mapa.
      completerGps.complete(
        const ResultadoUbicacionDispositivo.obtenida(
          latitud: -1.6725,
          longitud: -78.6460,
        ),
      );
      await probador.pumpAndSettle();
      verificarSeleccionExclusiva(
        claveSeleccionada: const Key('botonElegirEnMapa'),
        todas: clavesNormales,
      );

      // 3. Abrir mapa ampliado conserva la seleccion vigente.
      await probador.ensureVisible(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();
      verificarSeleccionExclusiva(
        claveSeleccionada: const Key('botonElegirEnMapaAmpliado'),
        todas: clavesAmpliadas,
      );

      // Cambiar en mapa ampliado a "Cerca de mi" y luego "Ver todos".
      await probador.tap(find.byKey(const Key('botonCercaDeMiMapaAmpliado')));
      await probador.pumpAndSettle();
      verificarSeleccionExclusiva(
        claveSeleccionada: const Key('botonCercaDeMiMapaAmpliado'),
        todas: clavesAmpliadas,
      );

      await probador.tap(find.byKey(const Key('botonVerTodoRiobambaAmpliado')));
      await probador.pumpAndSettle();
      verificarSeleccionExclusiva(
        claveSeleccionada: const Key('botonVerTodoRiobambaAmpliado'),
        todas: clavesAmpliadas,
      );

      // Cerrar mapa ampliado mantiene "Ver todos" seleccionado en el mapa normal.
      await probador.tap(find.byKey(const Key('botonCerrarMapaAmpliado')));
      await probador.pumpAndSettle();
      verificarSeleccionExclusiva(
        claveSeleccionada: const Key('botonVerTodoRiobambaMapa'),
        todas: clavesNormales,
      );

      // 4. Una busqueda confirmada por direccion deja las tres opciones sin seleccionar.
      await probador.enterText(
        find.byKey(const Key('campoBuscarDireccionMapa')),
        'Parque Maldonado',
      );
      await probador.pump(const Duration(milliseconds: 500));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('sugerenciaDireccionMapa_0')));
      await probador.pumpAndSettle();

      verificarSeleccionExclusiva(
        claveSeleccionada: null,
        todas: clavesNormales,
      );
      expect(probador.takeException(), isNull);
      await probador.pumpWidget(const SizedBox.shrink());
      handleSemantica.dispose();
    },
  );

  testWidgets(
    'Tres botones de busqueda se ajustan en varias lineas en pantalla pequena sin desbordamientos',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(720, 1280);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(),
            servicioUbicacion: _ServicioUbicacionPacientePrueba(),
            proveedorTeselas: _TeselasPruebaMapa(),
          ),
        ),
      );
      await probador.pumpAndSettle();

      final cercaDeMi = find.byKey(const Key('botonCercaDeMiMapa'));
      final seleccionar = find.byKey(const Key('botonElegirEnMapa'));
      final verTodos = find.byKey(const Key('botonVerTodoRiobambaMapa'));
      expect(cercaDeMi, findsOneWidget);
      expect(seleccionar, findsOneWidget);
      expect(verTodos, findsOneWidget);

      // En 320 px de ancho se distribuyen en mas de una fila dentro del Wrap sin recortes.
      expect(
        probador.getTopLeft(verTodos).dy,
        greaterThan(probador.getTopLeft(cercaDeMi).dy),
      );
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Franja de resultados permanece oculta en carga inicial, GPS tardio y acciones sin confirmar; aparece tras acciones explicitas y conserva estado en mapa ampliado',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final completerGps = Completer<ResultadoUbicacionDispositivo>();
      final servicioUbicacionTardio = _ServicioUbicacionControladoPrueba(
        () => completerGps.future,
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(),
            servicioUbicacion: servicioUbicacionTardio,
            servicioGeoapify: _ServicioGeoapifySimulado((_) async {
              return const <DireccionGeoapify>[
                DireccionGeoapify(
                  nombre: 'Parque Maldonado',
                  direccion: 'Parque Maldonado, Riobamba',
                  latitud: -1.67098,
                  longitud: -78.64712,
                ),
              ];
            }),
            proveedorTeselas: _TeselasPruebaMapa(),
          ),
        ),
      );
      await probador.pumpAndSettle();

      // 1. Al cargar el directorio inicialmente no aparece la franja ni texto de encontrados.
      expect(find.byKey(const Key('franjaResultadosMapa')), findsNothing);
      expect(find.textContaining('encontrados'), findsNothing);
      expect(find.textContaining('encontrado'), findsNothing);

      // En mapa ampliado tampoco aparece mientras no haya accion explicita.
      await probador.ensureVisible(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('franjaResultadosMapaAmpliado')),
        findsNothing,
      );
      await probador.tap(find.byKey(const Key('botonCerrarMapaAmpliado')));
      await probador.pumpAndSettle();

      // 2. Resolver GPS inicial sin interaccion NO activa la franja.
      completerGps.complete(
        const ResultadoUbicacionDispositivo.obtenida(
          latitud: -1.6725,
          longitud: -78.6460,
        ),
      );
      await probador.pumpAndSettle();
      expect(find.byKey(const Key('franjaResultadosMapa')), findsNothing);
      expect(find.byKey(const Key('marcadorOrigenPaciente')), findsOneWidget);

      // 3. Activar "Seleccionar en el mapa" sin confirmar tampoco activa la franja.
      await probador.tap(find.byKey(const Key('botonElegirEnMapa')));
      await probador.pumpAndSettle();
      expect(find.byKey(const Key('franjaResultadosMapa')), findsNothing);

      // 4. Escribir y recibir sugerencias sin seleccionar NO activa la franja.
      await probador.enterText(
        find.byKey(const Key('campoBuscarDireccionMapa')),
        'Parque',
      );
      await probador.pump(const Duration(milliseconds: 500));
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('sugerenciaDireccionMapa_0')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('franjaResultadosMapa')), findsNothing);

      // 5. Seleccionar la sugerencia de direccion SI aplica busqueda y muestra la franja.
      await probador.tap(find.byKey(const Key('sugerenciaDireccionMapa_0')));
      await probador.pumpAndSettle();
      expect(find.byKey(const Key('franjaResultadosMapa')), findsOneWidget);
      expect(find.textContaining('cerca de este lugar'), findsOneWidget);

      // 6. Pulsar "Cerca de mi" actualiza la franja a "cerca de ti" y se conserva en mapa ampliado.
      await probador.tap(find.byKey(const Key('botonCercaDeMiMapa')));
      await probador.pumpAndSettle();
      expect(find.byKey(const Key('franjaResultadosMapa')), findsOneWidget);
      expect(
        find.text('2 profesionales encontrados cerca de ti'),
        findsOneWidget,
      );

      await probador.ensureVisible(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('franjaResultadosMapaAmpliado')),
        findsOneWidget,
      );
      expect(find.textContaining('cerca de ti'), findsWidgets);

      // 7. Pulsar "Ver todos" en mapa ampliado actualiza a "en Riobamba" y se mantiene al cerrar.
      await probador.tap(find.byKey(const Key('botonVerTodoRiobambaAmpliado')));
      await probador.pumpAndSettle();
      expect(find.textContaining('en Riobamba'), findsWidgets);

      await probador.tap(find.byKey(const Key('botonCerrarMapaAmpliado')));
      await probador.pumpAndSettle();
      expect(find.byKey(const Key('franjaResultadosMapa')), findsOneWidget);
      expect(find.textContaining('en Riobamba'), findsOneWidget);
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Ver todos encuadra todos los marcadores profesionales aunque el paciente este lejos, mantiene contador coherente y resiste GPS tardio en mapa normal y ampliado',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      // Paciente lejos (~17 km al norte) frente a 3 profesionales en el centro/sur de Riobamba.
      const pacienteLejos = LatLng(-1.52000, -78.64700);
      final completerGps = Completer<ResultadoUbicacionDispositivo>();
      final servicioUbicacionTardio = _ServicioUbicacionControladoPrueba(
        () => completerGps.future,
      );

      const tresProfesionales = <Profesional>[
        Profesional(
          id: 'vt-1',
          nombre: 'Dra. Uno Centro',
          especialidad: 'Psicología Clínica',
          especialidades: ['Psicología Clínica'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: 'Centro',
          direccionConsultorio: 'Parque Maldonado, Riobamba',
          latitud: -1.67098,
          longitud: -78.64712,
        ),
        Profesional(
          id: 'vt-2',
          nombre: 'Dr. Dos Oeste',
          especialidad: 'Psicología Familiar',
          especialidades: ['Psicología Familiar'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: 'Oeste',
          direccionConsultorio: 'Av. Daniel León Borja, Riobamba',
          latitud: -1.66500,
          longitud: -78.66200,
        ),
        Profesional(
          id: 'vt-3',
          nombre: 'Dra. Tres Sur',
          especialidad: 'Psicología Infantil',
          especialidades: ['Psicología Infantil'],
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: 'Sur',
          direccionConsultorio: 'Sector Sur, Riobamba',
          latitud: -1.68200,
          longitud: -78.63800,
        ),
      ];

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: tresProfesionales,
            ),
            servicioUbicacion: servicioUbicacionTardio,
            proveedorTeselas: _TeselasPruebaMapa(),
          ),
        ),
      );
      await probador.pumpAndSettle();

      // Pulsar "Ver todos" antes de que llegue el GPS tardio.
      await probador.tap(find.byKey(const Key('botonVerTodoRiobambaMapa')));
      await probador.pumpAndSettle();

      expect(
        find.text('3 profesionales encontrados en Riobamba'),
        findsOneWidget,
      );

      FlutterMap mapa = probador.widget<FlutterMap>(
        find.byKey(const Key('mapaGeoapify')),
      );
      final camara = mapa.mapController!;
      for (final p in tresProfesionales) {
        expect(
          camara.camera.visibleBounds.contains(LatLng(p.latitud, p.longitud)),
          isTrue,
        );
      }

      // Llega GPS tardio a 17 km: actualiza marcador de MiniBloom sin mover la camara lejos de los profesionales.
      completerGps.complete(
        ResultadoUbicacionDispositivo.obtenida(
          latitud: pacienteLejos.latitude,
          longitud: pacienteLejos.longitude,
        ),
      );
      await probador.pumpAndSettle();

      final rutaWidget = probador.widget<MapaConsultorioRuta>(
        find.byType(MapaConsultorioRuta),
      );
      expect(
        rutaWidget.ubicacionPaciente?.latitud,
        closeTo(pacienteLejos.latitude, 1e-4),
      );
      expect(
        rutaWidget.ubicacionPaciente?.longitud,
        closeTo(pacienteLejos.longitude, 1e-4),
      );
      for (final p in tresProfesionales) {
        expect(
          camara.camera.visibleBounds.contains(LatLng(p.latitud, p.longitud)),
          isTrue,
        );
      }
      // MiniBloom permanece en su coordenada real sin obligar a incluirlo en el encuadre.
      expect(camara.camera.visibleBounds.contains(pacienteLejos), isFalse);

      // Mover manualmente la camara hacia el paciente muestra a MiniBloom en su coordenada real y volver a pulsar "Ver todos" re-encuadra a los 3.
      camara.move(pacienteLejos, 15.0);
      await probador.pumpAndSettle();
      expect(find.byKey(const Key('marcadorOrigenPaciente')), findsOneWidget);
      expect(
        camara.camera.visibleBounds.contains(
          LatLng(
            tresProfesionales.first.latitud,
            tresProfesionales.first.longitud,
          ),
        ),
        isFalse,
      );

      await probador.tap(find.byKey(const Key('botonVerTodoRiobambaMapa')));
      await probador.pumpAndSettle();
      for (final p in tresProfesionales) {
        expect(
          camara.camera.visibleBounds.contains(LatLng(p.latitud, p.longitud)),
          isTrue,
        );
      }

      // Coherencia en mapa ampliado: conserva franja, contador y todos los marcadores encuadrados.
      await probador.ensureVisible(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('franjaResultadosMapaAmpliado')),
        findsOneWidget,
      );
      expect(
        find.text('3 profesionales encontrados en Riobamba'),
        findsWidgets,
      );

      final mapas = probador
          .widgetList<FlutterMap>(find.byKey(const Key('mapaGeoapify')))
          .toList();
      final camaraAmpliada = mapas.last.mapController!;
      for (final p in tresProfesionales) {
        expect(
          camaraAmpliada.camera.visibleBounds.contains(
            LatLng(p.latitud, p.longitud),
          ),
          isTrue,
        );
      }
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Carga mapa en Riobamba sin permiso GPS y con cero profesionales geolocalizados, manteniendo busqueda, seleccion manual y mapa ampliado',
    (probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: const <Profesional>[],
            ),
            servicioUbicacion: _ServicioUbicacionRechazadaPrueba(),
            servicioGeoapify: _ServicioGeoapifySimulado(
              (_) async => const <DireccionGeoapify>[],
            ),
            proveedorTeselas: _TeselasPruebaMapa(),
          ),
        ),
      );
      await probador.pumpAndSettle();

      // El mapa carga en Riobamba sin bloquearse ni mostrar MiniBloom
      expect(find.byKey(const Key('mapaGeoapify')), findsOneWidget);
      expect(find.byKey(const Key('marcadorOrigenPaciente')), findsNothing);
      expect(find.text('Estás aquí'), findsNothing);

      final mapa = probador.widget<FlutterMap>(
        find.byKey(const Key('mapaGeoapify')),
      );
      final centro = mapa.mapController!.camera.center;
      expect(centro.latitude, closeTo(-1.66355, 0.02));
      expect(centro.longitude, closeTo(-78.654646, 0.02));

      // Pulsar Cerca de mi sin ubicacion muestra explicacion sencilla sin inventar coordenadas
      await probador.tap(find.byKey(const Key('botonCercaDeMiMapa')));
      await probador.pumpAndSettle();
      expect(
        find.text(
          'No tenemos permiso de ubicación. Busca por dirección o elige una zona en el mapa.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('marcadorOrigenPaciente')), findsNothing);

      // Seleccionar en el mapa y ampliar mapa siguen disponibles
      expect(find.byKey(const Key('botonElegirEnMapa')), findsOneWidget);
      ScaffoldMessenger.of(
        probador.element(find.byKey(const Key('botonCercaDeMiMapa'))),
      ).hideCurrentSnackBar();
      await probador.pumpAndSettle();
      await probador.ensureVisible(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();
      expect(find.byKey(const Key('vistaMapaAmpliado')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('vistaMapaAmpliado')),
          matching: find.byKey(const Key('mapaGeoapify')),
        ),
        findsOneWidget,
      );
      expect(probador.takeException(), isNull);
    },
  );
}

class _ServicioUbicacionControladoPrueba extends ServicioUbicacionConsultorio {
  final Future<ResultadoUbicacionDispositivo> Function() alObtener;

  const _ServicioUbicacionControladoPrueba(this.alObtener);

  @override
  Future<ResultadoUbicacionDispositivo> obtenerUbicacionActual() => alObtener();
}

class _BundleSinMarcadorPaciente extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    if (key == 'assets/imagenes/mapa/marcador_paciente.png') {
      throw FlutterError('No se pudo cargar recurso de prueba.');
    }
    return rootBundle.load(key);
  }
}

class _ServicioGeoapifySimulado extends ServicioGeoapify {
  final Future<List<DireccionGeoapify>> Function(String texto) alBuscar;

  const _ServicioGeoapifySimulado(this.alBuscar);

  @override
  Future<List<DireccionGeoapify>> buscarDireccion(String texto) =>
      alBuscar(texto);

  @override
  Future<List<DireccionGeoapify>> autocompletarDireccion(String texto) =>
      alBuscar(texto);
}

class _TeselasPruebaMapa extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
        ),
      );
}

class _ServicioUbicacionPacientePrueba extends ServicioUbicacionConsultorio {
  @override
  Future<ResultadoUbicacionDispositivo> obtenerUbicacionActual() async {
    return const ResultadoUbicacionDispositivo.obtenida(
      latitud: -1.6725,
      longitud: -78.6460,
    );
  }
}

class _ServicioUbicacionRechazadaPrueba extends ServicioUbicacionConsultorio {
  int cantidadConsultas = 0;

  @override
  Future<ResultadoUbicacionDispositivo> obtenerUbicacionActual() async {
    cantidadConsultas++;
    return const ResultadoUbicacionDispositivo.fallo(
      EstadoUbicacionDispositivo.permisoRechazado,
      'Permiso de ubicación rechazado.',
    );
  }
}
