import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_inicio_administrador.dart';
import 'package:boom/modulos/paciente/servicios/servicio_calificaciones_paciente.dart';
import 'package:boom/nucleo/idioma/controlador_idioma_psicobloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

Widget _envolverAppAdmin(Widget hijo) {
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
            supportedLocales: ControladorIdiomaPsicobloom.localesSoportados,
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

ServicioAdministracion _crearServicioAdminStub() {
  return ServicioAdministracion(
    ejecutorRpc: (nombre, {parametros}) async {
      switch (nombre) {
        case 'resumen_administracion':
          return <String, dynamic>{
            'usuarios_registrados': 15,
            'profesionales_activos_aprobados': 4,
            'profesionales_pendientes': 1,
            'citas_pendientes': 3,
            'citas_confirmadas': 5,
            'citas_canceladas': 2,
            'citas_rechazadas': 1,
            'citas_finalizadas': 6,
            'actividad_reciente': <Map<String, dynamic>>[
              <String, dynamic>{
                'tipo': 'nuevo_profesional',
                'titulo': 'Nuevo profesional registrado',
                'detalle': 'Dra. Elena Torres',
                'fecha': '2026-12-20T15:00:00Z',
              },
            ],
          };
        case 'listar_profesionales_pendientes':
          return <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'usr-pend-1',
              'id_profesional': 'prof-pend-1',
              'nombre': 'Elena',
              'apellido': 'Torres',
              'correo': 'elena@correo.ec',
              'especialidad': 'Psicología Clínica',
              'numero_registro': 'PSI-8821',
            },
          ];
        case 'listar_profesionales_administracion':
          return <Map<String, dynamic>>[
            <String, dynamic>{
              'id_usuario': 'usr-prof-1',
              'id_profesional': 'prof-1',
              'nombre': 'Carlos',
              'apellido': 'Pérez',
              'correo': 'carlos@correo.ec',
              'aprobacion': 'aprobado',
              'cuenta_activa': true,
              'especialidad': 'Psicología Clínica',
              'numero_registro': 'PSI-1020',
              'modalidad': 'Presencial',
              'telefono_contacto': '0991112233',
              'direccion_consultorio': 'Av. Daniel León Borja, Riobamba',
              'descripcion': 'Atención en terapia cognitivo-conductual.',
              'anios_experiencia': 8,
            },
          ];
        case 'listar_especialidades_administracion':
          return <Map<String, dynamic>>[
            <String, dynamic>{
              'id_especialidad': 'esp-1',
              'nombre': 'Psicología Clínica',
              'descripcion': 'Evaluación y psicoterapia.',
              'activa': true,
            },
          ];
        default:
          return const <Map<String, dynamic>>[];
      }
    },
  );
}

const PerfilUsuario _adminDemo = PerfilUsuario(
  id: 'admin-1',
  nombre: 'Administrador',
  apellido: 'PsicoBloom',
  correo: 'admin@psicobloom.ec',
  rol: 'administrador',
  aprobacion: 'aprobado',
  cuentaActiva: true,
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    ControladorTemaPsicobloom.instancia.restablecerParaPruebas();
    ControladorIdiomaPsicobloom.instancia.restablecerParaPruebas();
  });

  tearDown(() {
    ControladorTemaPsicobloom.instancia.restablecerParaPruebas();
    ControladorIdiomaPsicobloom.instancia.restablecerParaPruebas();
  });

  group(
    'Etapas 1-4 — Panel Administrador UX, WCAG, Calificaciones e Idioma',
    () {
      testWidgets(
        'Cabecera unificada, Drawer izquierdo con Idioma bajo Apariencia, Ajustes sin auto-eliminacion y cierre con confirmacion',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(390, 844));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            _envolverAppAdmin(
              PantallaInicioAdministrador(
                perfilInicial: _adminDemo,
                servicioAdministracion: _crearServicioAdminStub(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Cabecera unificada: menu hamburguesa izquierdo + campana derecha, sin sliders ni salir suelto
          expect(
            find.byKey(const Key('botonMenuAdministrador')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('botonNotificacionesAdmin')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('botonMantenimientoAdmin')),
            findsNothing,
          );
          expect(
            find.byKey(const Key('botonCerrarSesionAdministrador')),
            findsNothing,
          );

          // Banner prioritario arriba + KPI Citas finalizadas
          expect(
            find.byKey(const Key('bannerAccionPrioritariaAdmin')),
            findsOneWidget,
          );
          expect(find.text('Citas finalizadas'), findsOneWidget);

          // Abrir Drawer izquierdo del administrador
          await tester.tap(find.byKey(const Key('botonMenuAdministrador')));
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('panelMenuDesplegableAdministrador')),
            findsOneWidget,
          );
          final posApariencia = tester.getTopLeft(
            find.byKey(const Key('menuAdmin_apariencia')),
          );
          final posIdioma = tester.getTopLeft(
            find.byKey(const Key('menuAdmin_idioma')),
          );
          expect(posIdioma.dy, greaterThan(posApariencia.dy));
          expect(
            find.byKey(const Key('menuAdmin_cambiarClave')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('menuAdmin_mantenimiento')),
            findsOneWidget,
          );
          expect(find.byKey(const Key('menuAdmin_ajustes')), findsOneWidget);
          expect(
            find.byKey(const Key('menuAdmin_cerrarSesion')),
            findsOneWidget,
          );

          // Ajustes del administrador protege contra auto-eliminacion (OWASP/NIST)
          await tester.tap(find.byKey(const Key('menuAdmin_ajustes')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('pantallaAjustesPsicobloom')),
            findsOneWidget,
          );
          final listaAjustes = find.descendant(
            of: find.byKey(const Key('pantallaAjustesPsicobloom')),
            matching: find.byType(Scrollable),
          );
          await tester.scrollUntilVisible(
            find.byKey(const Key('tarjetaProteccionCuentaAdmin')),
            200,
            scrollable: listaAjustes,
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('ajuste_eliminarCuenta')), findsNothing);
          expect(
            find.byKey(const Key('tarjetaProteccionCuentaAdmin')),
            findsOneWidget,
          );

          // Volver y probar confirmacion de cierre de sesion (WCAG 3.3.4)
          await tester.tap(find.byType(BackButton));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('botonMenuAdministrador')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('menuAdmin_cerrarSesion')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('dialogoConfirmarCierreSesionAdmin')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Profesionales y Vista previa muestran calificaciones reales (nunca 5.0 simulado) y renderizan en ingles sin overflow',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(390, 844));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
            IdiomaPsicobloom.ingles,
          );

          final servicioCalificaciones = ServicioCalificacionesPaciente(
            lectorUsuarioActualId: () => 'admin-1',
            ejecutorRpc: (nombre, [parametros]) async {
              if (nombre == 'resumen_calificaciones_profesionales') {
                return <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id_profesional': 'prof-1',
                    'promedio_calificacion': 4.6,
                    'cantidad_calificaciones': 7,
                  },
                ];
              }
              return const <Map<String, dynamic>>[];
            },
          );

          await tester.pumpWidget(
            _envolverAppAdmin(
              PantallaInicioAdministrador(
                perfilInicial: _adminDemo,
                servicioAdministracion: _crearServicioAdminStub(),
                servicioCalificaciones: servicioCalificaciones,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Administration dashboard'), findsOneWidget);
          expect(find.text('Action required'), findsOneWidget);
          expect(find.text('Completed appts'), findsOneWidget);
          expect(find.text('Team'), findsOneWidget);
          expect(find.text('Areas'), findsOneWidget);

          // Ir a pestana Equipo (Profesionales) y verificar calificacion real 4,6 · 7 ratings
          await tester.tap(find.byKey(const Key('navAdmin_profesionales')));
          await tester.pumpAndSettle();

          expect(find.text('Specialists'), findsOneWidget);
          expect(
            find.byKey(const Key('calificacionAdmin_usr-prof-1')),
            findsOneWidget,
          );
          expect(find.textContaining('7 ratings'), findsOneWidget);

          // Abrir vista previa como paciente y verificar que usa calificacion real (no 5.0 falso)
          final botonVistaPrevia = find.byKey(
            const Key('botonVistaPreviaProfesionalAdmin_usr-prof-1'),
          );
          await tester.ensureVisible(botonVistaPrevia);
          await tester.pumpAndSettle();
          await tester.tap(botonVistaPrevia);
          await tester.pumpAndSettle();

          expect(find.text('Preview: Public profile'), findsOneWidget);
          expect(
            find.byKey(const Key('calificacionVistaPreviaAdmin')),
            findsOneWidget,
          );
          expect(find.textContaining('7 ratings'), findsAtLeastNWidgets(1));
          expect(tester.takeException(), isNull);
        },
      );
    },
  );
}
