import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_inicio_administrador.dart';
import 'package:boom/modulos/paciente/servicios/servicio_calificaciones_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_cuestionario_orientacion.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_inicio_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_perfil_publico_profesional.dart';
import 'package:boom/modulos/profesional/modelos/perfil_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_perfil_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_ubicacion_consultorio.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_inicio_profesional.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_perfil_profesional.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/idioma/controlador_idioma_psicobloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/servicios/gestor_ubicacion_sesion_paciente.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_ajustes_psicobloom.dart';

Widget _envolverApp(Widget hijo) {
  return ValueListenableBuilder<IdiomaPsicobloom>(
    valueListenable: ControladorIdiomaPsicobloom.instancia,
    builder: (context, idioma, _) {
      return ValueListenableBuilder<TemaAparienciaPsicobloom>(
        valueListenable: ControladorTemaPsicobloom.instancia,
        builder: (context, tema, _) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: TemaPsicobloom.obtenerTemaPorApariencia(tema),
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

class _ServicioUbicacionFalso extends ServicioUbicacionConsultorio {
  const _ServicioUbicacionFalso(this.resultado);
  final ResultadoUbicacionDispositivo resultado;

  @override
  Future<ResultadoUbicacionDispositivo> obtenerUbicacionActual() async =>
      resultado;
}

class _ServicioPerfilProfesionalFalso extends ServicioPerfilProfesional {
  const _ServicioPerfilProfesionalFalso(this.perfil);
  final PerfilProfesional perfil;

  @override
  Future<PerfilProfesional> obtenerPerfilPropio() async => perfil;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    ControladorTemaPsicobloom.instancia.restablecerParaPruebas();
    ControladorIdiomaPsicobloom.instancia.restablecerParaPruebas();
    GestorUbicacionSesionPaciente.instancia.reiniciarSesion();
  });

  tearDown(() {
    ControladorTemaPsicobloom.instancia.restablecerParaPruebas();
    ControladorIdiomaPsicobloom.instancia.restablecerParaPruebas();
    GestorUbicacionSesionPaciente.instancia.reiniciarSesion();
  });

  group('Mejoras integrales UX/i18n/Calificaciones/Ubicación', () {
    testWidgets(
      'No muestra dialogo de ubicacion al iniciar sesion y ofrece boton activar/desactivar GPS en Profesional y Ajustes',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
          IdiomaPsicobloom.ingles,
        );

        await tester.pumpWidget(
          _envolverApp(const PantallaInicioPaciente(nombrePaciente: 'John')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('dialogoPermisoUbicacionSesion')),
          findsNothing,
        );

        // Ajustes del profesional incluye el control de GPS
        await tester.pumpWidget(
          _envolverApp(const PantallaAjustesPsicobloom(rol: 'profesional')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('tarjetaUbicacionAjustesPaciente')),
          findsOneWidget,
        );

        // Perfil profesional -> Modalidad y consultorio incluye boton activar/desactivar GPS
        const perfilProf = PerfilProfesional(
          id: 'usr-prof-gps',
          idProfesional: 'prof-gps',
          nombre: 'Carlos',
          apellido: 'Perez',
          correo: 'carlos@psicobloom.ec',
          modalidad: 'Presencial',
          aprobacion: 'aprobado',
          cuentaActiva: true,
        );
        await tester.pumpWidget(
          _envolverApp(
            PantallaPerfilProfesional(
              perfilInicial: perfilProf,
              servicio: const _ServicioPerfilProfesionalFalso(perfilProf),
              mostrarMapaInteractivo: false,
              servicioUbicacion: _ServicioUbicacionFalso(
                ResultadoUbicacionDispositivo.obtenida(
                  latitud: -1.67098,
                  longitud: -78.64712,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Entrar a la subseccion "Format & office"
        final botonModalidad = find.text('Format & office');
        await tester.scrollUntilVisible(
          botonModalidad,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(botonModalidad);
        await tester.pumpAndSettle();

        final botonGpsProf = find.byKey(
          const Key('botonAlternarGpsProfesional'),
        );
        await tester.scrollUntilVisible(
          botonGpsProf,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(botonGpsProf, findsOneWidget);
        expect(find.text('GPS active'), findsOneWidget);

        await tester.tap(botonGpsProf);
        await tester.pumpAndSettle();
        expect(
          GestorUbicacionSesionPaciente.instancia.ubicacionHabilitada.value,
          isFalse,
        );
        expect(find.text('Enable GPS'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Admin traduce eventos de Actividad reciente al ingles, usa paginador circular compacto (44x44) e icono intuitivo',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
          IdiomaPsicobloom.ingles,
        );

        final actividades = List<Map<String, dynamic>>.generate(
          7,
          (i) => <String, dynamic>{
            'tipo': 'solicitud_cita',
            'titulo': 'Solicitud de cita',
            'detalle': 'John Chimbolema solicitó una cita con Carlos Perez',
            'fecha': '2026-12-20T23:0$i:00Z',
          },
        );

        final servicio = ServicioAdministracion(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'resumen_administracion') {
              return <String, dynamic>{
                'usuarios_registrados': 5,
                'profesionales_activos_aprobados': 2,
                'profesionales_pendientes': 0,
                'citas_pendientes': 7,
                'citas_confirmadas': 0,
                'citas_canceladas': 0,
                'citas_rechazadas': 0,
                'citas_finalizadas': 0,
                'actividad_reciente': actividades,
              };
            }
            return const <Map<String, dynamic>>[];
          },
        );

        const admin = PerfilUsuario(
          id: 'adm-1',
          nombre: 'Admin',
          apellido: 'PsicoBloom',
          correo: 'admin@psicobloom.ec',
          rol: 'administrador',
          aprobacion: 'aprobado',
          cuentaActiva: true,
        );

        await tester.pumpWidget(
          _envolverApp(
            PantallaInicioAdministrador(
              perfilInicial: admin,
              servicioAdministracion: servicio,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final botonSig = find.byKey(
          const Key('paginadorActividadInicio_siguiente'),
        );
        await tester.scrollUntilVisible(
          botonSig,
          240,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        // Eventos traducidos al ingles
        expect(find.text('Appointment request'), findsAtLeastNWidgets(1));
        expect(
          find.text(
            'John Chimbolema requested an appointment with Carlos Perez',
          ),
          findsAtLeastNWidgets(1),
        );
        expect(find.text('Solicitud de cita'), findsNothing);

        // Botones del paginador son circulares compactos de 44x44 (nunca estirados al ancho completo)
        final tamanoBtnPagina1 = tester.getSize(
          find.byKey(const Key('paginadorActividadInicio_pagina_1')),
        );
        expect(tamanoBtnPagina1.width, equals(44.0));
        expect(tamanoBtnPagina1.height, equals(44.0));

        // Icono intuitivo de bitacora (sin Icons.history_edu_rounded)
        expect(find.byIcon(Icons.history_edu_rounded), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Cuestionario en ingles traduce preguntas y etapas, y protege botones Previous/Next con SafeArea inferior',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
          IdiomaPsicobloom.ingles,
        );

        await tester.pumpWidget(
          _envolverApp(const PantallaCuestionarioOrientacion()),
        );
        await tester.pumpAndSettle();

        // Avanzar desde introduccion hacia Etapa 2 (Mood)
        final botonComenzar = find.byType(ElevatedButton).first;
        await tester.ensureVisible(botonComenzar);
        await tester.pumpAndSettle();
        await tester.tap(botonComenzar);
        await tester.pumpAndSettle();

        expect(find.text('Mood'), findsAtLeastNWidgets(1));
        expect(find.text('In the past 3 months...'), findsAtLeastNWidgets(1));
        expect(find.text('En los últimos 3 meses...'), findsNothing);
        expect(find.text('Previous'), findsOneWidget);
        expect(find.text('Next'), findsOneWidget);
        // Barra inferior envuelta en SafeArea(top: false)
        expect(
          find.ancestor(
            of: find.text('Next'),
            matching: find.byWidgetPredicate(
              (w) => w is SafeArea && !w.top && w.bottom,
            ),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Notificacion flotante aparece en la zona superior para no tapar botones inferiores',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _envolverApp(
            Scaffold(
              body: Builder(
                builder: (context) => Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: ElevatedButton(
                      key: const Key('botonGuardarInferior'),
                      onPressed: () => AvisoTemporalBloom.mostrarExito(
                        context,
                        clave: const Key('avisoSuperiorPrueba'),
                        mensaje: 'Saved successfully.',
                      ),
                      child: const Text('Save changes'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('botonGuardarInferior')));
        await tester.pumpAndSettle();

        final posAviso = tester.getTopLeft(
          find.byKey(const Key('avisoSuperiorPrueba')),
        );
        final posBoton = tester.getTopLeft(
          find.byKey(const Key('botonGuardarInferior')),
        );

        // El aviso aparece muy por encima del boton inferior (mitad superior)
        expect(posAviso.dy, lessThan(250));
        expect(posAviso.dy, lessThan(posBoton.dy - 400));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Calificaciones visibles en Inicio profesional y habilitadas desde Perfil publico para paciente con cita finalizada',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final servicioCalProf = ServicioCalificacionesPaciente(
          lectorUsuarioActualId: () => 'usr-prof-1',
          ejecutorRpc: (nombre, [parametros]) async {
            if (nombre == 'resumen_calificaciones_profesionales') {
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_profesional': 'usr-prof-1',
                  'promedio_calificacion': 4.8,
                  'cantidad_calificaciones': 5,
                },
              ];
            }
            return const <Map<String, dynamic>>[];
          },
        );

        const profPerfil = PerfilUsuario(
          id: 'usr-prof-1',
          nombre: 'Sara',
          apellido: 'Altamirano',
          correo: 'sara@psicobloom.ec',
          rol: 'profesional',
          aprobacion: 'aprobado',
          cuentaActiva: true,
        );

        await tester.pumpWidget(
          _envolverApp(
            PantallaInicioProfesional(
              perfilInicial: profPerfil,
              servicioCalificaciones: servicioCalProf,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('resumenCalificacionInicioProfesional')),
          findsOneWidget,
        );
        expect(find.textContaining('5 calificaciones'), findsOneWidget);

        // Ahora verificar rol Paciente: calificar directamente desde Perfil Publico
        final servicioCalPaciente = ServicioCalificacionesPaciente(
          lectorUsuarioActualId: () => 'usr-pac-1',
          ejecutorRpc: (nombre, [parametros]) async {
            if (nombre == 'listar_calificaciones_paciente_propias') {
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_profesional': 'prof-1',
                  'estrellas': null,
                  'citas_calificables': <String>['cita-fin-1'],
                },
              ];
            }
            if (nombre == 'calificar_cita_profesional') {
              return <String, dynamic>{
                'id_calificacion': 'cal-1',
                'id_cita': 'cita-fin-1',
                'id_profesional': 'prof-1',
                'estrellas': parametros?['p_estrellas'] ?? 5,
                'actualizada': false,
              };
            }
            if (nombre == 'resumen_calificaciones_profesionales') {
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_profesional': 'prof-1',
                  'promedio_calificacion': 4.8,
                  'cantidad_calificaciones': 2,
                },
              ];
            }
            return const <Map<String, dynamic>>[];
          },
        );

        const profesionalPublico = Profesional(
          id: 'prof-1',
          nombre: 'Sara Altamirano',
          especialidad: 'Psicología Clínica',
          calificacion: 4.5,
          cantidadCalificaciones: 1,
          modalidad: 'Virtual',
          direccionConsultorio: 'Riobamba, Ecuador',
          disponibilidadTexto: 'Hoy',
          distanciaTexto: '1.2 km',
          latitud: -1.67098,
          longitud: -78.64712,
        );

        await tester.pumpWidget(
          _envolverApp(
            PantallaPerfilPublicoProfesional(
              profesional: profesionalPublico,
              mostrarMapaInteractivo: false,
              servicioCalificaciones: servicioCalPaciente,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final botonCalificar = find.byKey(
          const Key('botonCalificarDesdePerfilPublico'),
        );
        expect(botonCalificar, findsOneWidget);

        await tester.tap(botonCalificar);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('estrellaPerfilPublico_5')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('botonEnviarCalificacionPerfilPublico')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('textoCalificacionPropiaPerfilPublico')),
          findsOneWidget,
        );
        expect(find.textContaining('2 calificaciones'), findsOneWidget);

        // Si el paciente aun no tiene cita finalizada con otro profesional, el boton Calificar sigue visible y explica el flujo
        final servicioSinElegibles = ServicioCalificacionesPaciente(
          lectorUsuarioActualId: () => 'usr-pac-1',
          ejecutorRpc: (nombre, [parametros]) async =>
              const <Map<String, dynamic>>[],
        );
        await tester.pumpWidget(
          _envolverApp(
            PantallaPerfilPublicoProfesional(
              profesional: profesionalPublico,
              mostrarMapaInteractivo: false,
              servicioCalificaciones: servicioSinElegibles,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('botonCalificarDesdePerfilPublico')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('botonCalificarDesdePerfilPublico')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('dialogoRequisitosCalificacionPerfilPublico')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonIrMisCitasDesdeCalificarPerfil')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
