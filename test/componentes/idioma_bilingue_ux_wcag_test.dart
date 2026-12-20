import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_iniciar_sesion.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_opciones_acceso.dart';
import 'package:boom/modulos/paciente/componentes/panel_menu_desplegable_paciente.dart';
import 'package:boom/modulos/paciente/componentes/resumen_calificacion_profesional.dart';
import 'package:boom/modulos/paciente/controladores/controlador_calificaciones_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_calificaciones_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_orientacion_ia.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_buscar_profesionales.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_inicio_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_mis_citas_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_perfil_paciente.dart';
import 'package:boom/modulos/profesional/componentes/menu_y_ajustes_profesional.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_inicio_profesional.dart';
import 'package:boom/nucleo/idioma/controlador_idioma_psicobloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_ajustes_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_apoyo_crisis.dart';
import 'package:boom/nucleo/vistas/pantalla_cambiar_clave.dart';
import 'package:boom/nucleo/vistas/pantalla_documentos_legales.dart';
import 'package:boom/nucleo/vistas/pantalla_historial_citas.dart';
import 'package:boom/nucleo/vistas/pantalla_idioma_psicobloom.dart';

Widget _envolverAppBilingue(Widget hijo) {
  return ValueListenableBuilder<IdiomaPsicobloom>(
    valueListenable: ControladorIdiomaPsicobloom.instancia,
    builder: (context, idioma, _) {
      return ValueListenableBuilder<TemaAparienciaPsicobloom>(
        valueListenable: ControladorTemaPsicobloom.instancia,
        builder: (context, temaVisual, _) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: TemaPsicobloom.obtenerTemaPorApariencia(temaVisual),
            locale: ControladorIdiomaPsicobloom.obtenerLocale(idioma),
            supportedLocales: const <Locale>[
              Locale('es', 'EC'),
              Locale('es'),
              Locale('en', 'US'),
              Locale('en'),
            ],
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              DelegadoTraduccionesPsicobloom.instancia,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: hijo,
          );
        },
      );
    },
  );
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    ControladorTemaPsicobloom.instancia.restablecerParaPruebas();
    ControladorIdiomaPsicobloom.instancia.restablecerParaPruebas();
  });

  tearDown(() {
    ControladorTemaPsicobloom.instancia.restablecerParaPruebas();
    ControladorIdiomaPsicobloom.instancia.restablecerParaPruebas();
  });

  group('Etapa 5 — Controlador de idioma, persistencia y cierre de sesion', () {
    test('Persiste el idioma en SharedPreferences y lo conserva al cerrar sesion mientras el tema vuelve a Clasico', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await ControladorIdiomaPsicobloom.instancia.inicializar();
      expect(
        ControladorIdiomaPsicobloom.instancia.value,
        IdiomaPsicobloom.espanol,
      );

      await ControladorTemaPsicobloom.instancia.cambiarApariencia(
        TemaAparienciaPsicobloom.azulBlanco,
      );
      await ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
        IdiomaPsicobloom.ingles,
      );
      expect(ControladorIdiomaPsicobloom.instancia.esIngles, isTrue);

      // Simula cierre de sesion: tema vuelve a Clasico, idioma permanece en Ingles (W3C/UX).
      await const ServicioSesion().cerrarSesion();

      expect(
        ControladorTemaPsicobloom.instancia.value,
        TemaAparienciaPsicobloom.clasico,
      );
      expect(
        ControladorIdiomaPsicobloom.instancia.value,
        IdiomaPsicobloom.ingles,
      );

      // Reinicia estado en memoria y verifica carga desde SharedPreferences.
      ControladorIdiomaPsicobloom.instancia.restablecerParaPruebas();
      await ControladorIdiomaPsicobloom.instancia.inicializar();
      expect(
        ControladorIdiomaPsicobloom.instancia.value,
        IdiomaPsicobloom.ingles,
      );
    });

    test('ServicioOrientacionIa envia idioma "en" o "es" a orientacion-ia segun idioma activo', () async {
      final payloads = <Map<String, dynamic>>[];
      final servicio = ServicioOrientacionIa(
        supabaseDisponible: true,
        invocadorFuncion: (nombre, {required body}) async {
          payloads.add(Map<String, dynamic>.from(body));
          return const RespuestaFuncionOrientacion(
            status: 200,
            data: <String, dynamic>{
              'origen': 'ia',
              'especialidad_recomendada': 'Clinical Psychology',
              'descripcion': 'Preliminary guidance in English.',
              'categorias_detectadas': <String>['Stress'],
              'centros_recomendados': <String>['Hospital General Docente'],
              'requiere_atencion_prioritaria': false,
            },
          );
        },
      );

      await ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
        IdiomaPsicobloom.ingles,
      );
      await servicio.analizarRespuestas(<String, dynamic>{'P1': 'Sí'});
      expect(payloads.last['idioma'], 'en');

      await ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
        IdiomaPsicobloom.espanol,
      );
      await servicio.analizarRespuestas(<String, dynamic>{'P1': 'Sí'});
      expect(payloads.last['idioma'], 'es');
    });
  });

  group(
    'Etapa 5 — Selector en acceso, pantalla dedicada y menus sin duplicados',
    () {
      testWidgets(
        'PantallaOpcionesAcceso y PantallaIniciarSesion cambian entre ES y EN en vivo sin banderas',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(390, 844));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            _envolverAppBilingue(const PantallaOpcionesAcceso()),
          );
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('selectorIdiomaAcceso')), findsOneWidget);
          expect(find.text('Iniciar sesión'), findsOneWidget);

          await tester.tap(find.byKey(const Key('selectorIdiomaAcceso_en')));
          await tester.pumpAndSettle();

          expect(find.text('Log in'), findsOneWidget);
          expect(find.text('Continue with Google'), findsOneWidget);

          // Abre PantallaIniciarSesion y verifica que mantiene ingles y ofrece el selector.
          await tester.pumpWidget(
            _envolverAppBilingue(const PantallaIniciarSesion()),
          );
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('selectorIdiomaAcceso')), findsOneWidget);
          expect(find.text('Great to see you again'), findsOneWidget);
          expect(find.text('Email address'), findsOneWidget);

          // Cambia de regreso a espanol desde la pantalla de inicio de sesion.
          await tester.tap(find.byKey(const Key('selectorIdiomaAcceso_es')));
          await tester.pumpAndSettle();

          expect(find.text('Qué gusto verte de nuevo'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'PantallaIdiomaPsicobloom muestra endonimos W3C (Español y English) y cambia en tiempo real',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(360, 800));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            _envolverAppBilingue(const PantallaIdiomaPsicobloom()),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('pantallaIdiomaPsicobloom')),
            findsOneWidget,
          );
          expect(find.text('Idioma'), findsOneWidget);
          expect(find.text('Español'), findsAtLeastNWidgets(1));
          expect(find.text('English'), findsAtLeastNWidgets(1));

          await tester.tap(find.byKey(const Key('opcionIdioma_en')));
          await tester.pumpAndSettle();

          expect(find.text('Language'), findsOneWidget);
          // Endonimos se conservan en su propio idioma segun W3C I18N.
          expect(find.text('Español'), findsAtLeastNWidgets(1));
          expect(find.text('English'), findsAtLeastNWidgets(1));
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Drawer de Paciente y Profesional ubican Idioma justo debajo de Colores y tema visual',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(390, 844));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
            IdiomaPsicobloom.ingles,
          );

          // 1. Drawer Paciente
          await tester.pumpWidget(
            _envolverAppBilingue(
              Scaffold(
                body: PanelMenuDesplegablePaciente(
                  nombreCompleto: 'John Doe',
                  correo: 'john@correo.ec',
                  notificacionesNoLeidas: 2,
                  alAbrirMiCuenta: () {},
                  alAbrirApariencia: () {},
                  alAbrirIdioma: () {},
                  alCambiarContrasena: () {},
                  alAbrirHistorialCitas: () {},
                  alAbrirFavoritos: () {},
                  alAbrirNotificaciones: () {},
                  alAbrirApoyoCrisis: () {},
                  alAbrirAjustes: () {},
                  alSolicitarCierreSesion: () {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final posAparienciaPac = tester.getTopLeft(
            find.byKey(const Key('menuPac_apariencia')),
          );
          final posIdiomaPac = tester.getTopLeft(
            find.byKey(const Key('menuPac_idioma')),
          );
          expect(posIdiomaPac.dy, greaterThan(posAparienciaPac.dy));
          expect(find.text('Language'), findsOneWidget);
          expect(find.text('English'), findsOneWidget);
          expect(find.text('Log out'), findsOneWidget);

          // 2. Drawer Profesional
          await tester.pumpWidget(
            _envolverAppBilingue(
              Scaffold(
                body: PanelMenuDesplegableProfesional(
                  perfil: const PerfilUsuario(
                    id: 'prof-1',
                    nombre: 'Carlos',
                    apellido: 'Perez',
                    correo: 'carlos@correo.ec',
                    rol: 'profesional',
                    aprobacion: 'aprobado',
                    cuentaActiva: true,
                  ),
                  indicePestanaActual: 0,
                  totalSolicitudesPendientes: 2,
                  totalHorariosActivos: 5,
                  notificacionesNoLeidas: 1,
                  alIrASeccionPerfil: (_) {},
                  alAbrirApariencia: () {},
                  alAbrirIdioma: () {},
                  alCambiarContrasena: () {},
                  alAbrirHistorialCitas: () {},
                  alAbrirAjustes: () {},
                  alAbrirNotificaciones: () {},
                  alPrevisualizarPerfil: () {},
                  alAbrirApoyoCrisis: () {},
                  alSolicitarCierreSesion: () {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final posAparienciaProf = tester.getTopLeft(
            find.byKey(const Key('menuProf_apariencia')),
          );
          final posIdiomaProf = tester.getTopLeft(
            find.byKey(const Key('menuProf_idioma')),
          );
          expect(posIdiomaProf.dy, greaterThan(posAparienciaProf.dy));
          expect(find.text('Language'), findsOneWidget);
          expect(find.text('English'), findsOneWidget);
          expect(find.text('Log out'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    },
  );

  group('Etapa 5 — Pantallas clave en Ingles sin overflow (WCAG 1.4.10)', () {
    testWidgets(
      'Vistas principales de Paciente, Profesional y Nucleo renderizan en ingles sin desbordamientos',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
          IdiomaPsicobloom.ingles,
        );

        const perfilPaciente = PerfilUsuario(
          id: 'pac-1',
          nombre: 'John',
          apellido: 'Doe',
          correo: 'john@correo.ec',
          rol: 'paciente',
          aprobacion: 'no_aplica',
          cuentaActiva: true,
        );

        const perfilProfesional = PerfilUsuario(
          id: 'prof-1',
          nombre: 'Carlos',
          apellido: 'Perez',
          correo: 'carlos@correo.ec',
          rol: 'profesional',
          aprobacion: 'aprobado',
          cuentaActiva: true,
        );

        // Inicio Paciente
        await tester.pumpWidget(
          _envolverAppBilingue(
            const PantallaInicioPaciente(
              nombrePaciente: 'John',
              perfilInicial: perfilPaciente,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Hi, John 👋'), findsOneWidget);
        expect(find.text('Find a specialist'), findsOneWidget);
        expect(find.text('Get guidance'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Buscar Paciente
        await tester.pumpWidget(
          _envolverAppBilingue(const PantallaBuscarProfesionales()),
        );
        await tester.pumpAndSettle();
        expect(find.text('Find the support you need'), findsOneWidget);
        expect(find.text('Favorites'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Mis Citas Paciente
        await tester.pumpWidget(
          _envolverAppBilingue(
            const PantallaMisCitasPaciente(perfilInicial: perfilPaciente),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('My appointments'), findsOneWidget);
        expect(find.text('Upcoming'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Perfil Paciente
        await tester.pumpWidget(
          _envolverAppBilingue(
            const PantallaPerfilPaciente(perfilInicial: perfilPaciente),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('My profile'), findsOneWidget);
        expect(find.text('Save'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Inicio Profesional
        await tester.pumpWidget(
          _envolverAppBilingue(
            const PantallaInicioProfesional(perfilInicial: perfilProfesional),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Hi, Carlos 👋'), findsOneWidget);
        expect(find.text('Your calendar'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Ajustes, Cambiar clave, Apoyo en crisis, Legales e Historial
        await tester.pumpWidget(
          _envolverAppBilingue(
            const PantallaAjustesPsicobloom(
              rol: 'paciente',
              perfil: perfilPaciente,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Settings'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          _envolverAppBilingue(const PantallaCambiarClave()),
        );
        await tester.pumpAndSettle();
        expect(find.text('Change password'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          _envolverAppBilingue(const PantallaApoyoCrisis()),
        );
        await tester.pumpAndSettle();
        expect(find.text('Crisis & emergency support'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          _envolverAppBilingue(const PantallaDocumentosLegales()),
        );
        await tester.pumpAndSettle();
        expect(find.text('Legal documents & About'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          _envolverAppBilingue(
            const PantallaHistorialCitas(
              elementos: <ElementoHistorialCita>[],
              esProfesional: false,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Appointment history'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Calificaciones y citas finalizadas muestran textos y avisos en ingles y espanol',
      (tester) async {
        await ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
          IdiomaPsicobloom.ingles,
        );
        expect(
          TraduccionesPsicobloom.etiquetaEstadoCita('finalizada'),
          'Completed',
        );

        final controladorSinSesion = ControladorCalificacionesPaciente(
          servicio: ServicioCalificacionesPaciente(
            lectorUsuarioActualId: () => null,
          ),
        );
        await controladorSinSesion.cargarCalificacionesPropias();
        expect(
          controladorSinSesion.errorCarga,
          'You must sign in as a patient to view your ratings.',
        );

        await tester.pumpWidget(
          _envolverAppBilingue(
            const Scaffold(
              body: Column(
                children: [
                  ResumenCalificacionProfesional(promedio: 4.8, cantidad: 5),
                  ResumenCalificacionProfesional(promedio: null, cantidad: 0),
                  ResumenCalificacionProfesional(
                    promedio: null,
                    cantidad: 0,
                    errorCarga: true,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('5 ratings'), findsOneWidget);
        expect(find.text('No ratings yet'), findsOneWidget);
        expect(find.text('Ratings unavailable'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
