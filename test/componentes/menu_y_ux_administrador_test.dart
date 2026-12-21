import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_inicio_administrador.dart';
import 'package:boom/modulos/paciente/servicios/servicio_calificaciones_paciente.dart';
import 'package:boom/nucleo/idioma/controlador_idioma_psicobloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/servicios/servicio_exportacion_agenda_citas.dart';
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
          final listaDrawer = find.descendant(
            of: find.byKey(const Key('panelMenuDesplegableAdministrador')),
            matching: find.byType(Scrollable),
          );
          await tester.scrollUntilVisible(
            find.byKey(const Key('menuAdmin_mantenimiento')),
            160,
            scrollable: listaDrawer,
          );
          await tester.pumpAndSettle();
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

  group('Etapas 1-5 Mejoras Admin — Perfil, Accesos rápidos, Paginación deslizante, Citas y Exportación real', () {
    ServicioAdministracion crearServicioCompleto({
      void Function(String nombre, String apellido)? alActualizarPerfil,
      bool simularScript43Ausente = false,
    }) {
      final actividades = List<Map<String, dynamic>>.generate(
        8,
        (i) => <String, dynamic>{
          'tipo': i.isEven ? 'auditoria' : 'solicitud_cita',
          'titulo': 'Evento administrativo ${i + 1}',
          'detalle': 'Detalle operativo del evento ${i + 1}',
          'fecha': '2026-12-20T1$i:00:00Z',
          'total_registros': 8,
        },
      );
      final usuarios = List<Map<String, dynamic>>.generate(
        7,
        (i) => <String, dynamic>{
          'id': 'usr-${i + 1}',
          'nombre': 'Usuario${i + 1}',
          'apellido': 'Prueba',
          'correo': 'usuario${i + 1}@correo.ec',
          'rol': i % 3 == 0 ? 'profesional' : 'paciente',
          'cuenta_activa': i != 5, // Usuario6 bloqueado
          'aprobacion': i % 3 == 0 ? 'aprobado' : null,
          'motivo_estado_cuenta': i == 5
              ? 'Incumplimiento de normas de uso'
              : null,
          'creado_en': '2026-12-0${(i % 9) + 1}T10:00:00Z',
          'total_registros': 7,
        },
      );
      final citas = List<Map<String, dynamic>>.generate(
        7,
        (i) => <String, dynamic>{
          'id_cita': 'cita-000${i + 1}-abcd',
          'paciente_nombre': 'Paciente ${i + 1}',
          'profesional_nombre': 'Dra. Profesional ${i + 1}',
          'fecha': '2027-01-0${i + 1}',
          'hora_inicio': '09:00',
          'hora_fin': '09:45',
          'estado': i == 0 ? 'confirmada' : 'pendiente',
          'fecha_solicitud': '2026-12-19T14:30:00Z',
          'motivo_respuesta': i == 0 ? 'Confirmada por agenda' : null,
          'total_registros': 7,
        },
      );

      return ServicioAdministracion(
        ejecutorRpc: (nombre, {parametros}) async {
          switch (nombre) {
            case 'resumen_administracion':
              return <String, dynamic>{
                'usuarios_registrados': 7,
                'profesionales_activos_aprobados': 2,
                'profesionales_pendientes': 1,
                'citas_pendientes': 6,
                'citas_confirmadas': 1,
                'citas_canceladas': 0,
                'citas_rechazadas': 0,
                'citas_finalizadas': 0,
                'actividad_reciente': actividades,
              };
            case 'listar_profesionales_pendientes':
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 'usr-pend-9',
                  'id_profesional': 'prof-pend-9',
                  'nombre': 'Elena',
                  'apellido': 'Torres',
                  'correo': 'elena@correo.ec',
                },
              ];
            case 'listar_usuarios_administracion':
              final pagina = parametros?['p_pagina'] as int? ?? 0;
              if (pagina > 0) return const <Map<String, dynamic>>[];
              return usuarios;
            case 'listar_profesionales_administracion':
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_usuario': 'usr-pend-9',
                  'id_profesional': 'prof-pend-9',
                  'nombre': 'Elena',
                  'apellido': 'Torres',
                  'correo': 'elena@correo.ec',
                  'aprobacion': 'pendiente',
                  'cuenta_activa': true,
                  'especialidad': 'Psicología Clínica',
                },
              ];
            case 'listar_citas_administracion':
              final pagina = parametros?['p_pagina'] as int? ?? 0;
              if (pagina > 0) return const <Map<String, dynamic>>[];
              final estado = parametros?['p_estado'] as String? ?? 'todas';
              if (estado == 'todas') return citas;
              return citas.where((c) => c['estado'] == estado).toList();
            case 'listar_actividad_administracion':
              if (simularScript43Ausente) {
                throw const PostgrestException(
                  message: 'function not found',
                  code: 'PGRST202',
                );
              }
              return actividades;
            case 'actualizar_perfil_administrador':
              if (simularScript43Ausente) {
                throw const PostgrestException(
                  message: 'function not found',
                  code: 'PGRST202',
                );
              }
              alActualizarPerfil?.call(
                parametros?['p_nombre'] as String? ?? '',
                parametros?['p_apellido'] as String? ?? '',
              );
              return null;
            case 'actualizar_nombre_apellido':
              alActualizarPerfil?.call(
                parametros?['p_nombre'] as String? ?? '',
                parametros?['p_apellido'] as String? ?? '',
              );
              return null;
            default:
              return const <Map<String, dynamic>>[];
          }
        },
      );
    }

    testWidgets(
      'Perfil administrativo edita nombre con respaldo SQL, y los 3 accesos rapidos del menu redirigen correctamente',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        String? nombreGuardado;
        String? apellidoGuardado;

        await tester.pumpWidget(
          _envolverAppAdmin(
            PantallaInicioAdministrador(
              perfilInicial: _adminDemo,
              servicioAdministracion: crearServicioCompleto(
                simularScript43Ausente: true,
                alActualizarPerfil: (nombre, apellido) {
                  nombreGuardado = nombre;
                  apellidoGuardado = apellido;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // En Inicio ya NO se duplican las tarjetas gigantes de Aprobar/Rechazar
        expect(find.text('Profesionales pendientes de revisión'), findsNothing);
        expect(
          find.byKey(const Key('bannerAccionPrioritariaAdmin')),
          findsOneWidget,
        );

        // Abrir menu y entrar a Mi perfil administrativo
        await tester.tap(find.byKey(const Key('botonMenuAdministrador')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('menuAdmin_perfil')), findsOneWidget);
        expect(
          find.byKey(const Key('menuAdmin_profPendientes')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('menuAdmin_cuentasBloqueadas')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('menuAdmin_bitacoraActividad')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('menuAdmin_perfil')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('pantallaPerfilAdministrador')),
          findsOneWidget,
        );

        // Editar nombre y guardar (fallback a actualizar_nombre_apellido)
        await tester.enterText(
          find.byKey(const Key('campoNombrePerfilAdmin')),
          'Carlos',
        );
        await tester.enterText(
          find.byKey(const Key('campoApellidoPerfilAdmin')),
          'Mendoza',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonGuardarPerfilAdmin')));
        await tester.pumpAndSettle();

        expect(nombreGuardado, equals('Carlos'));
        expect(apellidoGuardado, equals('Mendoza'));

        final listaPerfil = find
            .descendant(
              of: find.byKey(const Key('pantallaPerfilAdministrador')),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.byKey(const Key('tarjetaCumplimientoPerfilAdmin')),
          200,
          scrollable: listaPerfil,
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('tarjetaCumplimientoPerfilAdmin')),
          findsOneWidget,
        );

        // Volver y verificar nombre actualizado en cabecera
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.text('Carlos Mendoza'), findsOneWidget);

        // Acceso rapido 1: Bitacora de actividad (con fallback automatico)
        await tester.tap(find.byKey(const Key('botonMenuAdministrador')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('menuAdmin_bitacoraActividad')),
          160,
          scrollable: find.descendant(
            of: find.byKey(const Key('panelMenuDesplegableAdministrador')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('menuAdmin_bitacoraActividad')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('pantallaBitacoraActividadAdmin')),
          findsOneWidget,
        );
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();

        // Acceso rapido 2: Cuentas bloqueadas -> abre Usuarios filtrado en Bloqueados
        await tester.tap(find.byKey(const Key('botonMenuAdministrador')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('menuAdmin_cuentasBloqueadas')),
          160,
          scrollable: find.descendant(
            of: find.byKey(const Key('panelMenuDesplegableAdministrador')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('menuAdmin_cuentasBloqueadas')));
        await tester.pumpAndSettle();
        expect(find.text('Usuario6 Prueba'), findsOneWidget);
        expect(find.text('Usuario1 Prueba'), findsNothing);

        // Acceso rapido 3: Profesionales por revisar -> abre Equipo en Pendientes
        await tester.tap(find.byKey(const Key('botonMenuAdministrador')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('menuAdmin_profPendientes')),
          160,
          scrollable: find.descendant(
            of: find.byKey(const Key('panelMenuDesplegableAdministrador')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('menuAdmin_profPendientes')));
        await tester.pumpAndSettle();
        expect(find.text('Elena Torres'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Paginacion deslizante de 5 en 5 en Actividad reciente y Usuarios, Donut interactivo, detalle de cita y exportacion real XLSX/CSV/PDF',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final archivosGuardados = <String, Uint8List>{};

        await tester.pumpWidget(
          _envolverAppAdmin(
            PantallaInicioAdministrador(
              perfilInicial: _adminDemo,
              servicioAdministracion: crearServicioCompleto(),
              guardadorArchivoExportacion:
                  ({
                    required nombreArchivo,
                    required bytes,
                    required tipoMime,
                    tituloDialogo,
                  }) async {
                    archivosGuardados[nombreArchivo] = bytes;
                    return '/descargas/$nombreArchivo';
                  },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Actividad reciente en Inicio: 5 en pagina 1, avanzar a pagina 2 muestra evento 6
        final paginadorActividad = find.byKey(
          const Key('paginadorActividadInicio_siguiente'),
        );
        await tester.scrollUntilVisible(
          paginadorActividad,
          220,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Evento administrativo 1'), findsOneWidget);
        expect(find.text('Evento administrativo 6'), findsNothing);

        await tester.tap(paginadorActividad);
        await tester.pumpAndSettle();
        expect(find.text('Evento administrativo 6'), findsOneWidget);
        expect(find.text('Evento administrativo 1'), findsNothing);

        // Donut interactivo: tocar Confirmadas lleva a Citas filtradas en confirmada
        final leyendaConfirmadas = find.byKey(
          const Key('leyendaDonutAdmin_confirmada'),
        );
        await tester.scrollUntilVisible(
          leyendaConfirmadas,
          -220,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(leyendaConfirmadas);
        await tester.pumpAndSettle();

        expect(find.text('Paciente 1 → Dra. Profesional 1'), findsOneWidget);
        expect(find.text('Paciente 2 → Dra. Profesional 2'), findsNothing);

        // Tocar cita abre hoja de detalle operativo (LOPDP/HIPAA)
        await tester.tap(
          find.byKey(const Key('tarjetaCitaAdmin_cita-0001-abcd')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('hojaDetalleCitaAdmin')), findsOneWidget);
        expect(
          find.byKey(const Key('avisoConfidencialidadCitaAdmin')),
          findsOneWidget,
        );
        await tester.tap(find.text('Entendido'));
        await tester.pumpAndSettle();

        // Exportar Citas en Excel (.xlsx) con modo seudonimizado
        await tester.tap(find.byKey(const Key('botonExportarCitasCsv')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('modalSelectorExportacionAdmin')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('switchSeudonimizarExportAdmin')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('opcionFormatoCitasAdmin_excel')),
        );
        await tester.pumpAndSettle();

        expect(
          archivosGuardados.keys.any(
            (k) => k.contains('citas_admin_') && k.endsWith('_anon.xlsx'),
          ),
          isTrue,
        );

        // Ir a Usuarios: verificar 5 por pagina y exportacion en PDF
        await tester.tap(find.byKey(const Key('navAdmin_usuarios')));
        await tester.pumpAndSettle();
        expect(find.text('Usuario1 Prueba'), findsOneWidget);
        expect(find.text('Usuario6 Prueba'), findsNothing);

        final sigUsuarios = find.byKey(
          const Key('paginadorUsuariosAdmin_siguiente'),
        );
        await tester.scrollUntilVisible(
          sigUsuarios,
          240,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(sigUsuarios);
        await tester.pumpAndSettle();
        expect(find.text('Usuario6 Prueba'), findsOneWidget);

        // Exportar Usuarios en PDF
        await tester.scrollUntilVisible(
          find.byKey(const Key('botonExportarUsuariosAdmin')),
          -300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonExportarUsuariosAdmin')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('opcionFormatoUsuariosAdmin_pdf')),
        );
        await tester.pumpAndSettle();

        final clavePdf = archivosGuardados.keys.firstWhere(
          (k) => k.startsWith('usuarios_admin_') && k.endsWith('.pdf'),
        );
        final encabezadoPdf = String.fromCharCodes(
          archivosGuardados[clavePdf]!.take(5),
        );
        expect(encabezadoPdf, equals('%PDF-'));
        expect(tester.takeException(), isNull);
      },
    );

    test('ServicioExportacionAgendaCitas genera CSV, XLSX y PDF validos para Citas y Usuarios admin (con seudonimizacion)', () {
      final citas = const [
        CitaAdministracion(
          idCita: '12345678-aaaa-bbbb',
          pacienteNombre: 'Juan Carlos Pérez',
          profesionalNombre: 'Ana María López',
          fecha: '2027-01-05',
          horaInicio: '10:00',
          horaFin: '10:45',
          estado: 'confirmada',
        ),
      ];
      final usuarios = const [
        UsuarioAdministracion(
          id: 'u-1',
          nombre: 'Pedro',
          apellido: 'Gómez',
          correo: 'pedro@correo.ec',
          rol: 'paciente',
          cuentaActiva: false,
          motivoEstadoCuenta: 'Bloqueado por prueba',
        ),
      ];

      final csvCitasAnon =
          ServicioExportacionAgendaCitas.generarReporteCitasAdministracion(
            formato: FormatoArchivoExportacion.csv,
            citas: citas,
            nombreAdministrador: 'Admin Prueba',
            seudonimizado: true,
          );
      final textoCsvCitas = String.fromCharCodes(csvCitasAnon.bytes);
      expect(textoCsvCitas, contains('J. C. P.'));
      expect(textoCsvCitas, isNot(contains('Juan Carlos')));

      final xlsxUsuarios =
          ServicioExportacionAgendaCitas.generarReporteUsuariosAdministracion(
            formato: FormatoArchivoExportacion.excel,
            usuarios: usuarios,
            nombreAdministrador: 'Admin Prueba',
          );
      // Firma magica ZIP/XLSX ("PK")
      expect(xlsxUsuarios.bytes.take(2).toList(), equals([0x50, 0x4B]));

      final pdfCitas =
          ServicioExportacionAgendaCitas.generarReporteCitasAdministracion(
            formato: FormatoArchivoExportacion.pdf,
            citas: citas,
            nombreAdministrador: 'Admin Prueba',
            enIngles: true,
          );
      expect(String.fromCharCodes(pdfCitas.bytes.take(5)), equals('%PDF-'));
    });
  });
}
