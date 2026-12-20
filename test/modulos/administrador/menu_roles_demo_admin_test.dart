import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/controladores/controlador_administracion.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';
import 'package:boom/modulos/administrador/vistas/panel_menu_desplegable_administrador.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_administradores_admin.dart';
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
                return {'ok': true, 'id_usuario': parametros?['p_usuario_id']};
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
              debeCargar: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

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

        expect(
          find.byKey(const Key('botonAsignarComoAdministrador')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('botonAsignarComoAdministrador')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('botonConfirmarAsignarAdmin')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('botonConfirmarAsignarAdmin')));
        await tester.pumpAndSettle();

        expect(asignado, isTrue);
        expect(find.byKey(const Key('tarjetaAdmin_pac-nuevo')), findsOneWidget);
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
}
