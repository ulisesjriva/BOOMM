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
      modalidad: 'Presencial',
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

      // Contador de resultados
      expect(find.text('3 profesionales encontrados'), findsOneWidget);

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

      expect(find.text('1 profesional encontrado'), findsOneWidget);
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

    expect(find.text('1 profesional encontrado'), findsOneWidget);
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

      expect(find.text('1 profesional encontrado'), findsOneWidget);
      expect(find.text('Limpiar filtros'), findsOneWidget);

      // Pulsa Limpiar filtros
      await probador.tap(find.text('Limpiar filtros'));
      await probador.pumpAndSettle();

      // Restablecido
      expect(find.text('3 profesionales encontrados'), findsOneWidget);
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

      expect(find.text('0 profesionales encontrados'), findsOneWidget);
      expect(find.text('No encontramos profesionales'), findsOneWidget);
      expect(find.text('Restablecer filtros'), findsOneWidget);

      // Pulsa restablecer filtros desde el estado vacio
      await probador.tap(find.text('Restablecer filtros'));
      await probador.pumpAndSettle();

      expect(find.text('3 profesionales encontrados'), findsOneWidget);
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
      expect(find.text('3 profesionales encontrados'), findsOneWidget);
    },
  );
}
