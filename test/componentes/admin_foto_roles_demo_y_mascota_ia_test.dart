import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/componentes/panel_menu_desplegable_administrador.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_bitacora_actividad_admin.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_gestion_roles_admin.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_inicio_administrador.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_mantenimiento_administracion.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_perfil_administrador.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_validacion_automatica_demo_admin.dart';
import 'package:boom/modulos/paciente/modelos/cuestionario_orientacion.dart';
import 'package:boom/modulos/paciente/servicios/servicio_perfil_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_resultado_orientacion.dart';
import 'package:boom/nucleo/idioma/controlador_idioma_psicobloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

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

// Firma PNG valida minima de 16 bytes
final Uint8List _bytesPngValidos = Uint8List.fromList(const <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
]);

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

  group('Foto admin, gestion de roles, validacion demo y mascota IA', () {
    testWidgets(
      'PantallaPerfilAdministrador permite subir y quitar fotografia administrativa',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        String? fotoNotificada;
        final servicioFoto = ServicioPerfilPaciente(
          lectorUsuarioActualId: () => 'adm-1',
          proveedorSeleccionFoto: (_) async => ImagenCrudaPaciente(
            bytes: _bytesPngValidos,
            nombreArchivo: 'admin.png',
          ),
          invocadorFotoEdge: (nombre, {required cuerpo}) async {
            if (cuerpo['accion'] == 'eliminar') {
              return const RespuestaFotoPacienteEdge(
                estado: 200,
                datos: <String, dynamic>{
                  'eliminada': true,
                  'fotoUrl': null,
                  'tieneFotoPersonalizada': false,
                },
              );
            }
            return const RespuestaFotoPacienteEdge(
              estado: 200,
              datos: <String, dynamic>{
                'fotoUrl': 'https://res.cloudinary.com/demo/admin_1.png',
                'tieneFotoPersonalizada': true,
              },
            );
          },
        );

        const perfil = PerfilUsuario(
          id: 'adm-1',
          nombre: 'Carlos',
          apellido: 'Admin',
          correo: 'admin@psicobloom.ec',
          rol: 'administrador',
          aprobacion: 'aprobado',
          cuentaActiva: true,
        );

        await tester.pumpWidget(
          _envolverApp(
            PantallaPerfilAdministrador(
              perfil: perfil,
              servicioFoto: servicioFoto,
              alGuardarNombre: ({required nombre, required apellido}) async =>
                  null,
              alCambiarContrasena: () {},
              alActualizarFoto: (url) => fotoNotificada = url,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('botonSubirFotoPerfilAdmin')),
          findsOneWidget,
        );
        expect(find.text('Subir foto'), findsOneWidget);

        await tester.tap(find.byKey(const Key('botonSubirFotoPerfilAdmin')));
        await tester.pumpAndSettle();

        expect(
          fotoNotificada,
          equals('https://res.cloudinary.com/demo/admin_1.png'),
        );
        expect(find.text('Cambiar foto'), findsOneWidget);
        expect(
          find.byKey(const Key('botonEliminarFotoPerfilAdmin')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('botonEliminarFotoPerfilAdmin')));
        await tester.pumpAndSettle();

        expect(fotoNotificada, isNull);
        expect(find.text('Subir foto'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'PantallaGestionRolesAdmin asciende paciente y profesional, filtra por rol y degrada otro administrador protegiendo la cuenta propia',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final promovidosIds = <String>[];
        String? degradadoId;

        final servicio = ServicioAdministracion(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'listar_administradores_admin') {
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_usuario': 'adm-1',
                  'nombre': 'Carlos',
                  'apellido': 'Admin',
                  'correo': 'carlos@psicobloom.ec',
                  'cuenta_activa': true,
                },
                <String, dynamic>{
                  'id_usuario': 'adm-2',
                  'nombre': 'Sara',
                  'apellido': 'Admin',
                  'correo': 'sara@psicobloom.ec',
                  'cuenta_activa': true,
                },
              ];
            }
            if (nombre == 'listar_usuarios_administracion') {
              final rolSolicitado = parametros?['p_rol'] as String?;
              final todos = <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 'pac-1',
                  'nombre': 'John',
                  'apellido': 'Paciente',
                  'correo': 'john@psicobloom.ec',
                  'rol': 'paciente',
                  'cuenta_activa': true,
                  'total_registros': 2,
                },
                <String, dynamic>{
                  'id': 'prof-1',
                  'nombre': 'Dra. Elena',
                  'apellido': 'Torres',
                  'correo': 'elena@psicobloom.ec',
                  'rol': 'profesional',
                  'cuenta_activa': true,
                  'total_registros': 2,
                },
              ];
              if (rolSolicitado == null ||
                  rolSolicitado.isEmpty ||
                  rolSolicitado == 'todos') {
                return todos;
              }
              return todos
                  .where((item) => item['rol'] == rolSolicitado)
                  .toList();
            }
            if (nombre == 'asignar_rol_administrador') {
              final id = parametros?['p_id_usuario'] as String?;
              if (id != null) {
                promovidosIds.add(id);
              }
              return <String, dynamic>{
                'ok': true,
                'id_usuario': id,
                'rol': 'administrador',
              };
            }
            if (nombre == 'cambiar_administrador_a_paciente') {
              degradadoId = parametros?['p_id_usuario'] as String?;
              return <String, dynamic>{
                'ok': true,
                'id_usuario': degradadoId,
                'rol': 'paciente',
              };
            }
            return const <Map<String, dynamic>>[];
          },
        );

        await tester.pumpWidget(
          _envolverApp(
            PantallaGestionRolesAdmin(
              idAdministradorActual: 'adm-1',
              servicio: servicio,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // No debe mostrar boton degradar para la cuenta propia (adm-1)
        expect(find.byKey(const Key('botonDegradarAdmin_adm-1')), findsNothing);
        // Si muestra boton degradar para otro administrador (adm-2)
        expect(
          find.byKey(const Key('botonDegradarAdmin_adm-2')),
          findsOneWidget,
        );

        // Degradar otro admin con confirmacion
        await tester.tap(find.byKey(const Key('botonDegradarAdmin_adm-2')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonConfirmarDegradarAdmin')));
        await tester.pumpAndSettle();
        expect(degradadoId, equals('adm-2'));

        // Esperar a que desaparezca el aviso flotante superior
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();

        // Promover paciente con confirmacion
        final btnPromoverPaciente = find.byKey(
          const Key('botonPromoverAdmin_pac-1'),
        );
        await tester.ensureVisible(btnPromoverPaciente);
        await tester.pumpAndSettle();
        await tester.tap(btnPromoverPaciente);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonConfirmarPromoverAdmin')));
        await tester.pumpAndSettle();
        expect(promovidosIds, contains('pac-1'));

        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();

        // Filtrar por Profesionales y ascender a un profesional
        final chipProfesionales = find.byKey(
          const Key('filtroRolPromover_profesional'),
        );
        await tester.ensureVisible(chipProfesionales);
        await tester.tap(chipProfesionales);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('botonPromoverAdmin_pac-1')), findsNothing);
        final btnPromoverProf = find.byKey(
          const Key('botonPromoverAdmin_prof-1'),
        );
        expect(btnPromoverProf, findsOneWidget);
        await tester.ensureVisible(btnPromoverProf);
        await tester.tap(btnPromoverProf);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonConfirmarPromoverAdmin')));
        await tester.pumpAndSettle();

        expect(promovidosIds, containsAll(<String>['pac-1', 'prof-1']));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'PantallaValidacionAutomaticaDemoAdmin evalua casos ficticios, permite correccion manual en 320px y reinicia',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 760));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _envolverApp(const PantallaValidacionAutomaticaDemoAdmin()),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Entorno simulado — Solo demostración'),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('botonEjecutarValidacionMasivaDemo')),
        );
        await tester.pumpAndSettle();
        // Esperar a que se cierre automaticamente el aviso superior (2.3s)
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();

        expect(find.text('98%'), findsOneWidget);

        // Abrir dialogo de correccion manual en 320px y guardar justificacion
        final btnCorregir = find.byKey(
          const Key('botonCorregirCasoDemo_demo-01'),
        );
        await tester.scrollUntilVisible(
          btnCorregir,
          180,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.ensureVisible(btnCorregir);
        await tester.pumpAndSettle();
        await tester.tap(btnCorregir);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('campoNotaCorreccionDemo')),
          'Verificado en demostración en vivo',
        );
        await tester.tap(find.byKey(const Key('botonGuardarCorreccionDemo')));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Verificado en demostración en vivo'),
          findsOneWidget,
        );

        // Esperar a que se cierre automaticamente el aviso superior (2.3s)
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();

        // Reiniciar demo
        await tester.tap(find.byKey(const Key('botonReiniciarDemoValidacion')));
        await tester.pumpAndSettle();
        expect(find.text('Sin evaluar'), findsAtLeastNWidgets(1));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'PantallaResultadoOrientacion muestra la nueva mascota PsicoBloom en la tarjeta de especialidad',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        const resultado = ResultadoOrientacion(
          especialidadRecomendada: 'Psicología Clínica y Psicoterapia',
          descripcion: 'Orientación empática generada por IA.',
          categoriasDetectadas: <String>['Ansiedad y Estrés'],
          centrosRecomendadosRiobamba: <String>[
            'Hospital General Docente de Riobamba',
          ],
          requiereAtencionPrioritaria: true,
          origen: OrigenResultadoOrientacion.iaConfirmada,
        );

        await tester.pumpWidget(
          _envolverApp(
            const PantallaResultadoOrientacion(
              resultado: resultado,
              mostrarMapaInteractivo: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final contenedorMascota = find.byKey(
          const Key('mascotaResultadoOrientacionIa'),
        );
        expect(contenedorMascota, findsOneWidget);
        final imagen = tester.widget<Image>(
          find.descendant(of: contenedorMascota, matching: find.byType(Image)),
        );
        expect(
          (imagen.image as AssetImage).assetName,
          equals('assets/imagenes/mascota_orientacion_ia.png'),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Historial de acciones administrativas agrupa por fecha y abre Detalle de accion al tocar un registro',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final ahora = DateTime.now();
        final servicio = ServicioAdministracion(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'listar_actividad_administracion') {
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'tipo': 'auditoria',
                  'titulo': 'Especialidad activada',
                  'detalle': 'Especialidad Prueba Editada',
                  'fecha': ahora.toIso8601String(),
                  'total_registros': 1,
                },
              ];
            }
            return const <Map<String, dynamic>>[];
          },
        );

        await tester.pumpWidget(
          _envolverApp(PantallaBitacoraActividadAdmin(servicio: servicio)),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Historial de acciones administrativas'),
          findsOneWidget,
        );
        expect(find.text('Hoy'), findsOneWidget);
        expect(find.text('Especialidad activada'), findsOneWidget);

        await tester.tap(find.byKey(const Key('itemAccionAdmin_0')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('pantallaDetalleAccionAdmin')),
          findsOneWidget,
        );
        expect(find.text('Detalle de acción'), findsOneWidget);
        expect(find.text('Especialidad Prueba Editada'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Menu de hamburguesa del administrador usa nombres intuitivos e icono fact_check_outlined',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        const perfil = PerfilUsuario(
          id: 'adm-1',
          nombre: 'Carlos',
          apellido: 'Admin',
          correo: 'admin@psicobloom.ec',
          rol: 'administrador',
          aprobacion: 'aprobado',
          cuentaActiva: true,
        );

        await tester.pumpWidget(
          _envolverApp(
            Scaffold(
              body: PanelMenuDesplegableAdministrador(
                perfil: perfil,
                totalProfesionalesPendientes: 1,
                totalCitasPendientes: 2,
                notificacionesNoLeidas: 3,
                alAbrirPerfilAdmin: () {},
                alAbrirApariencia: () {},
                alAbrirIdioma: () {},
                alCambiarContrasena: () {},
                alAbrirProfesionalesPendientes: () {},
                alAbrirCuentasBloqueadas: () {},
                alAbrirBitacoraActividad: () {},
                alAbrirGestionRoles: () {},
                alAbrirValidacionDemo: () {},
                alAbrirMantenimiento: () {},
                alAbrirNotificaciones: () {},
                alAbrirApoyoCrisis: () {},
                alAbrirAjustes: () {},
                alSolicitarCierreSesion: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Mi perfil'), findsOneWidget);
        final historialTile = find.text(
          'Historial de acciones administrativas',
        );
        await tester.scrollUntilVisible(
          historialTile,
          160,
          scrollable: find.byType(Scrollable).first,
        );
        expect(historialTile, findsOneWidget);

        final validacionTile = find.text('Validación automática');
        await tester.scrollUntilVisible(
          validacionTile,
          160,
          scrollable: find.byType(Scrollable).first,
        );
        expect(validacionTile, findsOneWidget);
        expect(find.byIcon(Icons.fact_check_outlined), findsOneWidget);
        expect(find.text('Administradores'), findsOneWidget);
        final estadoPoliticasTile = find.text('Estado y políticas');
        await tester.scrollUntilVisible(
          estadoPoliticasTile,
          160,
          scrollable: find.byType(Scrollable).first,
        );
        expect(estadoPoliticasTile, findsOneWidget);
        expect(find.byIcon(Icons.policy_outlined), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Pantalla Estado y politicas muestra estado real, alertas, respaldo y politicas sin duplicar preferencias de notificaciones',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        var exportoCitas = false;
        var abrioPendientes = false;

        await tester.pumpWidget(
          _envolverApp(
            PantallaMantenimientoAdministracion(
              baseDatosOperativa: true,
              usuariosRegistrados: 28,
              profesionalesActivos: 6,
              profesionalesPendientes: 2,
              citasPendientes: 4,
              citasFinalizadas: 15,
              adelantosPorRevisar: 1,
              cuentasBloqueadas: 0,
              alAbrirSolicitudesPendientes: () => abrioPendientes = true,
              alAbrirCitasPendientes: () {},
              alAbrirCuentasBloqueadas: () {},
              alExportarCitas: () => exportoCitas = true,
              alExportarUsuarios: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Estado y políticas'), findsOneWidget);
        expect(find.text('Preferencias de notificaciones'), findsNothing);
        expect(find.text('Gestión de especialidades'), findsNothing);
        expect(find.text('Registros de prueba'), findsNothing);
        expect(find.text('Operativo'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('28 usuarios'),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('28 usuarios'), findsOneWidget);

        // Verificar acordeon de politicas desplegable sin overflow
        final politicaCitas = find.byKey(const Key('politica_flujoCitas'));
        await tester.scrollUntilVisible(
          politicaCitas,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(politicaCitas);
        await tester.pumpAndSettle();
        expect(find.textContaining('Pendiente → Confirmada'), findsOneWidget);

        // Verificar botones de respaldo rapido y alerta interactiva
        final btnExportarCitas = find.byKey(
          const Key('botonRespaldoCitasEstadoPoliticas'),
        );
        await tester.ensureVisible(btnExportarCitas);
        await tester.tap(btnExportarCitas);
        await tester.pumpAndSettle();
        expect(exportoCitas, isTrue);
        expect(abrioPendientes, isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Equipo admin pagina cada 5 perfiles con circulos numerados y Citas renderiza filtros UX de fechas y estados sin desbordamiento',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final profesionales = List<Map<String, dynamic>>.generate(7, (i) {
          final numero = i + 1;
          return <String, dynamic>{
            'id_usuario': 'usr-prof-$numero',
            'id_profesional': 'prof-$numero',
            'nombre': 'Especialista',
            'apellido': 'Prueba $numero',
            'correo': 'prof$numero@psicobloom.ec',
            'aprobacion': 'aprobado',
            'cuenta_activa': true,
            'especialidad': 'Psicología Clínica',
            'numero_registro': 'PSI-10$numero',
            'modalidad': 'Virtual',
            'telefono_contacto': '099000000$numero',
            'direccion_consultorio': 'Riobamba, Ecuador',
            'descripcion': 'Atención clínica general.',
            'anios_experiencia': 3 + i,
          };
        });

        final servicio = ServicioAdministracion(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'resumen_administracion') {
              return <String, dynamic>{
                'usuarios_registrados': 12,
                'profesionales_activos_aprobados': 7,
                'profesionales_pendientes': 0,
                'citas_pendientes': 1,
                'citas_confirmadas': 2,
                'citas_canceladas': 0,
                'citas_rechazadas': 0,
                'citas_finalizadas': 1,
                'actividad_reciente': const <Map<String, dynamic>>[],
              };
            }
            if (nombre == 'listar_profesionales_administracion') {
              return profesionales;
            }
            if (nombre == 'listar_citas_administracion') {
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_cita': 'cita-1',
                  'fecha_cita': '2026-12-22',
                  'hora_inicio': '09:00',
                  'hora_fin': '10:00',
                  'estado': 'pendiente',
                  'paciente_nombre': 'John Paciente',
                  'profesional_nombre': 'Especialista Prueba 1',
                  'total_registros': 1,
                },
              ];
            }
            return const <Map<String, dynamic>>[];
          },
        );

        const adminPerfil = PerfilUsuario(
          id: 'adm-1',
          nombre: 'Usuario',
          apellido: 'Administrador 1',
          correo: 'admin@psicobloom.ec',
          rol: 'administrador',
          aprobacion: 'aprobado',
          cuentaActiva: true,
        );

        await tester.pumpWidget(
          _envolverApp(
            PantallaInicioAdministrador(
              perfilInicial: adminPerfil,
              servicioAdministracion: servicio,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Ir a la pestaña Equipo (indice 2 en NavigationBar)
        await tester.tap(find.text('Equipo'));
        await tester.pumpAndSettle();

        // Pagina 1 muestra 5 perfiles (1..5), no muestra 6 ni 7
        expect(find.text('Especialista Prueba 1'), findsOneWidget);
        expect(find.text('Especialista Prueba 5'), findsOneWidget);
        expect(find.text('Especialista Prueba 6'), findsNothing);

        // Desplazar hasta el paginador circular numerado y pasar a la pagina 2
        final botonPagina2 = find.byKey(
          const Key('paginadorProfesionalesAdmin_pagina_2'),
        );
        expect(botonPagina2, findsOneWidget);
        await tester.ensureVisible(botonPagina2);
        await tester.pumpAndSettle();
        await tester.tap(botonPagina2);
        await tester.pumpAndSettle();

        expect(find.text('Especialista Prueba 6'), findsOneWidget);
        expect(find.text('Especialista Prueba 7'), findsOneWidget);
        expect(find.text('Especialista Prueba 1'), findsNothing);

        // Ir a la pestaña Citas y validar filtros UX de fechas y chips horizontales
        await tester.tap(find.text('Citas'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('filtroFechaDesdeCitaAdmin')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('filtroFechaHastaCitaAdmin')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('filtroCitaAdmin_todas')), findsOneWidget);
        expect(
          find.byKey(const Key('filtroCitaAdmin_rechazada')),
          findsOneWidget,
        );

        // Verificar que los dos botones de fechas estan alineados en la misma fila
        final posDesde = tester.getTopLeft(
          find.byKey(const Key('filtroFechaDesdeCitaAdmin')),
        );
        final posHasta = tester.getTopLeft(
          find.byKey(const Key('filtroFechaHastaCitaAdmin')),
        );
        expect((posDesde.dy - posHasta.dy).abs(), lessThan(2.0));

        // Verificar que los chips de estado estan alineados en una sola fila horizontal
        final posTodas = tester.getTopLeft(
          find.byKey(const Key('filtroCitaAdmin_todas')),
        );
        final posRechazada = tester.getTopLeft(
          find.byKey(const Key('filtroCitaAdmin_rechazada')),
        );
        expect((posTodas.dy - posRechazada.dy).abs(), lessThan(2.0));

        expect(tester.takeException(), isNull);
      },
    );
  });
}
