import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:boom/nucleo/idioma/controlador_idioma_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/modelos/especialidad.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/servicios/servicio_calificaciones_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_favoritos_paciente.dart';
import 'package:boom/modulos/profesional/servicios/servicio_ubicacion_consultorio.dart';
import 'package:boom/repositorios/repositorio_especialidades.dart';
import 'package:boom/repositorios/repositorio_profesionales_simulado.dart';
import 'package:boom/repositorios/repositorio_profesionales_supabase.dart';
import 'package:boom/modulos/paciente/componentes/tarjeta_profesional.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_buscar_profesionales.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_mapa_profesionales.dart';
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
    GestorFavoritos.instancia.restablecerServicio();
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

      expect(find.byType(PantallaMapaProfesionales), findsOneWidget);
      expect(find.text('Encuentra atención cerca de ti'), findsOneWidget);
      expect(find.byKey(const Key('areaPreliminarMapa')), findsOneWidget);
      expect(
        find.byKey(const Key('encabezadoBusquedaUbicacionMapa')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('mensajeSeleccionUbicacionMapa')),
        findsOneWidget,
      );
      expect(
        find.text('Toca un punto del mapa para ver quién atiende ahí.'),
        findsOneWidget,
      );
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

      // Abre el menu Ordenar y verifica las tres opciones disponibles.
      await probador.tap(find.text('Ordenar'));
      await probador.pumpAndSettle();

      expect(find.text('Nombre (A-Z)'), findsOneWidget);
      expect(find.text('Especialidad (A-Z)'), findsOneWidget);
      expect(find.text('Mayor calificación'), findsOneWidget);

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

  testWidgets(
    'Selector Todos | Favoritos filtra guardados, distingue estados vacios y permite abrir perfil/horarios sin auto-reservar',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final favoritosPorCuenta = <String, Set<String>>{
        'pac-1': <String>{},
        'pac-2': <String>{'test-3'},
      };
      var usuarioActual = 'pac-1';
      var llamadasAgregar = 0;
      var llamadasQuitar = 0;

      final servicioFavoritos = ServicioFavoritosPaciente(
        lectorUsuarioActualId: () => usuarioActual,
        ejecutorRpc: (nombre, {parametros}) async {
          final guardados = favoritosPorCuenta[usuarioActual]!;
          if (nombre == 'listar_favoritos_paciente') {
            return guardados
                .map(
                  (id) => <String, dynamic>{
                    'id_profesional': id,
                    'id_usuario': id,
                  },
                )
                .toList();
          }
          if (nombre == 'agregar_favorito_paciente') {
            llamadasAgregar++;
            final idProf = parametros?['p_id_profesional'] as String;
            guardados.add(idProf);
            return <String, dynamic>{
              'id_profesional': idProf,
              'id_usuario': idProf,
              'es_favorito': true,
            };
          }
          if (nombre == 'quitar_favorito_paciente') {
            llamadasQuitar++;
            final idProf = parametros?['p_id_profesional'] as String;
            guardados.remove(idProf);
            return <String, dynamic>{
              'id_profesional': idProf,
              'id_usuario': idProf,
              'es_favorito': false,
            };
          }
          throw StateError('RPC inesperada: $nombre');
        },
      );

      final repositorio = RepositorioProfesionalesSimulado(
        fuenteDatos: profesionalesPrueba,
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaBuscarProfesionales(
            repositorio: repositorio,
            servicioFavoritos: servicioFavoritos,
          ),
        ),
      );
      await probador.pumpAndSettle();

      // 1. Selector compacto Todos | Favoritos visible.
      expect(
        find.byKey(const Key('selectorTodosProfesionales')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('selectorFavoritosProfesionales')),
        findsOneWidget,
      );

      // 2. Sin favoritos guardados: muestra estado vacio especifico y vuelve a Todos.
      await probador.tap(
        find.byKey(const Key('selectorFavoritosProfesionales')),
      );
      await probador.pumpAndSettle();
      expect(
        find.text('Aún no tienes profesionales guardados en favoritos'),
        findsOneWidget,
      );

      await probador.tap(
        find.byKey(const Key('botonExplorarDesdeFavoritosVacios')),
      );
      await probador.pumpAndSettle();
      expect(find.byType(TarjetaProfesional), findsNWidgets(3));

      // 3. Guarda a test-1 como favorito con persistencia real.
      await probador.ensureVisible(
        find.byKey(const Key('botonFavorito_test-1')),
      );
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonFavorito_test-1')));
      await probador.pumpAndSettle();
      expect(llamadasAgregar, 1);
      expect(favoritosPorCuenta['pac-1'], contains('test-1'));

      // Cambia a Favoritos: muestra solo Dra. María López y conserva busqueda/filtros.
      await probador.tap(
        find.byKey(const Key('selectorFavoritosProfesionales')),
      );
      await probador.pumpAndSettle();
      expect(find.byType(TarjetaProfesional), findsOneWidget);
      expect(find.text('Dra. María López'), findsOneWidget);

      // Filtra dentro de Favoritos por un texto sin coincidencias -> estado vacio distinto.
      await probador.enterText(find.byType(TextField), 'David');
      await probador.pumpAndSettle();
      expect(
        find.text('Ninguno de tus favoritos coincide con tu búsqueda'),
        findsOneWidget,
      );
      expect(
        find.text('Aún no tienes profesionales guardados en favoritos'),
        findsNothing,
      );

      await probador.tap(find.byKey(const Key('botonLimpiarFiltrosFavoritos')));
      await probador.pumpAndSettle();
      expect(find.text('Dra. María López'), findsOneWidget);

      // 4. Abre perfil desde Favoritos y verifica acceso a Consultar disponibilidad sin auto-reserva.
      await probador.tap(find.text('Ver perfil').first);
      await probador.pumpAndSettle();
      expect(find.text('Perfil del profesional'), findsOneWidget);
      expect(
        find.byKey(const Key('botonConsultarHorariosProfesional')),
        findsOneWidget,
      );
      expect(find.text('Consultar horarios'), findsOneWidget);

      await probador.pageBack();
      await probador.pumpAndSettle();

      // 5. Quita de favoritos desde la vista Favoritos.
      await probador.tap(find.byKey(const Key('botonFavorito_test-1')));
      await probador.pumpAndSettle();
      expect(llamadasQuitar, 1);
      expect(
        find.text('Aún no tienes profesionales guardados en favoritos'),
        findsOneWidget,
      );

      // 6. Aislamiento entre cuentas: cambia a pac-2 (solo tiene a test-3).
      usuarioActual = 'pac-2';
      await GestorFavoritos.instancia.cargarFavoritos(
        servicio: servicioFavoritos,
      );
      await probador.pumpAndSettle();
      expect(find.byType(TarjetaProfesional), findsOneWidget);
      expect(find.text('Lic. David Morales'), findsOneWidget);
      expect(find.text('Dra. María López'), findsNothing);
    },
  );

  testWidgets(
    'Ante fallo de persistencia conserva el estado previo, muestra error y bloquea toques duplicados en proceso',
    (WidgetTester probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final completerAgregar = Completer<Map<String, dynamic>>();
      var llamadasAgregar = 0;

      final servicioConErrorYDemora = ServicioFavoritosPaciente(
        lectorUsuarioActualId: () => 'pac-1',
        ejecutorRpc: (nombre, {parametros}) async {
          if (nombre == 'listar_favoritos_paciente') {
            return const <Map<String, dynamic>>[];
          }
          if (nombre == 'agregar_favorito_paciente') {
            llamadasAgregar++;
            return completerAgregar.future;
          }
          throw StateError('RPC inesperada: $nombre');
        },
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaBuscarProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: profesionalesPrueba,
            ),
            servicioFavoritos: servicioConErrorYDemora,
          ),
        ),
      );
      await probador.pumpAndSettle();

      // Doble toque mientras esta en proceso solo dispara una solicitud.
      await probador.ensureVisible(
        find.byKey(const Key('botonFavorito_test-1')),
      );
      await probador.pumpAndSettle();
      await probador.tap(find.byKey(const Key('botonFavorito_test-1')));
      await probador.pump();
      await probador.tap(
        find.byKey(const Key('botonFavorito_test-1')),
        warnIfMissed: false,
      );
      await probador.pump();
      expect(llamadasAgregar, 1);

      // El servidor falla: conserva estado previo (no favorito) y muestra error real.
      completerAgregar.completeError(
        const ErrorFavoritosPaciente('No pudimos guardar tu favorito ahora.'),
      );
      await probador.pumpAndSettle();

      expect(GestorFavoritos.instancia.esFavorito('test-1'), isFalse);
      expect(
        find.text('No pudimos guardar tu favorito ahora.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Menu Ordenar incluye Mayor calificacion con seleccion visible, ordena Lucia Mendez antes que Elena Paredes, desempata de forma estable y conserva criterio en Favoritos y filtros',
    (probador) async {
      probador.view.physicalSize = const Size(1200, 2400);
      probador.view.devicePixelRatio = 1.5;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      final profesionalesCalificaciones = <Profesional>[
        const Profesional(
          id: 'prof-elena',
          idProfesional: 'prof-elena',
          nombre: 'Elena Paredes',
          especialidad: 'Psicología General',
          especialidades: ['Psicología General'],
          modalidad: 'Presencial',
          direccionConsultorio: 'Av. Unidad Nacional 101',
          latitud: -1.6709,
          longitud: -78.6471,
          distanciaTexto: '1 km',
          disponibilidadTexto: 'Hoy disponible',
          estaDisponible: true,
          calificacion: null,
          cantidadCalificaciones: 0,
        ),
        const Profesional(
          id: 'prof-b',
          idProfesional: 'prof-b',
          nombre: 'Andrés Vega',
          especialidad: 'Psicología Clínica',
          especialidades: ['Psicología Clínica'],
          modalidad: 'Presencial',
          direccionConsultorio: 'Av. Unidad Nacional 102',
          latitud: -1.6709,
          longitud: -78.6471,
          distanciaTexto: '1 km',
          disponibilidadTexto: 'Hoy disponible',
          estaDisponible: true,
          calificacion: 4.79,
          cantidadCalificaciones: 10,
        ),
        const Profesional(
          id: 'prof-a',
          idProfesional: 'prof-a',
          nombre: 'Carlos Ruiz',
          especialidad: 'Psicología Clínica',
          especialidades: ['Psicología Clínica'],
          modalidad: 'Presencial',
          direccionConsultorio: 'Av. Unidad Nacional 102',
          latitud: -1.6709,
          longitud: -78.6471,
          distanciaTexto: '1 km',
          disponibilidadTexto: 'Hoy disponible',
          estaDisponible: true,
          calificacion: 4.84,
          cantidadCalificaciones: 2,
        ),
        const Profesional(
          id: 'prof-lucia',
          idProfesional: 'prof-lucia',
          nombre: 'Lucia Mendez',
          especialidad: 'Psicología General',
          especialidades: ['Psicología General'],
          modalidad: 'Presencial',
          direccionConsultorio: 'Av. Unidad Nacional 101',
          latitud: -1.6709,
          longitud: -78.6471,
          distanciaTexto: '1 km',
          disponibilidadTexto: 'Hoy disponible',
          estaDisponible: true,
          calificacion: 5.0,
          cantidadCalificaciones: 1,
        ),
      ];

      final servicioFavoritos = ServicioFavoritosPaciente(
        lectorUsuarioActualId: () => 'pac-orden-1',
        ejecutorRpc: (nombre, {parametros}) async {
          if (nombre == 'listar_favoritos_paciente') {
            return const <Map<String, dynamic>>[
              <String, dynamic>{
                'id_profesional': 'prof-elena',
                'id_usuario': 'prof-elena',
              },
              <String, dynamic>{
                'id_profesional': 'prof-lucia',
                'id_usuario': 'prof-lucia',
              },
            ];
          }
          return true;
        },
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaBuscarProfesionales(
            repositorio: RepositorioProfesionalesSimulado(
              fuenteDatos: profesionalesCalificaciones,
            ),
            servicioFavoritos: servicioFavoritos,
          ),
        ),
      );
      await probador.pumpAndSettle();

      // Por defecto (Nombre A-Z): Elena Paredes aparece antes que Lucia Mendez.
      final yElenaInicial = probador.getTopLeft(find.text('Elena Paredes')).dy;
      final yLuciaInicial = probador.getTopLeft(find.text('Lucia Mendez')).dy;
      expect(yElenaInicial, lessThan(yLuciaInicial));

      // Abre menu Ordenar y verifica las tres opciones con indicador visual en Nombre (A-Z).
      await probador.tap(find.byKey(const Key('botonOrdenarResultados')));
      await probador.pumpAndSettle();
      expect(find.text('Nombre (A-Z)'), findsOneWidget);
      expect(find.text('Mayor calificación'), findsOneWidget);
      expect(find.text('Especialidad (A-Z)'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);

      // Selecciona "Mayor calificación".
      await probador.tap(find.text('Mayor calificación'));
      await probador.pumpAndSettle();

      // Verifica orden resultante:
      // 1. Lucia Mendez (5.0)
      // 2. Carlos Ruiz (4.84 > 4.79 aunque ambos redondean cerca de 4,8)
      // 3. Andrés Vega (4.79)
      // 4. Elena Paredes (sin calificaciones al final)
      final yLucia = probador.getTopLeft(find.text('Lucia Mendez')).dy;
      final yCarlos = probador.getTopLeft(find.text('Carlos Ruiz')).dy;
      final yAndres = probador.getTopLeft(find.text('Andrés Vega')).dy;
      final yElena = probador.getTopLeft(find.text('Elena Paredes')).dy;

      expect(yLucia, lessThan(yCarlos));
      expect(yCarlos, lessThan(yAndres));
      expect(yAndres, lessThan(yElena));

      // Al reabrir menu, el check indica "Mayor calificación".
      await probador.tap(find.byKey(const Key('botonOrdenarResultados')));
      await probador.pumpAndSettle();
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      await probador.tap(find.text('Mayor calificación'));
      await probador.pumpAndSettle();

      // Conserva "Mayor calificación" al cambiar entre Todos y Favoritos.
      await probador.tap(
        find.byKey(const Key('selectorFavoritosProfesionales')),
      );
      await probador.pumpAndSettle();
      expect(
        probador.getTopLeft(find.text('Lucia Mendez')).dy,
        lessThan(probador.getTopLeft(find.text('Elena Paredes')).dy),
      );

      // Conserva criterio al buscar por texto.
      await probador.tap(find.byKey(const Key('selectorTodosProfesionales')));
      await probador.pumpAndSettle();
      await probador.enterText(find.byType(TextField), 'Psicología General');
      await probador.pump(const Duration(milliseconds: 300));
      await probador.pumpAndSettle();
      expect(
        probador.getTopLeft(find.text('Lucia Mendez')).dy,
        lessThan(probador.getTopLeft(find.text('Elena Paredes')).dy),
      );
    },
  );

  testWidgets(
    'Fallo al cargar resumen de calificaciones muestra aviso con Reintentar sin inventar puntuaciones',
    (probador) async {
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);

      var fallarResumen = true;
      final repo = RepositorioProfesionalesSupabase(
        repositorioEspecialidades: _RepositorioEspecialidadesFalsoBuscar(),
        proveedorFilasDirectorio: () async => <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'prof-1',
            'id_profesional': 'prof-1',
            'nombre': 'Lucia Mendez',
            'especialidad': 'Psicología General',
            'modalidad': 'Presencial',
            'direccion_consultorio': 'Av. Unidad Nacional 101',
            'latitud': -1.6709,
            'longitud': -78.6471,
          },
        ],
        servicioCalificaciones: ServicioCalificacionesPaciente(
          lectorUsuarioActualId: () => 'pac-err-1',
          ejecutorRpc: (nombre, [parametros]) async {
            if (nombre == 'resumen_calificaciones_profesionales') {
              if (fallarResumen) {
                throw Exception('Fallo de red');
              }
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_profesional': 'prof-1',
                  'promedio_calificacion': 5.0,
                  'cantidad_calificaciones': 1,
                },
              ];
            }
            return const <dynamic>[];
          },
        ),
      );

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaBuscarProfesionales(
            repositorio: repo,
            servicioFavoritos: ServicioFavoritosPaciente(
              lectorUsuarioActualId: () => 'pac-err-1',
              ejecutorRpc: (nombre, {parametros}) async =>
                  nombre == 'listar_favoritos_paciente'
                  ? const <dynamic>[]
                  : true,
            ),
          ),
        ),
      );
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('avisoErrorResumenCalificaciones')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('botonReintentarResumenCalificaciones')),
        findsOneWidget,
      );
      expect(find.text('Calificaciones no disponibles'), findsOneWidget);

      // Reintentar con exito limpia el aviso y carga la calificacion real.
      fallarResumen = false;
      await probador.tap(
        find.byKey(const Key('botonReintentarResumenCalificaciones')),
      );
      await probador.pumpAndSettle();

      expect(
        find.byKey(const Key('avisoErrorResumenCalificaciones')),
        findsNothing,
      );
      expect(find.text('5,0 · 1 calificación'), findsOneWidget);
    },
  );

  testWidgets(
    'RF-04: filtro muestra Proximos 7 dias / Next 7 days, distingue fallo de conexion de cero cupos y refresca al reanudar la app',
    (probador) async {
      probador.view.physicalSize = const Size(1200, 2400);
      probador.view.devicePixelRatio = 1.5;
      addTearDown(probador.view.resetPhysicalSize);
      addTearDown(probador.view.resetDevicePixelRatio);
      addTearDown(() {
        ControladorIdiomaPsicobloom.instancia.value = IdiomaPsicobloom.espanol;
      });

      var fallarDisponibilidad = true;
      var cuposEnServidor = 1;
      var consultasDisponibilidad = 0;

      final repo = RepositorioProfesionalesSupabase(
        repositorioEspecialidades: _RepositorioEspecialidadesFalsoBuscar(),
        consultarResumenCalificaciones: false,
        proveedorFilasDirectorio: () async => const [
          {
            'id': 'prof-disp-1',
            'id_profesional': 'prof-disp-1',
            'nombre': 'Dra. Ana',
            'apellido': 'Cevallos',
            'especialidad': 'Psicología Clínica',
            'especialidades': ['Psicología Clínica'],
            'modalidad': 'Presencial',
            'direccion_consultorio': 'Av. Daniel León Borja, Riobamba',
            'latitud': -1.6709,
            'longitud': -78.6471,
          },
        ],
        proveedorResumenDisponibilidad: () async {
          consultasDisponibilidad++;
          if (fallarDisponibilidad) {
            throw Exception('SocketException: sin internet');
          }
          return [
            {
              'id_profesional': 'prof-disp-1',
              'id_usuario': 'prof-disp-1',
              'tiene_horarios_disponibles': cuposEnServidor > 0,
              'tiene_hoy': false,
              'tiene_manana': false,
              'tiene_esta_semana': cuposEnServidor > 0,
              'cantidad_horarios_disponibles': cuposEnServidor,
            },
          ];
        },
      );

      await probador.pumpWidget(
        ValueListenableBuilder<IdiomaPsicobloom>(
          valueListenable: ControladorIdiomaPsicobloom.instancia,
          builder: (context, idioma, child) {
            return MaterialApp(
              theme: TemaPsicobloom.obtenerTema(),
              home: PantallaBuscarProfesionales(
                repositorio: repo,
                servicioFavoritos: ServicioFavoritosPaciente(
                  lectorUsuarioActualId: () => 'pac-disp-1',
                  ejecutorRpc: (nombre, {parametros}) async =>
                      nombre == 'listar_favoritos_paciente'
                      ? const <dynamic>[]
                      : true,
                ),
              ),
            );
          },
        ),
      );
      await probador.pumpAndSettle();

      // 1. Con fallo de conexion en resumen, muestra aviso y mantiene directorio visible en "Todas".
      expect(
        find.byKey(const Key('avisoErrorResumenDisponibilidad')),
        findsOneWidget,
      );
      expect(find.text('Dra. Ana Cevallos'), findsOneWidget);

      // 2. Al abrir el filtro de Disponibilidad en ES se muestra "Próximos 7 días" (no "Esta semana").
      await probador.tap(find.text('Disponibilidad'));
      await probador.pumpAndSettle();
      expect(find.text('Próximos 7 días'), findsOneWidget);
      expect(find.text('Esta semana'), findsNothing);
      await probador.tap(find.text('Próximos 7 días'));
      await probador.pumpAndSettle();

      // Con fallo de conexion y filtro activo: muestra error de conexion con Reintentar, NUNCA cero turnos.
      expect(
        find.byKey(const Key('estadoErrorDisponibilidadDirectorio')),
        findsOneWidget,
      );
      expect(
        find.text('No encontramos profesionales que coincidan con tu búsqueda'),
        findsNothing,
      );

      // 3. Reintentar con conexion recuperada encuentra al profesional con su ultimo cupo.
      fallarDisponibilidad = false;
      await probador.tap(
        find.byKey(const Key('botonReintentarDisponibilidadDirectorio')),
      );
      await probador.pumpAndSettle();
      expect(find.text('Dra. Ana Cevallos'), findsOneWidget);
      expect(
        find.byKey(const Key('estadoErrorDisponibilidadDirectorio')),
        findsNothing,
      );

      // 4. Otra sesion reserva el ultimo cupo -> al reanudar la app se refresca desde el servidor.
      final consultasPrevias = consultasDisponibilidad;
      cuposEnServidor = 0;
      probador.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      await probador.pumpAndSettle();
      expect(consultasDisponibilidad, greaterThan(consultasPrevias));
      expect(find.text('Dra. Ana Cevallos'), findsNothing);
      expect(
        find.text('No encontramos profesionales que coincidan con tu búsqueda'),
        findsOneWidget,
      );

      // 5. En ingles el filtro muestra "Next 7 days".
      ControladorIdiomaPsicobloom.instancia.value = IdiomaPsicobloom.ingles;
      await probador.pumpAndSettle();
      expect(find.text('Next 7 days'), findsOneWidget);
    },
  );
}

class _RepositorioEspecialidadesFalsoBuscar
    implements RepositorioEspecialidades {
  @override
  Future<List<Especialidad>> obtenerCatalogoEspecialidades() async =>
      const <Especialidad>[
        Especialidad(id: 'esp-1', nombre: 'Psicología General'),
      ];

  @override
  Future<void> guardarEspecialidadesProfesional(
    List<String> especialidadesIds,
  ) async {}
}
