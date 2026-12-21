import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/controladores/controlador_administracion.dart';
import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';
import 'package:boom/modulos/administrador/vistas/dialogo_vista_previa_paciente.dart';
import 'package:boom/modulos/administrador/vistas/panel_menu_desplegable_administrador.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_administradores_admin.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_historial_acciones_admin.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_inicio_administrador.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_validacion_demo_admin.dart';
import 'package:boom/nucleo/idioma/controlador_idioma_psicobloom.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_ajustes_psicobloom.dart';

Widget _envolverApp(Widget hijo) {
  return ValueListenableBuilder<IdiomaPsicobloom>(
    valueListenable: ControladorIdiomaPsicobloom.instancia,
    builder: (context, idioma, _) =>
        ValueListenableBuilder<TemaAparienciaPsicobloom>(
          valueListenable: ControladorTemaPsicobloom.instancia,
          builder: (context, tema, _) => MaterialApp(
            locale: ControladorIdiomaPsicobloom.instancia.localeActual,
            theme: TemaPsicobloom.obtenerTemaPorApariencia(tema),
            home: hijo,
          ),
        ),
  );
}

PerfilUsuario _crearPerfil({
  String id = 'admin-1',
  String nombre = 'Lucia',
  String apellido = 'Admin',
  String correo = 'admin@psicobloom.test',
  String rol = 'administrador',
}) {
  return PerfilUsuario(
    id: id,
    nombre: nombre,
    apellido: apellido,
    correo: correo,
    rol: rol,
    cuentaActiva: true,
    aprobacion: 'aprobado',
  );
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ControladorTemaPsicobloom.instancia.value =
        TemaAparienciaPsicobloom.clasico;
    await ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
      IdiomaPsicobloom.espanol,
    );
  });

  group('Menu y ajustes del administrador', () {
    testWidgets(
      'Muestra opciones requeridas y omite favoritos, citas y eliminar cuenta',
      (tester) async {
        await tester.pumpWidget(
          _envolverApp(
            Scaffold(
              body: PanelMenuDesplegableAdministrador(
                nombreCompleto: 'Lucia Admin',
                correo: 'admin@psicobloom.test',
                notificacionesNoLeidas: 3,
                alAbrirMiPerfil: () {},
                alAbrirApariencia: () {},
                alAbrirIdioma: () {},
                alCambiarContrasena: () {},
                alAbrirSolicitudesProfesionales: () {},
                alAbrirGestionUsuarios: () {},
                alAbrirHistorialAcciones: () {},
                alAbrirAdministradores: () {},
                alAbrirValidacionDemo: () {},
                alAbrirNotificaciones: () {},
                alAbrirAjustes: () {},
                alSolicitarCierreSesion: () {},
              ),
            ),
          ),
        );

        expect(find.text('Lucia Admin'), findsOneWidget);
        expect(find.text('admin@psicobloom.test'), findsOneWidget);
        for (final clave in const [
          'menuAdmin_miPerfil',
          'menuAdmin_apariencia',
          'menuAdmin_idioma',
          'menuAdmin_cambiarContrasena',
          'menuAdmin_solicitudesProfesionales',
          'menuAdmin_gestionUsuarios',
          'menuAdmin_historialAcciones',
          'menuAdmin_administradores',
          'menuAdmin_validacionDemo',
          'menuAdmin_notificaciones',
          'menuAdmin_ajustes',
          'menuAdmin_cerrarSesion',
        ]) {
          final finder = find.byKey(Key(clave));
          if (finder.evaluate().isEmpty) {
            await tester.scrollUntilVisible(
              finder,
              200,
              scrollable: find.descendant(
                of: find.byKey(const Key('panelMenuDesplegableAdministrador')),
                matching: find.byType(Scrollable),
              ),
            );
          }
          expect(finder, findsOneWidget);
        }
        await tester.scrollUntilVisible(
          find.byKey(const Key('menuAdmin_notificaciones')),
          -200,
          scrollable: find.descendant(
            of: find.byKey(const Key('panelMenuDesplegableAdministrador')),
            matching: find.byType(Scrollable),
          ),
        );
        expect(find.text('3'), findsOneWidget);

        expect(find.textContaining('Favoritos'), findsNothing);
        expect(find.textContaining('Historial de citas'), findsNothing);
        expect(find.textContaining('Eliminar cuenta'), findsNothing);
      },
    );

    testWidgets(
      'PantallaAjustesPsicobloom para administrador oculta eliminar cuenta',
      (tester) async {
        await tester.pumpWidget(
          _envolverApp(const PantallaAjustesPsicobloom(rol: 'administrador')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('pantallaAjustesPsicobloom')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('tarjetaZonaCuenta')), findsNothing);
        expect(find.byKey(const Key('switchRecordatoriosCitas')), findsNothing);
        expect(
          find.byKey(const Key('switchResumenDiarioAdmin')),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.textContaining('Versión'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.textContaining('Versión'), findsOneWidget);
        expect(find.byKey(const Key('tarjetaZonaCuenta')), findsNothing);
      },
    );

    testWidgets(
      'Acceso por rol: paciente ve Acceso restringido y admin abre el menu',
      (tester) async {
        await tester.pumpWidget(
          _envolverApp(
            PantallaInicioAdministrador(
              perfilInicial: _crearPerfil(rol: 'paciente'),
            ),
          ),
        );
        expect(find.text('Acceso restringido'), findsOneWidget);
        expect(find.byKey(const Key('botonMenuAdministrador')), findsNothing);

        await tester.pumpWidget(
          _envolverApp(
            PantallaInicioAdministrador(
              perfilInicial: _crearPerfil(rol: 'administrador'),
            ),
          ),
        );
        expect(find.byKey(const Key('botonMenuAdministrador')), findsOneWidget);
        await tester.tap(find.byKey(const Key('botonMenuAdministrador')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('panelMenuDesplegableAdministrador')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Historial de acciones administrativas abre pantalla completa con RPC paginada y muestra codigo tecnico si falla',
      (tester) async {
        var simularError = false;
        String? rpcInvocada;
        final servicio = ServicioAdministracion(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'listar_acciones_administrativas_paginado_admin') {
              rpcInvocada = nombre;
              if (simularError) {
                throw const PostgrestException(
                  message: 'Could not find the function',
                  code: 'PGRST202',
                );
              }
              return [
                {
                  'id_auditoria': 'aud-1',
                  'id_usuario_afectado': 'usr-2',
                  'nombre_usuario_afectado': 'Mario Perez',
                  'correo_usuario_afectado': 'mario@psicobloom.test',
                  'entidad': 'Administradores',
                  'accion': 'Asignación de rol administrador',
                  'motivo': 'Alta de administrador',
                  'detalle': 'Asignado correctamente',
                  'id_administrador': 'admin-1',
                  'nombre_administrador': 'Lucia Admin',
                  'fecha_evento': '2026-12-20T05:00:00Z',
                },
              ];
            }
            return const [];
          },
        );

        await tester.pumpWidget(
          _envolverApp(
            PantallaInicioAdministrador(
              perfilInicial: _crearPerfil(rol: 'administrador'),
              servicioAdministracion: servicio,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Caso exito: abre pantalla completa y lista acciones
        await tester.tap(find.byKey(const Key('botonMenuAdministrador')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('menuAdmin_historialAcciones')),
          200,
          scrollable: find.descendant(
            of: find.byKey(const Key('panelMenuDesplegableAdministrador')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.tap(find.byKey(const Key('menuAdmin_historialAcciones')));
        await tester.pumpAndSettle();

        expect(rpcInvocada, 'listar_acciones_administrativas_paginado_admin');
        expect(
          find.byKey(const Key('pantallaHistorialAccionesAdmin')),
          findsOneWidget,
        );
        expect(find.text('Asignación de rol administrador'), findsOneWidget);
        expect(find.text('Mostrando 1 acción'), findsOneWidget);

        // Regresar al inicio
        await tester.pageBack();
        await tester.pumpAndSettle();

        // 2. Caso error PGRST202: muestra error con codigo y boton Reintentar
        simularError = true;
        await tester.tap(find.byKey(const Key('botonMenuAdministrador')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('menuAdmin_historialAcciones')),
          200,
          scrollable: find.descendant(
            of: find.byKey(const Key('panelMenuDesplegableAdministrador')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.tap(find.byKey(const Key('menuAdmin_historialAcciones')));
        await tester.pumpAndSettle();

        expect(find.textContaining('PGRST202'), findsOneWidget);
        expect(
          find.byKey(const Key('botonReintentarHistorialAdmin')),
          findsOneWidget,
        );
      },
    );

    test('Limites de fecha de Ecuador (UTC-5) se calculan con exactitud', () {
      // 2026-12-20 03:00:00Z corresponde a 2026-12-19 22:00:00 en Ecuador
      final ref = DateTime.utc(2026, 12, 20, 3, 0);
      final hoy = ControladorAdministracion.calcularLimitesEcuador(
        PeriodoHistorialAdmin.hoy,
        ahoraUtc: ref,
      );
      expect(hoy.desdeUtc, DateTime.utc(2026, 12, 19, 5, 0));
      expect(hoy.hastaExclusivaUtc, DateTime.utc(2026, 12, 20, 5, 0));

      final sieteDias = ControladorAdministracion.calcularLimitesEcuador(
        PeriodoHistorialAdmin.ultimos7Dias,
        ahoraUtc: ref,
      );
      expect(sieteDias.desdeUtc, DateTime.utc(2026, 12, 13, 5, 0));
      expect(sieteDias.hastaExclusivaUtc, DateTime.utc(2026, 12, 20, 5, 0));

      final todas = ControladorAdministracion.calcularLimitesEcuador(
        PeriodoHistorialAdmin.todasLasFechas,
        ahoraUtc: ref,
      );
      expect(todas.desdeUtc, isNull);
      expect(todas.hastaExclusivaUtc, isNull);
    });

    test(
      'Descarta respuestas antiguas al cambiar filtros antes de responder',
      () async {
        final primero = Completer<List<Map<String, dynamic>>>();
        final segundo = Completer<List<Map<String, dynamic>>>();
        var llamada = 0;

        final controlador = ControladorAdministracion(
          servicio: ServicioAdministracion(
            ejecutorRpc: (nombre, {parametros}) async {
              llamada++;
              if (llamada == 1) return primero.future;
              return segundo.future;
            },
          ),
        );

        final f1 = controlador.cargarHistorialAcciones(reiniciar: true);
        final f2 = controlador.cambiarCategoriaHistorial(
          CategoriaHistorialAdmin.profesionales,
        );

        segundo.complete([
          {
            'id_auditoria': 'nueva-1',
            'entidad': 'Profesionales',
            'accion': 'Edición completa de profesional',
            'nombre_usuario_afectado': 'Dra. Elena',
            'nombre_administrador': 'Admin',
            'fecha_evento': '2026-12-20T15:00:00Z',
          },
        ]);
        await f2;

        primero.complete([
          {
            'id_auditoria': 'vieja-1',
            'entidad': 'Usuarios',
            'accion': 'Cuenta deshabilitada',
            'nombre_usuario_afectado': 'Vieja Cuenta',
            'nombre_administrador': 'Admin',
            'fecha_evento': '2026-12-20T14:00:00Z',
          },
        ]);
        await f1;

        expect(controlador.accionesHistorial.length, 1);
        expect(controlador.accionesHistorial.first.idAuditoria, 'nueva-1');
        controlador.dispose();
      },
    );

    testWidgets(
      'Historial paginado carga 20 por pagina sin duplicados, abre detalle, conserva filtros y no desborda en pantalla estrecha con texto ampliado',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final registros = List.generate(
          25,
          (i) => {
            'id_auditoria': 'aud-${i.toString().padLeft(2, '0')}',
            'id_usuario_afectado': 'usr-$i',
            'nombre_usuario_afectado': 'Usuario $i',
            'correo_usuario_afectado': 'u$i@psicobloom.test',
            'entidad': i == 0 ? 'Profesionales' : 'Usuarios',
            'accion': i == 0
                ? 'Edición completa de profesional'
                : 'Cuenta deshabilitada',
            'motivo': 'Motivo real $i',
            'detalle': 'Detalle real $i',
            'id_administrador': 'admin-1',
            'nombre_administrador': 'Lucia Admin',
            'fecha_evento': '2026-12-20T15:00:00Z',
          },
        );

        final servicio = ServicioAdministracion(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'listar_acciones_administrativas_paginado_admin') {
              final cat = parametros?['p_categoria'] as String? ?? 'todas';
              final cursorId = parametros?['p_cursor_id'] as String?;
              final filtrados = registros.where((r) {
                if (cat == 'profesionales') {
                  return r['entidad'] == 'Profesionales';
                }
                return true;
              }).toList();
              final inicio = cursorId == null
                  ? 0
                  : filtrados.indexWhere((r) => r['id_auditoria'] == cursorId) +
                        1;
              return filtrados.skip(inicio).take(20).toList();
            }
            return const [];
          },
        );

        final controlador = ControladorAdministracion(servicio: servicio);
        await tester.pumpWidget(
          _envolverApp(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(1.5),
              ),
              child: PantallaHistorialAccionesAdmin(
                controlador: controlador,
                debeCargar: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Mostrando 20 acciones'), findsOneWidget);
        expect(
          find.byKey(const Key('tarjetaHistorialAccion_aud-00')),
          findsOneWidget,
        );

        // Cargar pagina 2
        await tester.scrollUntilVisible(
          find.byKey(const Key('botonCargarMasHistorialAdmin')),
          300,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.byKey(const Key('botonCargarMasHistorialAdmin')));
        await tester.pumpAndSettle();

        expect(find.text('Mostrando 25 acciones'), findsOneWidget);

        // Filtrar por Profesionales
        final chipProf = find.byKey(
          const Key('chipCategoriaHistorial_profesionales'),
        );
        await tester.ensureVisible(chipProf);
        await tester.pumpAndSettle();
        await tester.tap(chipProf);
        await tester.pumpAndSettle();
        expect(find.text('Mostrando 1 acción'), findsOneWidget);

        // Abrir detalle y regresar conservando filtro
        await tester.tap(
          find.byKey(const Key('tarjetaHistorialAccion_aud-00')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('pantallaDetalleAccionAdmin')),
          findsOneWidget,
        );
        expect(find.text('Motivo real 0'), findsOneWidget);
        expect(find.text('Detalle real 0'), findsOneWidget);

        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Mostrando 1 acción'), findsOneWidget);

        // Limpiar filtros restaura los 20 iniciales
        await tester.tap(
          find.byKey(const Key('botonLimpiarFiltrosHistorialAdmin')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Mostrando 20 acciones'), findsOneWidget);

        // Verificar etiquetas actualizadas: Pacientes y Acciones automaticas (ES y EN)
        expect(find.text('Pacientes'), findsOneWidget);
        expect(find.text('Acciones automáticas'), findsOneWidget);
        expect(find.text('Cuentas'), findsNothing);

        await ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
          IdiomaPsicobloom.ingles,
        );
        await tester.pumpWidget(
          _envolverApp(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(1.5),
              ),
              child: PantallaHistorialAccionesAdmin(
                controlador: controlador,
                debeCargar: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('chipCategoriaHistorial_pacientes')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Patients'), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const Key('chipCategoriaHistorial_demostracion')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Automatic actions'), findsOneWidget);

        controlador.dispose();
      },
    );
  });

  group('Asignacion de administradores', () {
    testWidgets(
      'Rechaza visualmente candidato no elegible y permite asignar candidato elegible',
      (tester) async {
        var asignado = false;
        final servicio = ServicioAdministracion(
          ejecutorRpc: (nombre, {parametros}) async {
            switch (nombre) {
              case 'listar_administradores_admin':
                return [
                  {
                    'id_usuario': 'admin-1',
                    'nombre': 'Lucia',
                    'apellido': 'Admin',
                    'correo': 'admin@psicobloom.test',
                    'cuenta_activa': true,
                  },
                  if (asignado)
                    {
                      'id_usuario': 'pac-nuevo',
                      'nombre': 'Mario',
                      'apellido': 'Perez',
                      'correo': 'mario@psicobloom.test',
                      'cuenta_activa': true,
                    },
                ];
              case 'buscar_cuenta_para_admin_por_correo':
                final correo = (parametros?['p_correo'] as String? ?? '');
                if (correo == 'con-citas@psicobloom.test') {
                  return {
                    'encontrado': true,
                    'id_usuario': 'pac-citas',
                    'nombre': 'Ana',
                    'apellido': 'Lopez',
                    'correo': 'con-citas@psicobloom.test',
                    'rol': 'paciente',
                    'cuenta_activa': true,
                    'correo_verificado': true,
                    'es_elegible': false,
                    'motivo_no_elegible':
                        'La cuenta ya registra citas en el sistema.',
                  };
                }
                return {
                  'encontrado': true,
                  'id_usuario': 'pac-nuevo',
                  'nombre': 'Mario',
                  'apellido': 'Perez',
                  'correo': 'mario@psicobloom.test',
                  'rol': 'paciente',
                  'cuenta_activa': true,
                  'correo_verificado': true,
                  'es_elegible': true,
                  'motivo_no_elegible': null,
                };
              case 'asignar_rol_administrador':
                asignado = true;
                return {'ok': true, 'id_usuario': parametros?['p_id_usuario']};
              case 'cambiar_administrador_a_paciente':
                asignado = false;
                return {'ok': true, 'rol_nuevo': 'paciente'};
              default:
                return const [];
            }
          },
        );

        final controlador = ControladorAdministracion(servicio: servicio);
        await tester.pumpWidget(
          _envolverApp(
            PantallaAdministradoresAdmin(
              controlador: controlador,
              idUsuarioActual: 'admin-1',
              debeCargar: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Propia cuenta explica "No puedes cambiar tu propio rol"
        expect(find.text('No puedes cambiar tu propio rol'), findsOneWidget);
        expect(
          find.byKey(const Key('botonCambiarAPaciente_admin-1')),
          findsNothing,
        );
        expect(find.textContaining('Eliminar administrador'), findsNothing);
        expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);

        // 1. Buscar candidato no elegible
        await tester.enterText(
          find.byKey(const Key('campoCorreoCandidatoAdmin')),
          'con-citas@psicobloom.test',
        );
        await tester.tap(find.byKey(const Key('botonBuscarCandidatoAdmin')));
        await tester.pumpAndSettle();

        expect(
          find.text('La cuenta ya registra citas en el sistema.'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonAsignarComoAdministrador')),
          findsNothing,
        );

        // 2. Buscar candidato elegible y confirmar asignacion
        await tester.enterText(
          find.byKey(const Key('campoCorreoCandidatoAdmin')),
          'mario@psicobloom.test',
        );
        await tester.tap(find.byKey(const Key('botonBuscarCandidatoAdmin')));
        await tester.pumpAndSettle();

        expect(find.text('Asignar rol de administrador'), findsOneWidget);
        expect(
          find.text('Esta cuenta tendrá acceso a la administración'),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('botonAsignarComoAdministrador')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            'La cuenta mario@psicobloom.test dejará de ser paciente y podrá gestionar usuarios, profesionales y las funciones del panel administrativo',
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('botonConfirmarAsignarAdmin')));
        await tester.pumpAndSettle();

        expect(asignado, isTrue);
        expect(find.byKey(const Key('tarjetaAdmin_pac-nuevo')), findsOneWidget);

        // Esperar que cierre el aviso flotante temporal antes de tocar el boton inferior
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();

        // 3. Cambiar al segundo administrador a paciente con confirmacion exacta
        await tester.scrollUntilVisible(
          find.byKey(const Key('botonCambiarAPaciente_pac-nuevo')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Retira los permisos administrativos y conserva la cuenta'),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('botonCambiarAPaciente_pac-nuevo')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            'La cuenta mario@psicobloom.test perderá el acceso administrativo y conservará su correo y contraseña para ingresar como paciente',
          ),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('botonConfirmarCambiarAPaciente')),
        );
        await tester.pumpAndSettle();

        expect(asignado, isFalse);
        expect(find.byKey(const Key('tarjetaAdmin_pac-nuevo')), findsNothing);
        controlador.dispose();
      },
    );

    testWidgets(
      'PantallaAdministradoresAdmin se adapta a pantalla estrecha, tema Blanco y naranja e idioma ingles',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        ControladorTemaPsicobloom.instancia.value =
            TemaAparienciaPsicobloom.blancoNaranja;
        await ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
          IdiomaPsicobloom.ingles,
        );

        final controlador = ControladorAdministracion(
          servicio: ServicioAdministracion(
            ejecutorRpc: (nombre, {parametros}) async {
              if (nombre == 'listar_administradores_admin') {
                return [
                  {
                    'id_usuario': 'admin-1',
                    'nombre': 'Lucia',
                    'apellido': 'Admin',
                    'correo': 'admin@psicobloom.test',
                    'cuenta_activa': true,
                  },
                  {
                    'id_usuario': 'admin-2',
                    'nombre': 'Mario',
                    'apellido': 'Perez',
                    'correo': 'mario@psicobloom.test',
                    'cuenta_activa': true,
                  },
                ];
              }
              return const [];
            },
          ),
        );

        await tester.pumpWidget(
          _envolverApp(
            PantallaAdministradoresAdmin(
              controlador: controlador,
              idUsuarioActual: 'admin-1',
              debeCargar: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('You cannot change your own role'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Change to patient'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Change to patient'), findsOneWidget);
        controlador.dispose();
      },
    );

    testWidgets(
      'DialogoVistaPreviaPaciente carga profesional aprobado, pendiente, inactivo y permite reintentar tras error',
      (tester) async {
        var modo = 'pendiente';
        final servicio = ServicioAdministracion(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'obtener_vista_previa_profesional_admin') {
              if (modo == 'error') {
                throw const PostgrestException(
                  message: 'Error temporal de red',
                  code: '503',
                );
              }
              return [
                {
                  'id_usuario': 'prof-1',
                  'id_profesional': 'prof-id-1',
                  'nombre': 'Luis',
                  'apellido': 'Mendez',
                  'aprobacion': modo == 'inactivo' ? 'aprobado' : modo,
                  'cuenta_activa': modo != 'inactivo',
                  'especialidad': 'Psicología Clínica',
                  'descripcion': 'Atención integral',
                  'anios_experiencia': 6,
                  'modalidad': 'Presencial',
                  'direccion_consultorio': 'Av. Principal 123',
                  'latitud': -1.67,
                  'longitud': -78.64,
                  'calificacion_promedio': 4.8,
                  'cantidad_calificaciones': 4,
                },
              ];
            }
            return const [];
          },
        );
        final controlador = ControladorAdministracion(servicio: servicio);
        const prof = ProfesionalAdministracion(
          idUsuario: 'prof-1',
          idProfesional: 'prof-id-1',
          nombre: 'Luis',
          apellido: 'Mendez',
          correo: 'luis@psicobloom.test',
          aprobacion: 'pendiente',
          cuentaActiva: true,
          especialidad: 'Psicología Clínica',
        );

        // 1. Pendiente
        await tester.pumpWidget(
          _envolverApp(
            DialogoVistaPreviaPaciente(
              profesional: prof,
              controlador: controlador,
              servicio: servicio,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Pendiente de aprobación — No visible aún para pacientes'),
          findsOneWidget,
        );
        expect(find.text('Luis Mendez'), findsOneWidget);

        // 2. Inactivo
        modo = 'inactivo';
        await tester.pumpWidget(
          _envolverApp(
            DialogoVistaPreviaPaciente(
              key: const ValueKey('inactivo'),
              profesional: prof,
              controlador: controlador,
              servicio: servicio,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Cuenta inactiva — No visible para pacientes'),
          findsOneWidget,
        );

        // 3. Error + Reintentar -> Aprobado
        modo = 'error';
        await tester.pumpWidget(
          _envolverApp(
            DialogoVistaPreviaPaciente(
              key: const ValueKey('error'),
              profesional: prof,
              controlador: controlador,
              servicio: servicio,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('botonReintentarVistaPrevia')),
          findsOneWidget,
        );

        modo = 'aprobado';
        await tester.tap(find.byKey(const Key('botonReintentarVistaPrevia')));
        await tester.pumpAndSettle();
        expect(find.text('Profesional verificado'), findsOneWidget);

        controlador.dispose();
      },
    );
  });

  group('Validacion automatica — Demostracion y tema/idioma', () {
    testWidgets(
      'Muestra advertencia obligatoria, 4 casos y reacciona al interruptor, tema e idioma',
      (tester) async {
        var autoActiva = false;
        Map<String, dynamic> construirEstadoDemo() => {
          'auto_aprobacion_activa': autoActiva,
          'solicitudes': [
            {
              'id': 'caso_coincidencia',
              'numero_identificacion': '0604000001',
              'nombre_completo': 'Dra. Camila Nunez Demo',
              'numero_registro': 'SEN-PSI-1001',
              'titulo': 'Psicologa Clinica',
              'estado': autoActiva ? 'Aprobada en demostración' : 'Pendiente',
              'es_automatica': autoActiva,
              'motivo_resultado': autoActiva
                  ? 'Coincidencia completa en datos ficticios de demostración.'
                  : null,
              'coincide_identificacion': autoActiva ? true : null,
              'coincide_nombre': autoActiva ? true : null,
              'coincide_registro': autoActiva ? true : null,
              'coincide_titulo': autoActiva ? true : null,
            },
            {
              'id': 'caso_otra_persona',
              'numero_identificacion': '0604000001',
              'nombre_completo': 'Otra Persona Demo',
              'numero_registro': 'SEN-PSI-1001',
              'titulo': 'Psicologa Clinica',
              'estado': autoActiva ? 'Rechazada en demostración' : 'Pendiente',
              'es_automatica': autoActiva,
              'motivo_resultado': autoActiva
                  ? 'El nombre registrado no coincide con el catálogo ficticio.'
                  : null,
              'coincide_identificacion': autoActiva ? true : null,
              'coincide_nombre': autoActiva ? false : null,
              'coincide_registro': autoActiva ? true : null,
              'coincide_titulo': autoActiva ? true : null,
            },
            {
              'id': 'caso_inexistente',
              'numero_identificacion': '0604000999',
              'nombre_completo': 'Registro Inexistente Demo',
              'numero_registro': 'SEN-PSI-9999',
              'titulo': 'Psicologo General',
              'estado': autoActiva ? 'Rechazada en demostración' : 'Pendiente',
              'es_automatica': autoActiva,
              'motivo_resultado': autoActiva
                  ? 'No existe coincidencia en el catálogo ficticio.'
                  : null,
              'coincide_identificacion': autoActiva ? false : null,
              'coincide_nombre': autoActiva ? false : null,
              'coincide_registro': autoActiva ? false : null,
              'coincide_titulo': autoActiva ? false : null,
            },
            {
              'id': 'caso_incompleto',
              'numero_identificacion': '0604000002',
              'nombre_completo': '',
              'numero_registro': 'SEN-PSI-1002',
              'titulo': 'Psicologo Clinico',
              'estado': autoActiva ? 'Rechazada en demostración' : 'Pendiente',
              'es_automatica': autoActiva,
              'motivo_resultado': autoActiva
                  ? 'Datos obligatorios incompletos para evaluación automática.'
                  : null,
              'coincide_identificacion': autoActiva ? false : null,
              'coincide_nombre': autoActiva ? false : null,
              'coincide_registro': autoActiva ? false : null,
              'coincide_titulo': autoActiva ? false : null,
            },
          ],
        };

        final servicio = ServicioAdministracion(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'obtener_estado_validacion_demo') {
              return construirEstadoDemo();
            }
            if (nombre == 'cambiar_validacion_automatica_demo') {
              autoActiva = parametros?['p_activa'] == true;
              return construirEstadoDemo();
            }
            return construirEstadoDemo();
          },
        );

        final controlador = ControladorAdministracion(servicio: servicio);
        await tester.pumpWidget(
          _envolverApp(
            PantallaValidacionDemoAdmin(
              controlador: controlador,
              debeCargar: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Datos ficticios. No consulta SENESCYT ni acredita la identidad del solicitante',
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('tarjetaSolicitudDemo_caso_coincidencia')),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('tarjetaSolicitudDemo_caso_incompleto')),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.byKey(const Key('tarjetaSolicitudDemo_caso_incompleto')),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('interruptorValidacionDemo')),
          -250,
          scrollable: find.byType(Scrollable).first,
        );

        await tester.tap(find.byKey(const Key('interruptorValidacionDemo')));
        await tester.pumpAndSettle();

        expect(autoActiva, isTrue);
        expect(find.text('Aprobada en demostración'), findsOneWidget);

        // Cambio reactivo a tema Blanco y Naranja + idioma Ingles
        ControladorTemaPsicobloom.instancia.value =
            TemaAparienciaPsicobloom.blancoNaranja;
        await ControladorIdiomaPsicobloom.instancia.cambiarIdioma(
          IdiomaPsicobloom.ingles,
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const Key('bannerAdvertenciaDemoSenescyt')),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Automatic validation — Demo'), findsOneWidget);
        expect(
          find.text(
            'Fictional data. It does not query SENESCYT or verify the applicant’s identity',
          ),
          findsOneWidget,
        );
        controlador.dispose();
      },
    );
  });

  group('Adaptacion visual en telefonos y pantallas amplias', () {
    testWidgets(
      'Cabecera admin y pestana Profesionales se adaptan en 320, 360, 390, 430 px con texto ampliado y en 900 px',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final servicio = ServicioAdministracion(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'listar_profesionales_administracion') {
              return [
                {
                  'id_usuario': 'prof-largo',
                  'id_profesional': 'prof-id-largo',
                  'nombre': 'María Fernanda',
                  'apellido': 'Altamirano Bustamante',
                  'correo': 'maria.altamirano@psicobloom.test',
                  'aprobacion': 'aprobado',
                  'cuenta_activa': true,
                  'especialidad': 'Psicología Clínica, Terapia Familiar',
                  'modalidad': 'Presencial',
                },
              ];
            }
            return const [];
          },
        );

        for (final ancho in const [320.0, 360.0, 390.0, 430.0, 900.0]) {
          tester.view.physicalSize = Size(ancho, 760);
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            _envolverApp(
              MediaQuery(
                data: MediaQueryData(
                  size: Size(ancho, 760),
                  textScaler: TextScaler.linear(ancho < 500 ? 1.4 : 1.0),
                ),
                child: PantallaInicioAdministrador(
                  key: ValueKey('admin_${ancho.toInt()}'),
                  perfilInicial: _crearPerfil(rol: 'administrador'),
                  servicioAdministracion: servicio,
                  pestanaInicial: 2,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('PsicoBloom'), findsOneWidget);
          expect(find.text('Administración'), findsOneWidget);
          expect(find.text('Profesionales'), findsOneWidget);
          expect(
            find.byKey(const Key('buscadorProfesionalesAdmin')),
            findsOneWidget,
          );
          await tester.scrollUntilVisible(
            find.text('María Fernanda Altamirano Bustamante'),
            150,
            scrollable: find.byType(Scrollable).first,
          );
          expect(
            find.text('María Fernanda Altamirano Bustamante'),
            findsOneWidget,
          );
        }
      },
    );

    testWidgets(
      'DialogoVistaPreviaPaciente muestra especialidad completa, accion breve y permite desplazar al ultimo aviso en 320-430 px',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final servicio = ServicioAdministracion(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'obtener_vista_previa_profesional_admin') {
              return [
                {
                  'id_usuario': 'prof-1',
                  'id_profesional': 'prof-id-1',
                  'nombre': 'María Fernanda',
                  'apellido': 'Altamirano Bustamante',
                  'aprobacion': 'aprobado',
                  'cuenta_activa': true,
                  'especialidad': 'Psicología Clínica, Neuropsicología Infantil y Terapia Familiar Sistémica',
                  'descripcion': 'Especialista con amplia trayectoria en acompañamiento integral.',
                  'anios_experiencia': 8,
                  'modalidad': 'Presencial',
                  'direccion_consultorio': 'Av. Primera Constituyente y España, Edificio Centro Médico',
                  'calificacion_promedio': 4.9,
                  'cantidad_calificaciones': 12,
                },
              ];
            }
            return const [];
          },
        );
        final controlador = ControladorAdministracion(servicio: servicio);
        const prof = ProfesionalAdministracion(
          idUsuario: 'prof-1',
          idProfesional: 'prof-id-1',
          nombre: 'María Fernanda',
          apellido: 'Altamirano Bustamante',
          correo: 'maria@psicobloom.test',
          aprobacion: 'aprobado',
          cuentaActiva: true,
          especialidad: 'Psicología Clínica',
        );

        for (final ancho in const [320.0, 360.0, 390.0, 430.0]) {
          tester.view.physicalSize = Size(ancho, 640);
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            _envolverApp(
              MediaQuery(
                data: MediaQueryData(
                  size: Size(ancho, 640),
                  textScaler: const TextScaler.linear(1.4),
                ),
                child: DialogoVistaPreviaPaciente(
                  key: ValueKey('vp_${ancho.toInt()}'),
                  profesional: prof,
                  controlador: controlador,
                  servicio: servicio,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.text(
              'Psicología Clínica, Neuropsicología Infantil y Terapia Familiar Sistémica',
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('botonCerrarVistaPrevia')),
            findsOneWidget,
          );

          await tester.scrollUntilVisible(
            find.text('Acción disponible para el paciente'),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          expect(
            find.text('Acción disponible para el paciente'),
            findsOneWidget,
          );
          expect(find.text('Solicitar cita'), findsOneWidget);
        }
        controlador.dispose();
      },
    );
  });

  group('Etapa 2 - Simplificacion, navegacion y acciones automaticas', () {
    testWidgets(
      'Pacientes, Profesionales, Especialidades y modal de validacion automatica en anchos 320-430',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        String? ultimoRolConsultado;
        bool validacionActiva = true;
        var estadoDemo = 'Requiere revisión';
        String? estadoOriginalDemo;
        var decisionManualDemo = false;
        String? motivoManualDemo;
        final llamadasAprobarProfesional = <Map<String, dynamic>>[];

        Map<String, dynamic> construirEstadoDemo() => {
          'auto_aprobacion_activa': validacionActiva,
          'actualizado_en': '2026-12-20T10:00:00Z',
          'solicitudes': [
            {
              'id_solicitud': 'sol-1',
              'nombre_completo': 'Mateo Vega',
              'especialidad': 'Psicología Clínica',
              'numero_registro': '171001001',
              'identificacion': '171001001',
              'correo_contacto': 'mateo@psicobloom.test',
              'estado': estadoDemo,
              'estado_original': estadoOriginalDemo,
              'decision_manual_aplicada': decisionManualDemo,
              'motivo_manual': motivoManualDemo,
              'motivos_revision': const ['Registro por verificar'],
              'evaluada_en': '2026-12-20T09:00:00Z',
              'corregida_en': decisionManualDemo
                  ? '2026-12-20T11:00:00Z'
                  : null,
            },
          ],
        };

        final servicio = ServicioAdministracion(
          ejecutorRpc: (funcion, {parametros}) async {
            switch (funcion) {
              case 'obtener_resumen_administracion':
                return {
                  'total_usuarios': 1,
                  'profesionales_activos': 1,
                  'profesionales_pendientes': 0,
                  'total_citas': 0,
                  'citas_confirmadas': 0,
                  'citas_canceladas': 0,
                  'citas_pendientes': 0,
                  'citas_rechazadas': 0,
                };
              case 'listar_profesionales_pendientes':
                return const [];
              case 'obtener_mi_perfil_administrador':
                return {
                  'id': 'admin-1',
                  'nombre': 'Lucia',
                  'apellido': 'Admin',
                  'correo': 'admin@psicobloom.test',
                  'rol': 'administrador',
                };
              case 'listar_usuarios_administracion':
                ultimoRolConsultado = parametros?['p_rol']?.toString();
                return [
                  {
                    'id': 'pac-1',
                    'nombre': 'Camila',
                    'apellido': 'Ruiz',
                    'correo': 'camila.largo@psicobloom.test',
                    'rol': 'paciente',
                    'cuenta_activa': true,
                    'total_registros': 1,
                  },
                ];
              case 'listar_profesionales_administracion':
                return [
                  {
                    'id_usuario': 'prof-1',
                    'id_profesional': 'prof-id-1',
                    'nombre': 'Mateo',
                    'apellido': 'Vega',
                    'correo': 'mateo@psicobloom.test',
                    'aprobacion': 'aprobado',
                    'cuenta_activa': true,
                    'especialidad': 'Psicología Clínica',
                  },
                ];
              case 'listar_especialidades_administracion':
                return [
                  {
                    'id_especialidad': 'esp-1',
                    'nombre':
                        'Psicología Clínica y Neuropsicología del Desarrollo',
                    'descripcion': 'Atención especializada para niños, adolescentes y adultos con seguimiento integral continuo durante todo el proceso terapéutico.',
                    'activa': true,
                  },
                ];
              case 'obtener_estado_validacion_demo':
                return construirEstadoDemo();
              case 'cambiar_validacion_automatica_demo':
                validacionActiva = parametros?['p_activa'] as bool? ?? true;
                return construirEstadoDemo();
              case 'corregir_resultado_validacion_automatica_admin':
                estadoOriginalDemo ??= estadoDemo;
                estadoDemo =
                    parametros?['p_nuevo_estado']?.toString() ?? estadoDemo;
                motivoManualDemo = parametros?['p_motivo']?.toString();
                decisionManualDemo = true;
                return construirEstadoDemo();
              case 'aprobar_profesional':
                llamadasAprobarProfesional.add(
                  Map<String, dynamic>.from(parametros ?? const {}),
                );
                return null;
              default:
                return const [];
            }
          },
        );

        for (final ancho in const [320.0, 360.0, 390.0, 430.0]) {
          tester.view.physicalSize = Size(ancho, 760);
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            _envolverApp(
              MediaQuery(
                data: MediaQueryData(
                  size: Size(ancho, 760),
                  textScaler: const TextScaler.linear(1.4),
                ),
                child: PantallaInicioAdministrador(
                  key: ValueKey('admin_etapa2_${ancho.toInt()}'),
                  perfilInicial: _crearPerfil(),
                  servicioAdministracion: servicio,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        // Navegar a Pacientes
        await tester.tap(find.byKey(const Key('navAdmin_usuarios')));
        await tester.pumpAndSettle();
        expect(ultimoRolConsultado, 'paciente');
        expect(find.text('Gestión de Pacientes'), findsOneWidget);
        expect(find.text('Editar'), findsOneWidget);
        expect(find.text('Historial de cuenta'), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('botonCopiarCorreoUsuario_pac-1')),
        );
        await tester.pump();
        expect(
          find.textContaining('camila.largo@psicobloom.test'),
          findsWidgets,
        );

        // Navegar a Profesionales, revisar decision real y corregir resultado automatico de demo
        await tester.tap(find.byKey(const Key('navAdmin_profesionales')));
        await tester.pumpAndSettle();
        expect(find.text('Gestión de Profesionales'), findsOneWidget);
        expect(
          find.text('Evaluación automática: Sin evaluación automática'),
          findsOneWidget,
        );

        await tester.drag(find.byType(ListView), const Offset(0, -500));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('botonRevisarDecisionProf_prof-1')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('botonRevisarDecisionProf_prof-1')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('dialogoRevisarDecisionProfesional')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('selectorDecisionRealProfesional')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Rechazar solicitud').last);
        await tester.pumpAndSettle();
        // Exige motivo de al menos 5 caracteres
        await tester.tap(
          find.byKey(const Key('botonConfirmarDecisionRealProfesional')),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Ingresa un motivo de al menos 5 caracteres.'),
          findsOneWidget,
        );
        await tester.enterText(
          find.byKey(const Key('campoMotivoDecisionRealProfesional')),
          'Documentación incompleta en revisión manual',
        );
        await tester.tap(
          find.byKey(const Key('botonConfirmarDecisionRealProfesional')),
        );
        await tester.pumpAndSettle();
        expect(llamadasAprobarProfesional.length, 1);
        expect(llamadasAprobarProfesional.single['p_decision'], 'rechazado');
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView), const Offset(0, 600));
        await tester.pumpAndSettle();

        // Al ver profesionales, no se mezclan casos de demostracion y se muestra el buscador de profesionales
        expect(
          find.byKey(const Key('buscadorProfesionalesAdmin')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('seccionAccionesAutomaticasProfesionales')),
          findsNothing,
        );

        // Seleccionar Acciones automaticas sustituye la lista de profesionales y ajusta el buscador
        await tester.ensureVisible(
          find.byKey(const Key('filtroProfesional_accionesAutomaticas')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('filtroProfesional_accionesAutomaticas')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('buscadorProfesionalesAdmin')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('tarjetaProfesionalAdmin_prof-1')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('seccionAccionesAutomaticasProfesionales')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('etiquetaOrigenAccion_sol-1')),
          findsOneWidget,
        );
        expect(find.text('Resultado automático'), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const Key('botonCorregirResultado_sol-1')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonCorregirResultado_sol-1')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('selectorEstadoCorreccionAutomatica')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Aprobada en demostración').last);
        await tester.pumpAndSettle();
        expect(find.text('Aprobada en demostración'), findsWidgets);
        await tester.enterText(
          find.byKey(const Key('campoMotivoCorreccionAutomatica')),
          'Título verificado manualmente en registro oficial',
        );
        await tester.tap(
          find.byKey(const Key('botonGuardarCorreccionAutomatica')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Intervención administrativa'), findsOneWidget);
        expect(
          find.text('Resultado original: Requiere revisión'),
          findsOneWidget,
        );
        expect(
          find.text(
            'Decisión manual del administrador (demostración); no es coincidencia automática ni verificación oficial.',
          ),
          findsOneWidget,
        );
        // Corregir una demostracion NO llama a aprobar_profesional
        expect(llamadasAprobarProfesional.length, 1);

        // Filtros en Acciones automaticas: Corregidas y Solicitudes reales
        await tester.ensureVisible(
          find.byKey(const Key('filtroAccionAutomatica_corregidas')),
        );
        await tester.tap(
          find.byKey(const Key('filtroAccionAutomatica_corregidas')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('tarjetaAccionAutomatica_sol-1')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('filtroAccionAutomatica_reales')),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(
            'No hay evaluaciones automáticas vinculadas a solicitudes reales.',
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('filtroAccionAutomatica_todas')));
        await tester.pumpAndSettle();

        // Volver a un filtro de profesionales muestra nuevamente la lista real y su buscador
        await tester.drag(find.byType(ListView), const Offset(0, 600));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('filtroProfesional_todos')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('filtroProfesional_todos')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('buscadorProfesionalesAdmin')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('tarjetaProfesionalAdmin_prof-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('seccionAccionesAutomaticasProfesionales')),
          findsNothing,
        );

        // Navegar a Especialidades
        await tester.tap(find.byKey(const Key('navAdmin_especialidades')));
        await tester.pumpAndSettle();
        expect(find.text('Administra las especialidades'), findsOneWidget);
        expect(
          find.text('Psicología Clínica y Neuropsicología del Desarrollo'),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('botonVerMasEspecialidad_esp-1')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Ver menos'), findsOneWidget);

        // Abrir Validacion automatica desde el menu lateral
        await tester.tap(find.byKey(const Key('botonMenuAdministrador')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('menuAdmin_validacionDemo')),
          200,
          scrollable: find
              .descendant(
                of: find.byType(Drawer),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(find.text('Gestión de pacientes'), findsOneWidget);
        expect(find.text('Validación automática'), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const Key('menuAdmin_validacionDemo')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('menuAdmin_validacionDemo')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('dialogoValidacionAutomaticaAdmin')),
          findsOneWidget,
        );
        expect(
          find.text(
            'Compara los datos de las solicitudes. Revisa los resultados en Gestión de Profesionales.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('ficticia'), findsNothing);
        expect(find.text('Agregar solicitud'), findsNothing);
        expect(find.text('Restablecer casos'), findsNothing);
      },
    );

    testWidgets(
      'Dialogo Corregir resultado muestra Aprobada en demostración completo en pantalla estrecha con teclado abierto',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;

        String? estadoEnviado;
        final servicio = ServicioAdministracion(
          ejecutorRpc: (funcion, {parametros}) async {
            if (funcion == 'obtener_estado_validacion_demo') {
              return {
                'auto_aprobacion_activa': true,
                'solicitudes': [
                  {
                    'id_solicitud': 'sol-teclado',
                    'nombre_completo': 'Persona Ficticia Sin Registro',
                    'estado': 'Requiere revisión',
                  },
                ],
              };
            }
            if (funcion == 'corregir_resultado_validacion_automatica_admin') {
              estadoEnviado = parametros?['p_nuevo_estado']?.toString();
              return {
                'auto_aprobacion_activa': true,
                'solicitudes': [
                  {
                    'id_solicitud': 'sol-teclado',
                    'nombre_completo': 'Persona Ficticia Sin Registro',
                    'estado': estadoEnviado,
                    'estado_original': 'Requiere revisión',
                    'decision_manual_aplicada': true,
                    'motivo_manual': parametros?['p_motivo']?.toString(),
                  },
                ],
              };
            }
            return const [];
          },
        );

        await tester.pumpWidget(
          _envolverApp(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                viewInsets: EdgeInsets.only(bottom: 260),
                textScaler: TextScaler.linear(1.3),
              ),
              child: PantallaInicioAdministrador(
                perfilInicial: _crearPerfil(),
                servicioAdministracion: servicio,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('navAdmin_profesionales')));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView), const Offset(0, -200));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('filtroProfesional_accionesAutomaticas')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('filtroProfesional_accionesAutomaticas')),
        );
        await tester.pumpAndSettle();

        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('botonCorregirResultado_sol-teclado')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('botonCorregirResultado_sol-teclado')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('dialogoCorregirValidacionAutomatica')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('selectorEstadoCorreccionAutomatica')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Aprobada en demostración').last);
        await tester.pumpAndSettle();

        final finderTextoCompleto = find.descendant(
          of: find.byKey(const Key('selectorEstadoCorreccionAutomatica')),
          matching: find.text('Aprobada en demostración'),
        );
        expect(finderTextoCompleto, findsOneWidget);
        final widgetTexto = tester.widget<Text>(finderTextoCompleto);
        expect(widgetTexto.softWrap, isTrue);
        expect(widgetTexto.overflow, isNull);

        await tester.enterText(
          find.byKey(const Key('campoMotivoCorreccionAutomatica')),
          'Decisión manual con teclado visible',
        );
        await tester.tap(
          find.byKey(const Key('botonGuardarCorreccionAutomatica')),
        );
        await tester.pumpAndSettle();

        expect(estadoEnviado, 'Aprobada en demostración');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'RNF-04: Corregir resultado se adapta a 320, 360, 390 y 430 px con texto normal y ampliado sin recortes',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final ancho in const <double>[320, 360, 390, 430]) {
          for (final escala in const <double>[1.0, 1.3]) {
            tester.view.physicalSize = Size(ancho, 760);
            tester.view.devicePixelRatio = 1.0;

            String? estadoEnviado;
            final servicio = ServicioAdministracion(
              ejecutorRpc: (funcion, {parametros}) async {
                if (funcion == 'obtener_estado_validacion_demo') {
                  return {
                    'auto_aprobacion_activa': true,
                    'solicitudes': [
                      {
                        'id_solicitud': 'sol-rnf04',
                        'nombre_completo': 'Persona Ficticia Sin Registro',
                        'estado': 'Requiere revisión',
                      },
                    ],
                  };
                }
                if (funcion ==
                    'corregir_resultado_validacion_automatica_admin') {
                  estadoEnviado = parametros?['p_nuevo_estado']?.toString();
                  return {
                    'auto_aprobacion_activa': true,
                    'solicitudes': [
                      {
                        'id_solicitud': 'sol-rnf04',
                        'nombre_completo': 'Persona Ficticia Sin Registro',
                        'estado': estadoEnviado,
                        'estado_original': 'Requiere revisión',
                        'decision_manual_aplicada': true,
                        'motivo_manual': parametros?['p_motivo']?.toString(),
                      },
                    ],
                  };
                }
                return const [];
              },
            );

            await tester.pumpWidget(
              _envolverApp(
                MediaQuery(
                  key: ValueKey('mq_${ancho}_$escala'),
                  data: MediaQueryData(
                    size: Size(ancho, 760),
                    textScaler: TextScaler.linear(escala),
                  ),
                  child: PantallaInicioAdministrador(
                    perfilInicial: _crearPerfil(),
                    servicioAdministracion: servicio,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            await tester.tap(find.byKey(const Key('navAdmin_profesionales')));
            await tester.pumpAndSettle();
            await tester.ensureVisible(
              find.byKey(const Key('filtroProfesional_accionesAutomaticas')),
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const Key('filtroProfesional_accionesAutomaticas')),
            );
            await tester.pumpAndSettle();

            await tester.drag(find.byType(ListView), const Offset(0, -350));
            await tester.pumpAndSettle();
            await tester.ensureVisible(
              find.byKey(const Key('botonCorregirResultado_sol-rnf04')),
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const Key('botonCorregirResultado_sol-rnf04')),
            );
            await tester.pumpAndSettle();

            await tester.tap(
              find.byKey(const Key('selectorEstadoCorreccionAutomatica')),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.text('Aprobada en demostración').last);
            await tester.pumpAndSettle();

            final finderTextoCompleto = find.descendant(
              of: find.byKey(const Key('selectorEstadoCorreccionAutomatica')),
              matching: find.text('Aprobada en demostración'),
            );
            expect(
              finderTextoCompleto,
              findsOneWidget,
              reason: 'Debe verse completo en ancho $ancho y escala $escala',
            );
            final widgetTexto = tester.widget<Text>(finderTextoCompleto);
            expect(widgetTexto.softWrap, isTrue);
            expect(widgetTexto.overflow, isNull);

            await tester.enterText(
              find.byKey(const Key('campoMotivoCorreccionAutomatica')),
              'Verificación manual RNF-04 ($ancho/$escala)',
            );
            await tester.tap(
              find.byKey(const Key('botonGuardarCorreccionAutomatica')),
            );
            await tester.pumpAndSettle();

            expect(estadoEnviado, 'Aprobada en demostración');
            expect(find.text('Intervención administrativa'), findsOneWidget);
            expect(tester.takeException(), isNull);
          }
        }
      },
    );
  });
}
