import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/modelos/especialidad.dart';
import 'package:boom/modelos/filtro_profesional.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/componentes/panel_profesionales_area_mapa.dart';
import 'package:boom/modulos/paciente/componentes/resumen_calificacion_profesional.dart';
import 'package:boom/modulos/paciente/componentes/tarjeta_profesional.dart';
import 'package:boom/modulos/paciente/controladores/controlador_buscar_profesionales.dart';
import 'package:boom/modulos/paciente/modelos/area_mapa_profesionales.dart';
import 'package:boom/modulos/paciente/servicios/servicio_calificaciones_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_perfil_publico_profesional.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/repositorios/repositorio_especialidades.dart';
import 'package:boom/repositorios/repositorio_profesionales_supabase.dart';

class _RepositorioEspecialidadesFalso implements RepositorioEspecialidades {
  @override
  Future<List<Especialidad>> obtenerCatalogoEspecialidades() async =>
      const <Especialidad>[
        Especialidad(id: 'esp-1', nombre: 'Psicología Clínica'),
      ];

  @override
  Future<void> guardarEspecialidadesProfesional(
    List<String> especialidadesIds,
  ) async {}
}

void main() {
  group('Etapa 5 Resumen real de calificaciones de profesionales', () {
    test('Profesional.desdeMapa no asigna 5.0 por defecto y conserva null cuando no hay calificaciones', () {
      final prof = Profesional.desdeMapa(<String, dynamic>{
        'id': 'usr-prof-1',
        'id_profesional': 'prof-1',
        'nombre': 'Lucia',
        'apellido': 'Mendez',
        'modalidad': 'Presencial',
        'latitud': -1.67,
        'longitud': -78.65,
      });

      expect(prof.calificacion, isNull);
      expect(prof.cantidadCalificaciones, isNull);
      expect(prof.tieneCalificaciones, isFalse);
    });

    testWidgets(
      'Componente reutilizable formatea singular, plural y ausencia sin mostrar cero estrellas',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: const Scaffold(
              body: Column(
                children: [
                  ResumenCalificacionProfesional(promedio: 5.0, cantidad: 1),
                  ResumenCalificacionProfesional(promedio: 4.7, cantidad: 12),
                  ResumenCalificacionProfesional(promedio: null, cantidad: 0),
                ],
              ),
            ),
          ),
        );

        expect(find.text('5,0 · 1 calificación'), findsOneWidget);
        expect(find.text('4,7 · 12 calificaciones'), findsOneWidget);
        expect(find.text('Aún sin calificaciones'), findsOneWidget);
        expect(find.textContaining('0,0'), findsNothing);
      },
    );

    test('Relaciona por id_profesional en una sola llamada, tolera fallo del resumen y ordena sin calificaciones al final', () async {
      var llamadasResumen = 0;
      var fallarResumen = false;

      final repositorio = RepositorioProfesionalesSupabase(
        repositorioEspecialidades: _RepositorioEspecialidadesFalso(),
        proveedorFilasDirectorio: () async => <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'usr-1',
            'id_profesional': 'prof-lucia',
            'nombre': 'Lucia Mendez',
            'especialidad': 'Psicología Clínica',
            'modalidad': 'Presencial',
            'latitud': -1.67,
            'longitud': -78.65,
          },
          <String, dynamic>{
            'id': 'usr-2',
            'id_profesional': 'prof-ana',
            'nombre': 'Ana Torres',
            'especialidad': 'Psicología Clínica',
            'modalidad': 'Virtual',
            'latitud': -1.671,
            'longitud': -78.651,
          },
          <String, dynamic>{
            'id': 'usr-3',
            'id_profesional': 'prof-bruno',
            'nombre': 'Bruno Diaz',
            'especialidad': 'Psicología Clínica',
            'modalidad': 'Presencial',
            'latitud': -1.672,
            'longitud': -78.652,
          },
        ],
        servicioCalificaciones: ServicioCalificacionesPaciente(
          lectorUsuarioActualId: () => 'usr-pac-1',
          ejecutorRpc: (nombre, [parametros]) async {
            if (nombre == 'resumen_calificaciones_profesionales') {
              llamadasResumen++;
              if (fallarResumen) {
                throw const PostgrestException(
                  message: 'Error de red',
                  code: '500',
                );
              }
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_profesional': 'prof-lucia',
                  'promedio_calificacion': 5.0,
                  'cantidad_calificaciones': 1,
                },
                <String, dynamic>{
                  'id_profesional': 'prof-ana',
                  'promedio_calificacion': null,
                  'cantidad_calificaciones': 0,
                },
                <String, dynamic>{
                  'id_profesional': 'prof-bruno',
                  'promedio_calificacion': 4.5,
                  'cantidad_calificaciones': 3,
                },
              ];
            }
            return const <dynamic>[];
          },
        ),
      );

      final cargados = await repositorio.obtenerProfesionales();
      expect(llamadasResumen, equals(1));
      expect(repositorio.ultimoErrorResumenCalificaciones, isNull);

      final lucia = cargados.firstWhere(
        (p) => p.idProfesionalEfectivo == 'prof-lucia',
      );
      final ana = cargados.firstWhere(
        (p) => p.idProfesionalEfectivo == 'prof-ana',
      );
      expect(lucia.calificacion, equals(5.0));
      expect(lucia.cantidadCalificaciones, equals(1));
      expect(ana.calificacion, isNull);
      expect(ana.cantidadCalificaciones, equals(0));

      // Ordenamiento por calificacion: Lucia (5.0), Bruno (4.5), Ana sin calificaciones al final
      final ordenados = await repositorio.buscarProfesionales(
        const FiltroProfesional(
          ordenamiento: CriterioOrdenamiento.calificacionDescendente,
        ),
      );
      expect(
        ordenados.map((p) => p.nombre).toList(),
        equals(<String>['Lucia Mendez', 'Bruno Diaz', 'Ana Torres']),
      );

      // Si falla resumen, el directorio sigue utilizable y registra error
      fallarResumen = true;
      repositorio.limpiarCache();
      final conFallo = await repositorio.obtenerProfesionales();
      expect(conFallo, hasLength(3));
      expect(repositorio.ultimoErrorResumenCalificaciones, isNotNull);
      expect(conFallo.first.calificacion, isNull);
    });

    test('Descarta respuestas antiguas al cambiar de sesion y actualiza resumenes tras notificar calificacion', () async {
      String? usuarioActivo = 'usr-pac-1';
      final completerResumen1 = Completer<dynamic>();
      double promedioLucia = 4.0;
      int cantidadLucia = 1;

      final repositorio = RepositorioProfesionalesSupabase(
        repositorioEspecialidades: _RepositorioEspecialidadesFalso(),
        proveedorFilasDirectorio: () async => <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'usr-1',
            'id_profesional': 'prof-lucia',
            'nombre': 'Lucia Mendez',
            'especialidad': 'Psicología Clínica',
            'modalidad': 'Presencial',
            'latitud': -1.67,
            'longitud': -78.65,
          },
        ],
        servicioCalificaciones: ServicioCalificacionesPaciente(
          lectorUsuarioActualId: () => usuarioActivo,
          ejecutorRpc: (nombre, [parametros]) async {
            if (nombre == 'resumen_calificaciones_profesionales') {
              if (!completerResumen1.isCompleted) {
                return completerResumen1.future;
              }
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_profesional': 'prof-lucia',
                  'promedio_calificacion': promedioLucia,
                  'cantidad_calificaciones': cantidadLucia,
                },
              ];
            }
            return const <dynamic>[];
          },
        ),
      );

      final cargaVieja = repositorio.obtenerProfesionales();
      usuarioActivo = 'usr-pac-2';
      completerResumen1.complete(<Map<String, dynamic>>[
        <String, dynamic>{
          'id_profesional': 'prof-lucia',
          'promedio_calificacion': 1.0,
          'cantidad_calificaciones': 99,
        },
      ]);
      final resultadoViejo = await cargaVieja;
      expect(resultadoViejo.single.calificacion, isNull);

      final controladorBuscar = ControladorBuscarProfesionales(
        repositorio: repositorio,
      );
      await controladorBuscar.inicializar();
      expect(controladorBuscar.profesionales.single.calificacion, equals(4.0));

      // Simula guardar nueva calificacion -> notifica y recarga
      promedioLucia = 4.5;
      cantidadLucia = 2;
      RepositorioProfesionalesSupabase.notificarActualizacionCalificaciones();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(controladorBuscar.profesionales.single.calificacion, equals(4.5));
      expect(
        controladorBuscar.profesionales.single.cantidadCalificaciones,
        equals(2),
      );
      controladorBuscar.dispose();
    });

    testWidgets(
      'Muestra calificacion real en TarjetaProfesional, Perfil publico y Panel del mapa',
      (tester) async {
        const lucia = Profesional(
          id: 'usr-1',
          idProfesional: 'prof-lucia',
          nombre: 'Lucia Mendez',
          especialidad: 'Psicología Clínica',
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: 'Riobamba',
          direccionConsultorio: 'Av. Principal',
          latitud: -1.67,
          longitud: -78.65,
          calificacion: 5.0,
          cantidadCalificaciones: 1,
        );
        const sinCalif = Profesional(
          id: 'usr-2',
          idProfesional: 'prof-2',
          nombre: 'Ana Torres',
          especialidad: 'Psicología Educativa',
          modalidad: 'Virtual',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: 'Riobamba',
          direccionConsultorio: '',
          latitud: -1.67,
          longitud: -78.65,
          calificacion: null,
          cantidadCalificaciones: 0,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    TarjetaProfesional(
                      profesional: lucia,
                      esFavorito: false,
                      alAlternarFavorito: () {},
                      alVerPerfil: () {},
                      disenoCompactoInicio: true,
                    ),
                    TarjetaProfesional(
                      profesional: sinCalif,
                      esFavorito: false,
                      alAlternarFavorito: () {},
                      alVerPerfil: () {},
                    ),
                    SizedBox(
                      height: 320,
                      child: PanelProfesionalesAreaMapa(
                        area: const AreaMapaProfesionales(
                          id: 'area-1',
                          titulo: 'Av. Principal',
                          latitud: -1.67,
                          longitud: -78.65,
                          ubicaciones: <UbicacionProfesionalesMapa>[],
                          profesionales: <Profesional>[lucia, sinCalif],
                        ),
                        alVerPerfil: (_) {},
                        alComoLlegar: (_) {},
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(find.text('5,0 · 1 calificación'), findsNWidgets(2));
        expect(find.text('Aún sin calificaciones'), findsNWidgets(2));

        // Perfil publico del profesional
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: const PantallaPerfilPublicoProfesional(profesional: lucia),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('5,0 · 1 calificación'), findsOneWidget);
      },
    );

    testWidgets(
      'ResumenCalificacionProfesional diferencia error de carga de ausencia de valoraciones',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: const Scaffold(
              body: Column(
                children: [
                  ResumenCalificacionProfesional(
                    promedio: null,
                    cantidad: 0,
                    errorCarga: true,
                  ),
                  ResumenCalificacionProfesional(
                    promedio: null,
                    cantidad: 0,
                    errorCarga: false,
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text('Calificaciones no disponibles'), findsOneWidget);
        expect(find.text('Aún sin calificaciones'), findsOneWidget);
      },
    );

    group('TarjetaProfesional rediseñada', () {
      Profesional crearProfesional({
        required String id,
        required String nombre,
        required String modalidad,
        String? fotoUrl,
        List<String> especialidades = const <String>['Psicología Clínica'],
        String direccion = 'Av. Unidad Nacional 12-40, Riobamba',
        double? calificacion,
        int? cantidadCalificaciones,
      }) {
        return Profesional(
          id: id,
          idProfesional: 'prof-$id',
          nombre: nombre,
          especialidad: especialidades.first,
          especialidades: especialidades,
          modalidad: modalidad,
          latitud: -1.6709,
          longitud: -78.6471,
          distanciaTexto: '1.5 km',
          direccionConsultorio: direccion,
          disponibilidadTexto: 'Hoy disponible',
          estaDisponible: true,
          fotoUrl: fotoUrl,
          calificacion: calificacion,
          cantidadCalificaciones: cantidadCalificaciones,
        );
      }

      testWidgets(
        'Renderiza ancho >= 520px con 3 zonas, sin punto verde, modalidades y favoritos',
        (tester) async {
          tester.view.physicalSize = const Size(900, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final presencial = crearProfesional(
            id: 'p1',
            nombre: 'Dra. Elena Paredes',
            modalidad: 'Presencial',
            especialidades: const <String>['Terapia Cognitiva', 'Ansiedad'],
            calificacion: 5.0,
            cantidadCalificaciones: 1,
          );
          final virtual = crearProfesional(
            id: 'p2',
            nombre: 'Dr. Mateo Silva',
            modalidad: 'Virtual',
            direccion: '',
            fotoUrl: 'https://ejemplo.invalid/foto.png',
          );
          final hibrida = crearProfesional(
            id: 'p3',
            nombre: 'Lic. Sofía Andrade',
            modalidad: 'Híbrida',
            direccion: '',
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: TemaPsicobloom.obtenerTema(),
              home: Scaffold(
                body: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    TarjetaProfesional(
                      profesional: presencial,
                      esFavorito: true,
                      mostrarDireccionConsultorio: true,
                      alAlternarFavorito: () {},
                      alVerPerfil: () {},
                    ),
                    const SizedBox(height: 12),
                    TarjetaProfesional(
                      profesional: virtual,
                      esFavorito: false,
                      mostrarDireccionConsultorio: true,
                      errorCargaCalificaciones: true,
                      alAlternarFavorito: () {},
                      alVerPerfil: () {},
                    ),
                    const SizedBox(height: 12),
                    TarjetaProfesional(
                      profesional: hibrida,
                      esFavorito: false,
                      mostrarDireccionConsultorio: true,
                      alAlternarFavorito: () {},
                      alVerPerfil: () {},
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pump();

          expect(find.text('Terapia Cognitiva'), findsOneWidget);
          expect(find.text('Ansiedad'), findsOneWidget);
          expect(find.text('Presencial'), findsOneWidget);
          expect(find.text('Virtual'), findsOneWidget);
          expect(find.text('Híbrida'), findsOneWidget);
          expect(find.text('Consulta presencial'), findsNothing);
          expect(find.text('Modalidad virtual'), findsOneWidget);
          expect(
            find.text('Ubicación de consultorio por confirmar'),
            findsOneWidget,
          );
          expect(find.text('5,0 · 1 calificación'), findsOneWidget);
          expect(find.text('Calificaciones no disponibles'), findsOneWidget);
          expect(find.text('Aún sin calificaciones'), findsOneWidget);
          expect(find.text('Ver perfil'), findsNWidgets(3));
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Se adapta a móvil 360px con textos largos y textScaler grande sin desbordamiento',
        (tester) async {
          tester.view.physicalSize = const Size(360, 780);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final profesionalLargo = crearProfesional(
            id: 'p-largo',
            nombre: 'Dra. María Fernanda Villavicencio Altamirano',
            modalidad: 'Presencial',
            especialidades: const <String>[
              'Psicología Clínica y de la Salud',
              'Terapia Familiar Sistémica',
              'Atención en Crisis',
            ],
            direccion: 'Av. Daniel León Borja y Juan Montalvo, Edificio Centro Médico Piso 4',
            calificacion: 4.8,
            cantidadCalificaciones: 24,
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: TemaPsicobloom.obtenerTema(),
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(360, 780),
                  textScaler: TextScaler.linear(1.35),
                ),
                child: Scaffold(
                  body: SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: TarjetaProfesional(
                      profesional: profesionalLargo,
                      esFavorito: false,
                      mostrarDireccionConsultorio: true,
                      alAlternarFavorito: () {},
                      alVerPerfil: () {},
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();

          expect(
            find.text('Dra. María Fernanda Villavicencio Altamirano'),
            findsOneWidget,
          );
          expect(find.text('4,8 · 24 calificaciones'), findsOneWidget);
          expect(find.text('Ver perfil'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Variante compacta de Inicio (disenoCompactoInicio) aplica el nuevo diseño y se adapta a 360px con textScaler grande',
        (tester) async {
          tester.view.physicalSize = const Size(360, 780);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final lucia = crearProfesional(
            id: 'inicio-1',
            nombre: 'Lucia Mendez',
            modalidad: 'Virtual',
            especialidades: const <String>[
              'Psicología Clínica',
              'Terapia Cognitiva',
            ],
            direccion: '',
            calificacion: 5.0,
            cantidadCalificaciones: 1,
          );
          final elena = crearProfesional(
            id: 'inicio-2',
            nombre: 'Elena Paredes',
            modalidad: 'Presencial',
            especialidades: const <String>['Psicología General'],
            direccion: '',
            calificacion: null,
            cantidadCalificaciones: 0,
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: TemaPsicobloom.obtenerTema(),
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(360, 780),
                  textScaler: TextScaler.linear(1.35),
                ),
                child: Scaffold(
                  body: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      TarjetaProfesional(
                        profesional: lucia,
                        esFavorito: true,
                        mostrarDireccionConsultorio: true,
                        disenoCompactoInicio: true,
                        alAlternarFavorito: () {},
                        alVerPerfil: () {},
                      ),
                      const SizedBox(height: 12),
                      TarjetaProfesional(
                        profesional: elena,
                        esFavorito: false,
                        mostrarDireccionConsultorio: true,
                        disenoCompactoInicio: true,
                        alAlternarFavorito: () {},
                        alVerPerfil: () {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pump();

          expect(find.text('Lucia Mendez'), findsOneWidget);
          expect(find.text('Elena Paredes'), findsOneWidget);
          expect(find.text('Psicología Clínica'), findsOneWidget);
          expect(find.text('Terapia Cognitiva'), findsOneWidget);
          expect(find.text('Modalidad virtual'), findsOneWidget);
          expect(
            find.text('Ubicación de consultorio por confirmar'),
            findsOneWidget,
          );
          expect(find.text('Virtual'), findsOneWidget);
          expect(find.text('Presencial'), findsOneWidget);
          expect(find.text('5,0 · 1 calificación'), findsOneWidget);
          expect(find.text('Aún sin calificaciones'), findsOneWidget);
          expect(find.text('Ver perfil'), findsNWidgets(2));
          expect(find.byIcon(Icons.psychology_outlined), findsNWidgets(3));
          expect(find.byIcon(Icons.arrow_forward_rounded), findsNWidgets(2));
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'ResumenCalificacionProfesional reacciona a los 4 temas conservando estrella amarilla',
        (tester) async {
          addTearDown(() {
            ControladorTemaPsicobloom.instancia.value =
                TemaAparienciaPsicobloom.clasico;
          });

          await tester.pumpWidget(
            ValueListenableBuilder<TemaAparienciaPsicobloom>(
              valueListenable: ControladorTemaPsicobloom.instancia,
              builder: (context, apariencia, _) {
                return MaterialApp(
                  theme: TemaPsicobloom.obtenerTemaPorApariencia(apariencia),
                  home: const Scaffold(
                    body: Column(
                      children: [
                        ResumenCalificacionProfesional(
                          promedio: 5.0,
                          cantidad: 1,
                        ),
                        ResumenCalificacionProfesional(
                          promedio: null,
                          cantidad: 0,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );

          for (final apariencia in TemaAparienciaPsicobloom.values) {
            ControladorTemaPsicobloom.instancia.value = apariencia;
            await tester.pumpAndSettle();

            final paletaEsperada = PaletaPsicobloom.porApariencia(apariencia);
            final textoValorado = tester.widget<Text>(
              find.text('5,0 · 1 calificación'),
            );
            final textoSinCalif = tester.widget<Text>(
              find.text('Aún sin calificaciones'),
            );
            final estrella = tester.widget<Icon>(
              find.byIcon(Icons.star_rounded),
            );
            final estrellaContorno = tester.widget<Icon>(
              find.byIcon(Icons.star_outline_rounded),
            );

            expect(
              textoValorado.style?.color,
              equals(paletaEsperada.colorTexto),
            );
            expect(
              textoSinCalif.style?.color,
              equals(paletaEsperada.colorTextoSecundario),
            );
            expect(estrella.color, equals(const Color(0xFFFACC15)));
            expect(
              estrellaContorno.color,
              equals(paletaEsperada.colorTextoSecundario),
            );
          }
        },
      );
    });
  });
}
