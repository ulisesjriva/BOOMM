import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/modelos/filtro_profesional.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/modelos/cuestionario_orientacion.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_orientacion_ia.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_resultado_orientacion.dart';
import 'package:boom/nucleo/idioma/controlador_idioma_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/repositorios/repositorio_profesionales.dart';

class _RepositorioProfesionalesFalso implements RepositorioProfesionales {
  final List<Profesional> profesionales;

  const _RepositorioProfesionalesFalso({required this.profesionales});

  @override
  Future<List<Profesional>> obtenerProfesionales() async {
    return profesionales;
  }

  @override
  Future<List<Profesional>> buscarProfesionales(
    FiltroProfesional filtro,
  ) async {
    return profesionales;
  }

  @override
  Future<Profesional?> obtenerProfesionalPorId(String id) async {
    for (final profesional in profesionales) {
      if (profesional.id == id || profesional.idProfesionalEfectivo == id) {
        return profesional;
      }
    }
    return null;
  }

  @override
  Future<List<String>> obtenerEspecialidades() async => const [];

  @override
  Future<List<String>> obtenerModalidades() async => const [];

  @override
  Future<List<String>> obtenerDisponibilidades() async => const [];
}

void main() {
  const profesionalRealClinica = Profesional(
    id: 'usr-real-01',
    idProfesional: 'prof-real-01',
    nombre: 'Dra. Sofía Andrade',
    especialidad: 'Psicología Clínica',
    especialidades: ['Psicología Clínica', 'Psicoterapia'],
    modalidad: 'Presencial y virtual',
    descripcion: 'Atención psicológica en consultorio y modalidad virtual.',
    servicios: 'Orientación psicológica, acompañamiento emocional',
    disponibilidadTexto: 'Lunes a viernes',
    distanciaTexto: '',
    direccionConsultorio: 'Av. Daniel León Borja, Riobamba',
    latitud: -1.67098,
    longitud: -78.64712,
    estaDisponible: true,
  );

  const profesionalRealNoDisponible = Profesional(
    id: 'usr-real-02',
    idProfesional: 'prof-real-02',
    nombre: 'Dr. Diego Paredes',
    especialidad: 'Psicología Clínica',
    especialidades: ['Psicología Clínica'],
    modalidad: 'Presencial',
    disponibilidadTexto: 'Sin agenda activa',
    distanciaTexto: '',
    direccionConsultorio: 'Riobamba',
    latitud: -1.67098,
    longitud: -78.64712,
    estaDisponible: false,
  );

  group('ServicioOrientacionIa - origen IA/local y errores remotos', () {
    test('marca origen iaConfirmada solo cuando el servidor confirma explicitamente IA en HTTP 200', () async {
      final servicio = ServicioOrientacionIa(
        invocadorFuncion: (nombreFuncion, {required body}) async {
          expect(nombreFuncion, equals('orientacion-ia'));
          return const RespuestaFuncionOrientacion(
            status: 200,
            data: {
              'origen': 'ia',
              'usando_ia': true,
              'especialidad_recomendada': 'Psicología Clínica',
              'descripcion': 'Guía preliminar generada con apoyo de inteligencia artificial.',
              'categorias_detectadas': ['Estado de Ánimo y Afectividad'],
              'centros_recomendados': ['Hospital General Docente de Riobamba'],
              'requiere_atencion_prioritaria': false,
            },
          );
        },
      );

      final resultado = await servicio.analizarRespuestas(const {
        'EA_01': 'Sí',
        'EA_02': 'Sí',
        'EA_03': 'Sí',
      });

      expect(resultado.origen, equals(OrigenResultadoOrientacion.iaConfirmada));
      expect(resultado.esOrientacionIa, isTrue);
      expect(resultado.etiquetaOrigen, equals('Orientación con IA'));
      expect(resultado.especialidadRecomendada, equals('Psicología Clínica'));
    });

    test('no considera HTTP 200 como IA si el servidor devuelve contingencia local o no confirma origen IA', () async {
      final servicioContingencia = ServicioOrientacionIa(
        invocadorFuncion: (_, {required body}) async {
          return const RespuestaFuncionOrientacion(
            status: 200,
            data: {
              'origen': 'contingencia_local',
              'usando_ia': false,
              'especialidad_recomendada': 'Psicología Clínica',
              'descripcion': 'Resultado de contingencia en servidor.',
              'categorias_detectadas': ['Estado de Ánimo y Afectividad'],
            },
          );
        },
      );

      final resultadoContingencia = await servicioContingencia
          .analizarRespuestas(const {'EA_01': 'Sí'});
      expect(
        resultadoContingencia.origen,
        equals(OrigenResultadoOrientacion.reglasLocales),
      );
      expect(resultadoContingencia.esOrientacionIa, isFalse);
      expect(
        resultadoContingencia.etiquetaOrigen,
        equals('Orientación local basada en reglas'),
      );

      final servicioSinFlag = ServicioOrientacionIa(
        invocadorFuncion: (_, {required body}) async {
          return const RespuestaFuncionOrientacion(
            status: 200,
            data: {
              'especialidad_recomendada': 'Psicología General y Bienestar',
              'descripcion': 'Respuesta HTTP 200 sin confirmación de origen.',
            },
          );
        },
      );

      final resultadoSinFlag = await servicioSinFlag.analizarRespuestas(
        const {},
      );
      expect(
        resultadoSinFlag.origen,
        equals(OrigenResultadoOrientacion.reglasLocales),
      );
      expect(resultadoSinFlag.esOrientacionIa, isFalse);
    });

    test('ante HTTP 404 o fallo remoto aplica orientacion local basada en reglas sin inventar profesionales', () async {
      final servicio404 = ServicioOrientacionIa(
        invocadorFuncion: (_, {required body}) async {
          throw FunctionException(status: 404, details: 'Not found');
        },
      );

      final resultado = await servicio404.analizarRespuestas(const {
        'EA_01': 'Sí',
        'EA_02': 'Sí',
        'EA_03': 'Sí',
      });

      expect(
        resultado.origen,
        equals(OrigenResultadoOrientacion.reglasLocales),
      );
      expect(resultado.esOrientacionIa, isFalse);
      expect(
        resultado.etiquetaOrigen,
        equals('Orientación local basada en reglas'),
      );
      expect(resultado.descripcion, isNot(contains('Ana Demo')));
      expect(resultado.descripcion, isNot(contains('Carlos Pérez')));
      expect(resultado.descripcion, isNot(contains('María López')));
    });

    test('filtra solo profesionales reales disponibles del directorio sin incluir no disponibles', () {
      const resultado = ResultadoOrientacion(
        especialidadRecomendada: 'Psicología Clínica',
        descripcion: 'Orientación preliminar.',
        categoriasDetectadas: ['Estado de Ánimo y Afectividad'],
        centrosRecomendadosRiobamba: ['Centro de Salud Nro. 1'],
        origen: OrigenResultadoOrientacion.reglasLocales,
      );

      final recomendados =
          ServicioOrientacionIa.filtrarProfesionalesRealesRecomendados(
            profesionalesDirectorio: const [
              profesionalRealClinica,
              profesionalRealNoDisponible,
            ],
            resultado: resultado,
          );

      expect(recomendados.length, equals(1));
      expect(recomendados.single.id, equals('usr-real-01'));
      expect(recomendados.single.nombre, equals('Dra. Sofía Andrade'));
    });
  });

  group(
    'PantallaResultadoOrientacion - origen, directorio vacio y perfil real',
    () {
      testWidgets(
        'muestra estado vacio y acceso al directorio sin inventar nombres cuando no hay coincidencias reales',
        (tester) async {
          const resultadoLocal = ResultadoOrientacion(
            especialidadRecomendada: 'Psicología Clínica',
            descripcion: 'Guía preliminar basada en tus respuestas.',
            categoriasDetectadas: ['Estado de Ánimo y Afectividad'],
            centrosRecomendadosRiobamba: [
              'Hospital General Docente de Riobamba',
            ],
            origen: OrigenResultadoOrientacion.reglasLocales,
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: TemaPsicobloom.obtenerTema(),
              home: const PantallaResultadoOrientacion(
                resultado: resultadoLocal,
                repositorio: _RepositorioProfesionalesFalso(profesionales: []),
                mostrarMapaInteractivo: false,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('etiquetaOrigenOrientacion')),
            findsOneWidget,
          );
          expect(
            find.text('Orientación local basada en reglas'),
            findsOneWidget,
          );
          expect(find.text('Orientación con IA'), findsNothing);
          expect(
            find.byKey(const Key('estadoVacioProfesionalesOrientacion')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('botonVerDirectorioVacioOrientacion')),
            findsOneWidget,
          );
          // Nunca muestra nombres ficticios
          expect(find.textContaining('Ana Demo'), findsNothing);
          expect(find.textContaining('Carlos Pérez'), findsNothing);
          expect(find.textContaining('María López'), findsNothing);
        },
      );

      testWidgets(
        'abre el perfil real por su identificador y conserva el acceso al agendamiento existente',
        (tester) async {
          tester.view.physicalSize = const Size(1080, 2200);
          tester.view.devicePixelRatio = 2.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          const resultadoIa = ResultadoOrientacion(
            especialidadRecomendada: 'Psicología Clínica',
            descripcion: 'Guía preliminar generada con IA confirmada.',
            categoriasDetectadas: ['Estado de Ánimo y Afectividad'],
            centrosRecomendadosRiobamba: [
              'Hospital General Docente de Riobamba',
            ],
            origen: OrigenResultadoOrientacion.iaConfirmada,
          );

          final servicioCitasFalso = ServicioCitasPaciente(
            ejecutorRpc: (nombre, [parametros]) async => const [],
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: TemaPsicobloom.obtenerTema(),
              home: PantallaResultadoOrientacion(
                resultado: resultadoIa,
                repositorio: const _RepositorioProfesionalesFalso(
                  profesionales: [
                    profesionalRealClinica,
                    profesionalRealNoDisponible,
                  ],
                ),
                servicioCitas: servicioCitasFalso,
                mostrarMapaInteractivo: false,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Orientación con IA'), findsOneWidget);
          expect(
            find.byKey(
              const Key('tarjetaRecomendacionProfesional_usr-real-01'),
            ),
            findsOneWidget,
          );
          expect(find.text('Dra. Sofía Andrade'), findsOneWidget);
          // No muestra el profesional no disponible
          expect(find.text('Dr. Diego Paredes'), findsNothing);

          // Abre el perfil real correspondiente
          final botonPerfil = find.byKey(
            const Key('botonVerPerfilRecomendado_usr-real-01'),
          );
          await tester.ensureVisible(botonPerfil);
          await tester.pumpAndSettle();
          await tester.tap(botonPerfil);
          await tester.pumpAndSettle();

          // Verifica que abrio el perfil publico del profesional real y conserva agendamiento
          expect(find.text('Dra. Sofía Andrade'), findsWidgets);
          expect(
            find.byKey(const Key('botonConsultarHorariosProfesional')),
            findsOneWidget,
          );
          expect(find.text('Consultar horarios'), findsOneWidget);
        },
      );
    },
  );

  group('ServicioOrientacionIa - soporte bilingue ES/EN y matching BD', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      ControladorIdiomaPsicobloom.instancia.restablecerParaPruebas();
    });

    tearDown(() {
      ControladorIdiomaPsicobloom.instancia.restablecerParaPruebas();
    });

    test('respuesta IA en ingles con especialidad_busqueda_es coincide con profesionales reales en espanol', () async {
      await ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
        IdiomaPsicobloom.ingles,
      );

      final servicio = ServicioOrientacionIa(
        invocadorFuncion: (_, {required body}) async {
          expect(body['idioma'], equals('en'));
          return const RespuestaFuncionOrientacion(
            status: 200,
            data: <String, dynamic>{
              'origen': 'ia',
              'usando_ia': true,
              'proveedor': 'gemini',
              'especialidad_recomendada': 'Clinical Psychology',
              'especialidad_busqueda_es': 'Psicología Clínica',
              'descripcion': 'Your responses suggest mood concerns worth exploring with a specialist.',
              'categorias_detectadas': <String>['Mood & Emotional Balance'],
              'centros_recomendados': <String>[
                'Hospital General Docente de Riobamba',
              ],
              'requiere_atencion_prioritaria': false,
            },
          );
        },
      );

      final resultado = await servicio.analizarRespuestas(
        const <String, dynamic>{'EA_01': 'Sí', 'EA_02': 'Sí', 'EA_03': 'Sí'},
      );

      expect(resultado.esOrientacionIa, isTrue);
      expect(resultado.especialidadRecomendada, equals('Clinical Psychology'));
      expect(resultado.especialidadBusquedaEs, equals('Psicología Clínica'));

      final recomendados =
          ServicioOrientacionIa.filtrarProfesionalesRealesRecomendados(
            profesionalesDirectorio: const [
              profesionalRealClinica,
              profesionalRealNoDisponible,
            ],
            resultado: resultado,
          );

      expect(recomendados.length, equals(1));
      expect(recomendados.single.id, equals('usr-real-01'));
    });

    test('respaldo local en ingles devuelve textos en ingles y conserva matching con especialidades en espanol', () async {
      await ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
        IdiomaPsicobloom.ingles,
      );

      final servicioOffline = ServicioOrientacionIa(
        invocadorFuncion: (_, {required body}) async {
          throw FunctionException(status: 429, details: 'Rate limit');
        },
      );

      final resultado = await servicioOffline.analizarRespuestas(
        const <String, dynamic>{'EA_01': 'Sí', 'EA_02': 'Sí', 'EA_03': 'Sí'},
      );

      expect(resultado.esOrientacionIa, isFalse);
      expect(resultado.especialidadRecomendada, equals('Clinical Psychology'));
      expect(resultado.descripcion, contains('Clinical Psychology'));

      final recomendados =
          ServicioOrientacionIa.filtrarProfesionalesRealesRecomendados(
            profesionalesDirectorio: const [profesionalRealClinica],
            resultado: resultado,
          );
      expect(recomendados.length, equals(1));
      expect(recomendados.single.nombre, equals('Dra. Sofía Andrade'));
    });
  });

  group('ServicioOrientacionIa - soporte bilingue ES/EN y matching BD', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      ControladorIdiomaPsicobloom.instancia.restablecerParaPruebas();
    });

    tearDown(() {
      ControladorIdiomaPsicobloom.instancia.restablecerParaPruebas();
    });

    test(
      'respuesta IA en ingles con especialidad_busqueda_es coincide con profesionales reales en espanol',
      () async {
        await ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
          IdiomaPsicobloom.ingles,
        );

        final servicio = ServicioOrientacionIa(
          invocadorFuncion: (_, {required body}) async {
            expect(body['idioma'], equals('en'));
            return const RespuestaFuncionOrientacion(
              status: 200,
              data: <String, dynamic>{
                'origen': 'ia',
                'usando_ia': true,
                'proveedor': 'gemini',
                'especialidad_recomendada': 'Clinical Psychology',
                'especialidad_busqueda_es': 'Psicología Clínica',
                'descripcion':
                    'Your responses suggest mood concerns worth exploring with a specialist.',
                'categorias_detectadas': <String>['Mood & Emotional Balance'],
                'centros_recomendados': <String>[
                  'Hospital General Docente de Riobamba',
                ],
                'requiere_atencion_prioritaria': false,
              },
            );
          },
        );

        final resultado = await servicio.analizarRespuestas(const <String, dynamic>{
          'EA_01': 'Sí',
          'EA_02': 'Sí',
          'EA_03': 'Sí',
        });

        expect(resultado.esOrientacionIa, isTrue);
        expect(resultado.especialidadRecomendada, equals('Clinical Psychology'));
        expect(resultado.especialidadBusquedaEs, equals('Psicología Clínica'));

        final recomendados =
            ServicioOrientacionIa.filtrarProfesionalesRealesRecomendados(
              profesionalesDirectorio: const [
                profesionalRealClinica,
                profesionalRealNoDisponible,
              ],
              resultado: resultado,
            );

        expect(recomendados.length, equals(1));
        expect(recomendados.single.id, equals('usr-real-01'));
      },
    );

    test(
      'respaldo local en ingles devuelve textos en ingles y conserva matching con especialidades en espanol',
      () async {
        await ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
          IdiomaPsicobloom.ingles,
        );

        final servicioOffline = ServicioOrientacionIa(
          invocadorFuncion: (_, {required body}) async {
            throw FunctionException(status: 429, details: 'Rate limit');
          },
        );

        final resultado = await servicioOffline.analizarRespuestas(
          const <String, dynamic>{
            'EA_01': 'Sí',
            'EA_02': 'Sí',
            'EA_03': 'Sí',
          },
        );

        expect(resultado.esOrientacionIa, isFalse);
        expect(resultado.especialidadRecomendada, equals('Clinical Psychology'));
        expect(resultado.descripcion, contains('Clinical Psychology'));

        final recomendados =
            ServicioOrientacionIa.filtrarProfesionalesRealesRecomendados(
              profesionalesDirectorio: const [profesionalRealClinica],
              resultado: resultado,
            );
        expect(recomendados.length, equals(1));
        expect(recomendados.single.nombre, equals('Dra. Sofía Andrade'));
      },
    );
  });
}
