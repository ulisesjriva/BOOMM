import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boom/modelos/filtro_profesional.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/componentes/tarjeta_profesional.dart';
import 'package:boom/modulos/paciente/controladores/gestor_favoritos.dart';
import 'package:boom/modulos/paciente/servicios/servicio_rutas_consultorio.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_mapa_profesionales.dart';
import 'package:boom/modulos/profesional/servicios/servicio_ubicacion_consultorio.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/repositorios/repositorio_profesionales.dart';
import 'package:boom/repositorios/repositorio_profesionales_simulado.dart';

class _RepositorioConError implements RepositorioProfesionales {
  bool fallar = true;
  final List<Profesional> profesionalesRespaldo;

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
  });

  testWidgets(
    'PantallaMapaProfesionales muestra encabezado, area preliminar, profesionales aprobados y abre perfil publico',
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

      // A. Encabezado: banner ilustrado sin titulo duplicado ni icono anterior
      expect(find.text('Profesionales en Riobamba'), findsNothing);
      expect(find.byKey(const Key('iconoEncabezadoMapa')), findsNothing);
      expect(find.byKey(const Key('bannerMapaProfesionales')), findsOneWidget);
      expect(find.text('Encuentra atención cerca de ti'), findsOneWidget);
      final imgBanner = probador.widget<Image>(
        find.descendant(
          of: find.byKey(const Key('bannerMapaProfesionales')),
          matching: find.byType(Image),
        ),
      );
      expect(
        (imgBanner.image as AssetImage).assetName,
        'assets/imagenes/banner_mapa_profesionales.jpg',
      );

      // B. Area del mapa con marcadores con foto/iniciales, tarjetas compactas y ampliacion
      expect(find.byKey(const Key('areaPreliminarMapa')), findsOneWidget);
      expect(find.text('2 profesionales · 2 ubicaciones'), findsOneWidget);
      expect(find.byKey(const Key('botonAmpliarMapa')), findsOneWidget);
      expect(
        find.byKey(const Key('tarjetaSelectorMapa_prof-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('tarjetaSelectorMapa_prof-2')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('tarjetaProfesionalSeleccionadoMapa')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('botonVerPerfilMapa')), findsOneWidget);
      expect(find.byKey(const Key('botonCalcularRutaMapa')), findsOneWidget);

      // C. Seccion Profesionales disponibles con tarjetas compactas (sin etiqueta verde ni calendario)
      expect(find.text('Profesionales disponibles'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(TarjetaProfesional),
          matching: find.byIcon(Icons.calendar_today_outlined),
        ),
        findsNothing,
      );
      expect(find.text('Consulta de perfil disponible'), findsNothing);
      expect(find.text('Dra. Valeria Andrade'), findsWidgets);
      expect(find.text('Psicología Clínica, Terapia Cognitiva'), findsWidgets);
      expect(find.text('Presencial'), findsOneWidget);
      expect(
        find.text('Av. Daniel León Borja y Lavalle, Riobamba'),
        findsWidgets,
      );

      expect(find.text('Dr. Mateo Salazar'), findsWidgets);
      expect(
        find.text('Calle Primera Constituyente, Riobamba'),
        findsOneWidget,
      );

      // D. Barra de navegacion inferior
      expect(find.text('Inicio'), findsOneWidget);
      expect(find.text('Buscar'), findsOneWidget);
      expect(find.text('Mapa'), findsOneWidget);
      expect(find.text('Citas'), findsOneWidget);
      expect(find.text('Perfil'), findsOneWidget);

      // Boton Ver perfil abre el perfil publico del profesional
      await probador.tap(find.text('Ver perfil').first);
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
        find.text('No hay profesionales aprobados disponibles'),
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
          'No pudimos cargar los profesionales disponibles en este momento.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('PostgrestException'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);

      repositorioError.fallar = false;
      await probador.ensureVisible(find.text('Reintentar'));
      await probador.pumpAndSettle();
      await probador.tap(find.text('Reintentar'));
      await probador.pumpAndSettle();

      expect(find.text('Dra. Valeria Andrade'), findsWidgets);
    },
  );

  testWidgets(
    'PantallaMapaProfesionales calcula ruta vial, distancia y tiempo estimado hacia el consultorio seleccionado',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final repositorio = RepositorioProfesionalesSimulado(
        fuenteDatos: profesionalesAprobadosPrueba,
      );
      final servicioUbicacion = _ServicioUbicacionPacientePrueba();
      final servicioRutas = ServicioRutasConsultorio(
        invocadorFuncionRuta:
            ({
              required origenLatitud,
              required origenLongitud,
              required destinoLatitud,
              required destinoLongitud,
            }) async {
              return <String, dynamic>{
                'puntosRuta': <Map<String, double>>[
                  {'latitud': origenLatitud, 'longitud': origenLongitud},
                  {'latitud': -1.6698, 'longitud': -78.6495},
                  {'latitud': destinoLatitud, 'longitud': destinoLongitud},
                ],
                'distanciaMetros': 1450.0,
                'duracionEstimadaSegundos': 310,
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
            servicioUbicacion: servicioUbicacion,
            servicioRutas: servicioRutas,
          ),
        ),
      );
      await probador.pumpAndSettle();

      final botonRuta = find.byKey(const Key('botonCalcularRutaMapa'));
      await probador.ensureVisible(botonRuta);
      await probador.pumpAndSettle();
      await probador.tap(botonRuta);
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('tarjetaResumenRutaConsultorio')),
        findsOneWidget,
      );
      expect(find.text('En auto · 6 min aprox.'), findsOneWidget);
      expect(find.text('Recorrido: 1.5 km'), findsOneWidget);
      expect(
        find.text(
          'Tiempo estimado según la vía (no incluye tráfico en tiempo real).',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'PantallaMapaProfesionales sincroniza marcador y tarjeta, limpia ruta al cambiar, maneja foto ausente y abre mapa ampliado',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final repositorio = RepositorioProfesionalesSimulado(
        fuenteDatos: profesionalesAprobadosPrueba,
      );
      final servicioUbicacion = _ServicioUbicacionPacientePrueba();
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
                  {'latitud': -1.6698, 'longitud': -78.6495},
                  {'latitud': destinoLatitud, 'longitud': destinoLongitud},
                ],
                'distanciaMetros': 1450.0,
                'duracionEstimadaSegundos': 310,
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

      // 1. Fotografia ausente: muestra iniciales sin errores
      expect(find.text('DV'), findsWidgets);
      expect(find.text('DM'), findsWidgets);

      // 2. Calcular ruta para prof-1
      final botonRuta = find.byKey(const Key('botonCalcularRutaMapa'));
      await probador.ensureVisible(botonRuta);
      await probador.pumpAndSettle();
      await probador.tap(botonRuta.hitTestable());
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('tarjetaResumenRutaConsultorio')),
        findsOneWidget,
      );

      // 3. Seleccionar prof-2 desde su tarjeta limpia la ruta anterior y actualiza la ficha
      final tarjetaProf2 = find.byKey(const Key('tarjetaSelectorMapa_prof-2'));
      await probador.ensureVisible(tarjetaProf2);
      await probador.pumpAndSettle();
      await probador.tap(tarjetaProf2);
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

      // 4. Seleccionar prof-1 desde el marcador en el mapa actualiza la tarjeta seleccionada
      final marcadorProf1 = find.byKey(const Key('marcadorConsultorio_prof-1'));
      await probador.ensureVisible(marcadorProf1);
      await probador.pumpAndSettle();
      await probador.tap(marcadorProf1);
      await probador.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('tarjetaProfesionalSeleccionadoMapa')),
          matching: find.text('Dra. Valeria Andrade'),
        ),
        findsOneWidget,
      );

      // 5. Abrir vista ampliada conservando seleccion y atribuciones, y cerrar limpiamente
      final botonAmpliar = find.byKey(const Key('botonAmpliarMapa'));
      await probador.ensureVisible(botonAmpliar);
      await probador.pumpAndSettle();
      await probador.tap(botonAmpliar);
      await probador.pumpAndSettle();

      expect(find.byKey(const Key('vistaMapaAmpliado')), findsOneWidget);
      expect(find.text('Powered by Geoapify'), findsOneWidget);
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);

      await probador.tap(find.byKey(const Key('botonCerrarMapaAmpliado')));
      await probador.pumpAndSettle();
      expect(find.byKey(const Key('vistaMapaAmpliado')), findsNothing);
      expect(find.byKey(const Key('areaPreliminarMapa')), findsOneWidget);
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Agrupa 20 profesionales en una misma ubicacion, abre panel desplazable sin Ver mas, ordena A-Z y navega al perfil',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      // Genera 20 profesionales en desorden alfabetico compartiendo el mismo edificio.
      final profesionalesMismoEdificio = List<Profesional>.generate(20, (
        indice,
      ) {
        final numero = 20 - indice;
        final numeroTexto = numero.toString().padLeft(2, '0');
        return Profesional(
          id: 'ed-prof-$numeroTexto',
          nombre: 'Especialista $numeroTexto',
          especialidad: 'Psicología Clínica',
          especialidades: const ['Psicología Clínica'],
          modalidad: 'Presencial',
          descripcion: 'Perfil detallado del Especialista $numeroTexto.',
          disponibilidadTexto: 'Consulta disponible',
          distanciaTexto: 'Edificio Torre Salud',
          direccionConsultorio:
              'Edificio Torre Salud, Av. Daniel León Borja, Consultorio $numero',
          latitud: -1.66850,
          longitud: -78.65120,
        );
      });

      final repositorio = RepositorioProfesionalesSimulado(
        fuenteDatos: profesionalesMismoEdificio,
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMapaProfesionales(
            repositorio: repositorio,
            servicioUbicacion: _ServicioUbicacionPacientePrueba(),
          ),
        ),
      );
      await probador.pumpAndSettle();

      // Distingue claramente 20 profesionales y 1 ubicacion.
      expect(find.text('20 profesionales · 1 ubicación'), findsOneWidget);

      // Marcador agrupado con el numero 20 en el mapa.
      final marcadorAgrupado = find.byKey(
        const Key('marcadorConsultorio_ubicacion_-1.66850_-78.65120'),
      );
      expect(marcadorAgrupado, findsOneWidget);
      expect(
        find.descendant(of: marcadorAgrupado, matching: find.text('20')),
        findsOneWidget,
      );

      // Tocar el marcador agrupado abre el panel inferior con todos los profesionales.
      await probador.tap(marcadorAgrupado);
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('panelProfesionalesAreaMapa')),
        findsOneWidget,
      );
      expect(find.text('20 profesionales'), findsOneWidget);
      expect(find.textContaining('Ver más'), findsNothing);
      expect(find.textContaining('Ver 5 más'), findsNothing);

      // El primero en el panel es Especialista 01 (orden alfabetico A-Z).
      expect(
        find.byKey(const Key('itemProfesionalArea_ed-prof-01')),
        findsOneWidget,
      );

      // Desplazar dentro del panel hasta el profesional numero 20 y abrir su perfil.
      final listaPanel = find.descendant(
        of: find.byKey(const Key('listaProfesionalesAreaMapa')),
        matching: find.byType(Scrollable),
      );
      final ultimoProfesional = find.byKey(
        const Key('itemProfesionalArea_ed-prof-20'),
      );
      await probador.scrollUntilVisible(
        ultimoProfesional,
        260,
        scrollable: listaPanel,
      );
      await probador.pumpAndSettle();
      expect(ultimoProfesional, findsOneWidget);

      final botonPerfil20 = find.byKey(
        const Key('botonVerPerfilArea_ed-prof-20'),
      );
      await probador.ensureVisible(botonPerfil20);
      await probador.pumpAndSettle();
      await probador.tap(botonPerfil20);
      await probador.pumpAndSettle();

      expect(find.text('Perfil del profesional'), findsOneWidget);
      expect(
        find.text('Perfil detallado del Especialista 20.'),
        findsOneWidget,
      );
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

      // Solo consulto permiso una vez al abrir y no bloqueo la carga del mapa.
      expect(servicioSinPermiso.cantidadConsultas, 1);
      expect(find.text('50 profesionales · 1 ubicación'), findsOneWidget);

      final marcador50 = find.byKey(
        const Key('marcadorConsultorio_ubicacion_-1.67120_-78.64810'),
      );
      expect(marcador50, findsOneWidget);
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
    'Agrupa ubicaciones cercanas por area y permite acercar para separarlas',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      // Dos edificios separados ~90 metros (a zoom 15 se agrupan en 1 area de 2 ubicaciones).
      const dosEdificiosCercanos = [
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
              fuenteDatos: dosEdificiosCercanos,
            ),
            servicioUbicacion: _ServicioUbicacionPacientePrueba(),
          ),
        ),
      );
      await probador.pumpAndSettle();

      // Hay 2 profesionales en 2 ubicaciones distintas, agrupados inicialmente en 1 area.
      expect(find.text('2 profesionales · 2 ubicaciones'), findsOneWidget);

      final tarjetaArea = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key as ValueKey<String>).value.startsWith(
              'tarjetaSelectorAreaMapa_area_',
            ),
      );
      expect(tarjetaArea, findsOneWidget);

      await probador.tap(tarjetaArea);
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('panelProfesionalesAreaMapa')),
        findsOneWidget,
      );
      expect(find.text('2 ubicaciones'), findsOneWidget);
      expect(find.byKey(const Key('botonAcercarAreaMapa')), findsOneWidget);

      // Al pulsar "Acercar para ver ubicaciones separadas", el zoom sube y separa los 2 edificios.
      await probador.tap(find.byKey(const Key('botonAcercarAreaMapa')));
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('marcadorConsultorio_ed-a-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('marcadorConsultorio_ed-b-1')),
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

      // Nunca calcula rutas viales automaticamente al cargar el mapa.
      expect(invocacionesRuta, 0);

      final marcador = find.byKey(
        const Key('marcadorConsultorio_ubicacion_-1.66850_-78.65120'),
      );
      await probador.tap(marcador);
      await probador.pumpAndSettle();

      // Abrir el panel tampoco dispara rutas automaticas.
      expect(invocacionesRuta, 0);

      // Pulsar "Como llegar" sobre Dr. Bruno Paz calcula la ruta y actualiza la ficha.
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
        invocadorFuncionRuta:
            ({
              required origenLatitud,
              required origenLongitud,
              required destinoLatitud,
              required destinoLongitud,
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

      // Abre el mapa ampliado y solicita "Como llegar" desde el panel del area.
      await probador.tap(find.byKey(const Key('botonAmpliarMapa')));
      await probador.pumpAndSettle();
      expect(find.byKey(const Key('vistaMapaAmpliado')), findsOneWidget);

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
      expect(
        find.byKey(const Key('transporteAmpliado_caminando')),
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
