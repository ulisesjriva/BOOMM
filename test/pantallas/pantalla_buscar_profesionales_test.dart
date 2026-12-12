import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_ubicacion_consultorio.dart';
import 'package:boom/repositorios/repositorio_profesionales_simulado.dart';
import 'package:boom/modulos/paciente/componentes/tarjeta_profesional.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_buscar_profesionales.dart';
import 'package:boom/modulos/paciente/controladores/gestor_favoritos.dart';

class _ServicioUbicacionPruebaBuscar extends ServicioUbicacionConsultorio {
  final ResultadoUbicacionDispositivo resultado;

  const _ServicioUbicacionPruebaBuscar(this.resultado);

  @override
  Future<ResultadoUbicacionDispositivo> obtenerUbicacionActual() async =>
      resultado;
}

void main() {
  final List<Profesional> profesionalesPrueba = [
    const Profesional(
      id: 'test-1',
      nombre: 'Dra. María López',
      especialidad: 'Psicología Clínica',
      especialidades: ['Psicología Clínica'],
      modalidad: 'Presencial',
      descripcion: 'Atención clínica para ansiedad y depresión en adultos.',
      servicios: 'Psicoterapia individual, Evaluación psicológica',
      disponibilidadTexto: 'Disponible hoy 15:00',
      distanciaTexto: '1.2 km (aprox.)',
      direccionConsultorio: 'Centro de Riobamba',
      latitud: -1.67098,
      longitud: -78.64712,
      calificacion: 4.9,
    ),
    const Profesional(
      id: 'test-2',
      nombre: 'Dr. Carlos Pérez',
      especialidad: 'Psicología Familiar',
      modalidad: 'Presencial',
      disponibilidadTexto: 'Disponible mañana',
      distanciaTexto: '2.4 km (aprox.)',
      direccionConsultorio: 'La Estación',
      latitud: -1.66645,
      longitud: -78.65311,
      calificacion: 4.8,
    ),
    const Profesional(
      id: 'test-3',
      nombre: 'Lic. David Morales',
      especialidad: 'Psicoterapia Cognitiva',
      modalidad: 'Virtual',
      disponibilidadTexto: 'Disponible hoy 17:30',
      distanciaTexto: '1.8 km (aprox.)',
      direccionConsultorio: 'Parque Maldonado',
      latitud: -1.67230,
      longitud: -78.64920,
      calificacion: 4.7,
    ),
  ];

  Widget crearPantallaDePrueba() {
    final repositorio = RepositorioProfesionalesSimulado(
      fuenteDatos: profesionalesPrueba,
    );
    return MaterialApp(
      theme: TemaPsicobloom.obtenerTema(),
      home: PantallaBuscarProfesionales(repositorio: repositorio),
    );
  }

  setUp(() {
    GestorFavoritos.instancia.limpiar();
  });

  testWidgets(
    'Verificacion de renderizado de elementos en PantallaBuscarProfesionales',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      await probador.pumpWidget(crearPantallaDePrueba());
      await probador.pumpAndSettle();

      // Cabecera e identidad: banner ilustrado sin titulo duplicado ni icono anterior
      expect(find.text('PsicoBloom'), findsOneWidget);
      expect(find.text('Buscar profesional'), findsNothing);
      expect(find.byKey(const Key('iconoEncabezadoBuscar')), findsNothing);
      expect(find.byKey(const Key('bannerBuscarProfesional')), findsOneWidget);
      expect(find.text('Encuentra el apoyo que necesitas'), findsOneWidget);
      final imgBanner = probador.widget<Image>(
        find.descendant(
          of: find.byKey(const Key('bannerBuscarProfesional')),
          matching: find.byType(Image),
        ),
      );
      expect(
        (imgBanner.image as AssetImage).assetName,
        'assets/imagenes/banner_buscar_profesional.jpg',
      );

      // Campo de busqueda
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Nombre, especialidad o palabra clave'), findsOneWidget);

      // Los 4 filtros
      expect(find.text('Especialidad'), findsOneWidget);
      expect(find.text('Disponibilidad'), findsOneWidget);
      expect(find.text('Modalidad'), findsOneWidget);
      expect(find.text('Cercanía'), findsOneWidget);

      // Estado inicial sin busqueda ni filtros
      expect(find.text('Explora profesionales'), findsOneWidget);
      expect(find.text('3 profesionales disponibles'), findsOneWidget);

      // Profesionales renderizados con el mismo diseno compacto de Inicio (sin calendario en tarjeta)
      expect(find.text('Dra. María López'), findsOneWidget);
      expect(find.text('Dr. Carlos Pérez'), findsOneWidget);
      expect(find.text('Lic. David Morales'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(TarjetaProfesional),
          matching: find.byIcon(Icons.calendar_today_outlined),
        ),
        findsNothing,
      );
      expect(find.text('Consulta de perfil disponible'), findsNothing);

      // Barra de navegacion inferior con pestaña Buscar activa
      expect(find.text('Inicio'), findsOneWidget);
      expect(find.text('Buscar'), findsOneWidget);
      expect(find.text('Mapa'), findsOneWidget);
    },
  );

  testWidgets(
    'Busqueda textual por nombre filtra los resultados correctamente',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      await probador.pumpWidget(crearPantallaDePrueba());
      await probador.pumpAndSettle();

      // Escribe "María" en el buscador
      await probador.enterText(find.byType(TextField), 'María');
      await probador.pumpAndSettle();

      expect(find.text('Resultados para María'), findsOneWidget);
      expect(find.text('1 coincidencia'), findsOneWidget);
      expect(find.text('Dra. María López'), findsOneWidget);
      expect(find.text('Dr. Carlos Pérez'), findsNothing);
      expect(find.text('Lic. David Morales'), findsNothing);
    },
  );

  testWidgets('Busqueda textual por especialidad ignora mayusculas y tildes', (
    WidgetTester probador,
  ) async {
    probador.view.physicalSize = const Size(1080, 2400);
    probador.view.devicePixelRatio = 2.0;
    addTearDown(probador.view.resetPhysicalSize);
    addTearDown(probador.view.resetDevicePixelRatio);

    await probador.pumpWidget(crearPantallaDePrueba());
    await probador.pumpAndSettle();

    // Escribe "familiar" sin tildes ni mayusculas
    await probador.enterText(find.byType(TextField), 'familiar');
    await probador.pumpAndSettle();

    expect(find.text('Resultados para familiar'), findsOneWidget);
    expect(find.text('1 coincidencia'), findsOneWidget);
    expect(find.text('Dr. Carlos Pérez'), findsOneWidget);
    expect(find.text('Dra. María López'), findsNothing);
  });

  testWidgets('Filtrado por modalidad y combinacion con busqueda', (
    WidgetTester probador,
  ) async {
    probador.view.physicalSize = const Size(1080, 2400);
    probador.view.devicePixelRatio = 2.0;
    addTearDown(probador.view.resetPhysicalSize);
    addTearDown(probador.view.resetDevicePixelRatio);

    await probador.pumpWidget(crearPantallaDePrueba());
    await probador.pumpAndSettle();

    // Abre el selector de Modalidad
    await probador.tap(find.text('Modalidad'));
    await probador.pumpAndSettle();

    expect(find.text('Filtrar por Modalidad'), findsOneWidget);

    // Selecciona Virtual dentro del listado del modal (evita coincidencia ambigua con el fondo)
    await probador.tap(
      find.descendant(
        of: find.byKey(const Key('listaOpcionesFiltro')),
        matching: find.text('Virtual'),
      ),
    );
    await probador.pumpAndSettle();

    // Comprueba que solo aparece el profesional virtual
    expect(find.text('Resultados filtrados'), findsOneWidget);
    expect(find.text('1 profesional encontrado'), findsOneWidget);
    expect(find.text('Lic. David Morales'), findsOneWidget);
    expect(find.text('Dra. María López'), findsNothing);
  });

  testWidgets(
    'Boton Limpiar filtros restablece los resultados y el campo de texto',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      await probador.pumpWidget(crearPantallaDePrueba());
      await probador.pumpAndSettle();

      // Escribe un texto
      await probador.enterText(find.byType(TextField), 'Carlos');
      await probador.pumpAndSettle();

      expect(find.text('Resultados para Carlos'), findsOneWidget);
      expect(find.text('1 coincidencia'), findsOneWidget);
      expect(find.text('Limpiar filtros'), findsOneWidget);

      // Pulsa Limpiar filtros
      await probador.tap(find.text('Limpiar filtros'));
      await probador.pumpAndSettle();

      // Restablecido
      expect(find.text('Explora profesionales'), findsOneWidget);
      expect(find.text('3 profesionales disponibles'), findsOneWidget);
      expect(find.text('Dra. María López'), findsOneWidget);
      expect(find.text('Dr. Carlos Pérez'), findsOneWidget);
      expect(find.text('Lic. David Morales'), findsOneWidget);
    },
  );

  testWidgets(
    'Muestra estado vacio cuando no hay coincidencias con boton de restablecer',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      await probador.pumpWidget(crearPantallaDePrueba());
      await probador.pumpAndSettle();

      // Escribe un termino inexistente
      await probador.enterText(find.byType(TextField), 'TerminoInexistenteXYZ');
      await probador.pumpAndSettle();

      expect(
        find.text('Resultados para TerminoInexistenteXYZ'),
        findsOneWidget,
      );
      expect(find.text('0 coincidencias'), findsOneWidget);
      expect(
        find.text('No encontramos profesionales que coincidan con tu búsqueda'),
        findsOneWidget,
      );
      expect(find.text('Mostrar todos los profesionales'), findsOneWidget);
      expect(find.text('Limpiar filtros'), findsNothing);
      expect(find.text('Ordenar'), findsNothing);

      // Pulsa Mostrar todos los profesionales desde el estado vacio
      await probador.tap(find.text('Mostrar todos los profesionales'));
      await probador.pumpAndSettle();

      expect(find.text('Explora profesionales'), findsOneWidget);
      expect(find.text('3 profesionales disponibles'), findsOneWidget);
      expect(find.text('Dra. María López'), findsOneWidget);
    },
  );

  testWidgets(
    'Navegacion entre pestanas abre la pantalla preliminar del mapa',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      await probador.pumpWidget(crearPantallaDePrueba());
      await probador.pumpAndSettle();

      // Pulsa Mapa y navega a PantallaMapaProfesionales
      await probador.tap(find.text('Mapa'));
      await probador.pumpAndSettle();

      expect(find.text('Encuentra atención cerca de ti'), findsOneWidget);
      expect(find.byKey(const Key('areaPreliminarMapa')), findsOneWidget);
      expect(find.text('Profesionales disponibles'), findsOneWidget);
    },
  );

  testWidgets(
    'Filtro de cercania muestra opciones y maneja permiso GPS denegado sin romper busqueda',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final repositorio = RepositorioProfesionalesSimulado(
        fuenteDatos: profesionalesPrueba,
      );
      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaBuscarProfesionales(
            repositorio: repositorio,
            servicioUbicacion: const _ServicioUbicacionPruebaBuscar(
              ResultadoUbicacionDispositivo.fallo(
                EstadoUbicacionDispositivo.permisoRechazado,
                'Permiso rechazado',
              ),
            ),
          ),
        ),
      );
      await probador.pumpAndSettle();

      await probador.tap(find.text('Cercanía'));
      await probador.pumpAndSettle();

      expect(find.text('Filtrar por Cercanía'), findsOneWidget);
      expect(find.text('Más cercanos'), findsOneWidget);
      expect(find.text('Menor tiempo de ruta'), findsOneWidget);
      expect(find.text('Menor distancia'), findsOneWidget);

      await probador.tap(
        find.descendant(
          of: find.byKey(const Key('listaOpcionesFiltro')),
          matching: find.text('Más cercanos'),
        ),
      );
      await probador.pumpAndSettle();

      expect(find.byKey(const Key('avisoCercaniaBusqueda')), findsOneWidget);
      expect(find.text('Resultados filtrados'), findsOneWidget);
      expect(find.text('3 profesionales encontrados'), findsOneWidget);
    },
  );

  testWidgets(
    'Busqueda por palabras clave encuentra profesionales por descripcion y servicios ignorando tildes',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      await probador.pumpWidget(crearPantallaDePrueba());
      await probador.pumpAndSettle();

      await probador.enterText(find.byType(TextField), 'depresion');
      await probador.pumpAndSettle();

      expect(find.text('Resultados para depresion'), findsOneWidget);
      expect(find.text('1 coincidencia'), findsOneWidget);
      expect(find.text('Dra. María López'), findsOneWidget);
      expect(find.text('Dr. Carlos Pérez'), findsNothing);

      await probador.enterText(find.byType(TextField), 'ansiedad adultos');
      await probador.pumpAndSettle();

      expect(find.text('Resultados para ansiedad adultos'), findsOneWidget);
      expect(find.text('1 coincidencia'), findsOneWidget);
      expect(find.text('Dra. María López'), findsOneWidget);
    },
  );

  testWidgets(
    'Menu Ordenar muestra solo Nombre (A-Z) y Especialidad (A-Z) y desempata por nombre',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      const profesionalesOrdenPrueba = [
        Profesional(
          id: 'ord-1',
          nombre: 'Dr. Zacarías Vega',
          especialidad: 'Psicología Clínica',
          modalidad: 'Presencial',
          disponibilidadTexto: 'Consulta disponible',
          distanciaTexto: 'Centro',
          direccionConsultorio: 'Centro de Riobamba',
          latitud: -1.67098,
          longitud: -78.64712,
        ),
        Profesional(
          id: 'ord-2',
          nombre: 'Dra. Ana Castro',
          especialidad: 'Psicología Clínica',
          modalidad: 'Presencial',
          disponibilidadTexto: 'Consulta disponible',
          distanciaTexto: 'Centro',
          direccionConsultorio: 'Centro de Riobamba',
          latitud: -1.67098,
          longitud: -78.64712,
        ),
        Profesional(
          id: 'ord-3',
          nombre: 'Lic. Bruno Paredes',
          especialidad: 'Psicología Familiar',
          modalidad: 'Virtual',
          disponibilidadTexto: 'Consulta disponible',
          distanciaTexto: 'Virtual',
          direccionConsultorio: 'Riobamba',
          latitud: -1.67098,
          longitud: -78.64712,
        ),
      ];

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaBuscarProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: profesionalesOrdenPrueba,
            ),
          ),
        ),
      );
      await probador.pumpAndSettle();

      // Orden inicial por Nombre (A-Z): Ana, Bruno, Zacarias.
      var tarjetas = probador
          .widgetList<TarjetaProfesional>(find.byType(TarjetaProfesional))
          .map((t) => t.profesional.nombre)
          .toList();
      expect(tarjetas, <String>[
        'Dra. Ana Castro',
        'Lic. Bruno Paredes',
        'Dr. Zacarías Vega',
      ]);

      // Abre el menu Ordenar y verifica que no exista Mayor calificacion.
      await probador.tap(find.text('Ordenar'));
      await probador.pumpAndSettle();

      expect(find.text('Nombre (A-Z)'), findsOneWidget);
      expect(find.text('Especialidad (A-Z)'), findsOneWidget);
      expect(find.text('Mayor calificación'), findsNothing);

      // Selecciona Especialidad (A-Z): Psicologia Clinica (Ana antes que Zacarias), luego Familiar.
      await probador.tap(find.text('Especialidad (A-Z)'));
      await probador.pumpAndSettle();

      tarjetas = probador
          .widgetList<TarjetaProfesional>(find.byType(TarjetaProfesional))
          .map((t) => t.profesional.nombre)
          .toList();
      expect(tarjetas, <String>[
        'Dra. Ana Castro',
        'Dr. Zacarías Vega',
        'Lic. Bruno Paredes',
      ]);
    },
  );
}
