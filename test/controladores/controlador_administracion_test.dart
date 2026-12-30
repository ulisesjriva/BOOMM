import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/controladores/controlador_administracion.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_inicio_administrador.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

class _ServicioAdministracionFalso extends ServicioAdministracion {
  List<ProfesionalPendienteRevision> listaPendientes;
  bool fallarCarga = false;
  bool fallarRevision = false;
  final List<Map<String, dynamic>> decisionesRegistradas = [];

  _ServicioAdministracionFalso({required this.listaPendientes});

  @override
  Future<List<ProfesionalPendienteRevision>>
  listarProfesionalesPendientes() async {
    if (fallarCarga) {
      throw const ErrorAdministracion(
        'No se pudieron consultar las solicitudes pendientes.',
      );
    }
    return List<ProfesionalPendienteRevision>.unmodifiable(listaPendientes);
  }

  @override
  Future<void> revisarProfesional({
    required String profesionalId,
    required bool aprobar,
    String? motivo,
  }) async {
    if (!aprobar && (motivo == null || motivo.trim().length < 5)) {
      throw const ErrorAdministracion(
        'Indica un motivo de rechazo de al menos 5 caracteres.',
      );
    }
    if (fallarRevision) {
      throw const ErrorAdministracion(
        'No se pudo registrar la decisión administrativa.',
      );
    }
    decisionesRegistradas.add(<String, dynamic>{
      'profesionalId': profesionalId,
      'aprobar': aprobar,
      'motivo': motivo?.trim(),
    });
    listaPendientes = listaPendientes
        .where(
          (item) =>
              item.idUsuario != profesionalId &&
              item.idProfesional != profesionalId,
        )
        .toList();
  }
}

void main() {
  const adminAutorizado = PerfilUsuario(
    id: 'admin-1',
    nombre: 'Sara',
    apellido: 'Altamirano',
    correo: 'admin@gmail.com',
    rol: 'administrador',
    aprobacion: 'no_aplica',
    cuentaActiva: true,
  );

  final solicitudUno = ProfesionalPendienteRevision.desdeMapa(const {
    'id': 'usr-prof-101',
    'id_profesional': 'prof-tabla-901',
    'nombre': 'Elena',
    'apellido': 'Montalvo',
    'correo': 'elena.montalvo@gmail.com',
    'especialidad': 'Psicología Clínica',
    'numero_registro': 'MSP-06-2026',
    'creado_en': '2026-11-10T14:30:00Z',
  });

  final solicitudDos = ProfesionalPendienteRevision.desdeMapa(const {
    'id': 'usr-prof-102',
    'id_profesional': 'prof-tabla-902',
    'nombre': 'Roberto',
    'apellido': 'Salazar',
    'correo': 'roberto.salazar@gmail.com',
    'especialidad': 'Psicología Infantil y Adolescente',
    'numero_registro': 'MSP-06-2027',
    'creado_en': '2026-11-11T09:15:00Z',
  });

  group('I2-06 - ControladorAdministracion y distincion id_usuario / id_profesional', () {
    test('Distingue idUsuario e idProfesional y aprueba o rechaza con motivo valido', () async {
      expect(solicitudUno.idUsuario, equals('usr-prof-101'));
      expect(solicitudUno.idProfesional, equals('prof-tabla-901'));
      expect(solicitudUno.idUsuario, isNot(equals(solicitudUno.idProfesional)));

      final servicio = _ServicioAdministracionFalso(
        listaPendientes: [solicitudUno, solicitudDos],
      );
      final controlador = ControladorAdministracion(servicio: servicio);
      addTearDown(controlador.dispose);

      await controlador.cargarPendientes();
      expect(controlador.pendientes.length, equals(2));
      expect(controlador.mensajeError, isNull);

      // 1. Aprobar primera solicitud usando idUsuario
      final aprobada = await controlador.decidirSolicitud(
        profesionalId: solicitudUno.idUsuario,
        aprobar: true,
      );
      expect(aprobada, isTrue);
      expect(controlador.pendientes.length, equals(1));
      expect(controlador.pendientes.single.idUsuario, equals('usr-prof-102'));
      expect(controlador.mensajeExito, contains('aprobada'));

      // 2. Rechazar con motivo menor a 5 caracteres falla y conserva el pendiente
      final rechazoCorto = await controlador.decidirSolicitud(
        profesionalId: solicitudDos.idUsuario,
        aprobar: false,
        motivo: 'no',
      );
      expect(rechazoCorto, isFalse);
      expect(controlador.pendientes.length, equals(1));
      expect(controlador.mensajeError, contains('5 caracteres'));

      // 3. Rechazar con motivo valido (>= 5 caracteres) registra decision y limpia lista
      final rechazoValido = await controlador.decidirSolicitud(
        profesionalId: solicitudDos.idUsuario,
        aprobar: false,
        motivo: 'Número de registro profesional incompleto.',
      );
      expect(rechazoValido, isTrue);
      expect(controlador.pendientes, isEmpty);
      expect(controlador.mensajeExito, contains('rechazada'));
      expect(servicio.decisionesRegistradas.length, equals(2));
    });

    testWidgets(
      'PantallaInicioAdministrador muestra pendientes, valida motivo de rechazo y aprueba solicitudes',
      (WidgetTester probador) async {
        probador.view.physicalSize = const Size(1080, 2400);
        probador.view.devicePixelRatio = 2.0;
        addTearDown(probador.view.resetPhysicalSize);
        addTearDown(probador.view.resetDevicePixelRatio);

        final servicio = _ServicioAdministracionFalso(
          listaPendientes: [solicitudUno, solicitudDos],
        );

        await probador.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioAdministrador(
              perfilInicial: adminAutorizado,
              servicioAdministracion: servicio,
            ),
          ),
        );
        await probador.pumpAndSettle();

        expect(find.text('Elena Montalvo'), findsOneWidget);
        expect(find.text('elena.montalvo@gmail.com'), findsOneWidget);
        expect(find.text('Registro profesional: MSP-06-2026'), findsOneWidget);
        expect(find.text('Roberto Salazar'), findsOneWidget);

        // Aprobar a Elena Montalvo
        await probador.tap(find.text('Aprobar').first);
        await probador.pumpAndSettle();

        expect(find.text('Elena Montalvo'), findsNothing);
        expect(find.text('Solicitud profesional aprobada.'), findsOneWidget);

        // Intentar rechazar a Roberto Salazar con motivo corto y luego valido
        await probador.tap(find.text('Rechazar').first);
        await probador.pumpAndSettle();

        expect(find.text('Rechazar solicitud'), findsOneWidget);
        await probador.enterText(find.byType(TextField), 'mal');
        await probador.tap(find.text('Confirmar rechazo'));
        await probador.pumpAndSettle();

        // El dialogo permanece abierto mostrando el error de validacion
        expect(
          find.text('Indica un motivo de rechazo de al menos 5 caracteres.'),
          findsOneWidget,
        );

        await probador.enterText(
          find.byType(TextField),
          'Falta acreditar el registro sanitario MSP.',
        );
        await probador.tap(find.text('Confirmar rechazo'));
        await probador.pumpAndSettle();

        expect(find.text('Roberto Salazar'), findsNothing);
        expect(
          find.text(
            'No hay solicitudes profesionales pendientes de revisión en este momento.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'PantallaInicioAdministrador bloquea el acceso si el rol no es administrador',
      (WidgetTester probador) async {
        const pacienteNoAutorizado = PerfilUsuario(
          id: 'pac-1',
          nombre: 'Lucía',
          apellido: 'Vega',
          rol: 'paciente',
          aprobacion: 'no_aplica',
          cuentaActiva: true,
        );

        await probador.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioAdministrador(
              perfilInicial: pacienteNoAutorizado,
              servicioAdministracion: _ServicioAdministracionFalso(
                listaPendientes: [solicitudUno],
              ),
            ),
          ),
        );
        await probador.pumpAndSettle();

        // No expone las solicitudes pendientes a un usuario sin rol administrador
        expect(find.text('Elena Montalvo'), findsNothing);
      },
    );
  });

  group('Auditoria de desactivacion y reactivacion de cuentas', () {
    test('Rechaza motivos vacios, menores a 5 o mayores a 500 caracteres sin invocar RPC ni alterar el estado', () async {
      var llamadasRpc = 0;
      final servicio = ServicioAdministracion(
        ejecutorRpc: (nombreFuncion, {parametros}) async {
          llamadasRpc += 1;
          if (nombreFuncion == 'listar_usuarios_administracion') {
            return [
              {
                'id': 'usr-pac-1',
                'nombre': 'Camila',
                'apellido': 'Paredes',
                'correo': 'camila@gmail.com',
                'rol': 'paciente',
                'cuenta_activa': true,
                'aprobacion': 'no_aplica',
                'total_registros': 1,
              },
            ];
          }
          return null;
        },
      );
      final controlador = ControladorAdministracion(servicio: servicio);
      addTearDown(controlador.dispose);

      await controlador.cargarUsuarios();
      expect(llamadasRpc, equals(1));
      expect(controlador.usuarios.single.cuentaActiva, isTrue);

      // Motivo vacio
      final okVacio = await controlador.cambiarEstadoCuenta(
        usuarioId: 'usr-pac-1',
        activo: false,
        motivo: '   ',
      );
      expect(okVacio, isFalse);
      expect(controlador.mensajeError, contains('5 caracteres'));
      expect(llamadasRpc, equals(1));
      expect(controlador.usuarios.single.cuentaActiva, isTrue);

      // Motivo corto (< 5 caracteres)
      final okCorto = await controlador.cambiarEstadoCuenta(
        usuarioId: 'usr-pac-1',
        activo: false,
        motivo: 'test',
      );
      expect(okCorto, isFalse);
      expect(controlador.mensajeError, contains('5 caracteres'));
      expect(llamadasRpc, equals(1));

      // Motivo excesivamente largo (> 500 caracteres)
      final okLargo = await controlador.cambiarEstadoCuenta(
        usuarioId: 'usr-pac-1',
        activo: false,
        motivo: 'a' * 501,
      );
      expect(okLargo, isFalse);
      expect(controlador.mensajeError, contains('500 caracteres'));
      expect(llamadasRpc, equals(1));
      expect(controlador.usuarios.single.cuentaActiva, isTrue);
    });

    test('Desactivar y reactivar guarda ambos motivos en el historial conservando eventos previos', () async {
      final bitacoraServidor = <Map<String, dynamic>>[];
      var estadoCuentaServidor = true;
      var contadorEventos = 0;

      final servicio = ServicioAdministracion(
        ejecutorRpc: (nombreFuncion, {parametros}) async {
          switch (nombreFuncion) {
            case 'listar_usuarios_administracion':
              return [
                {
                  'id': 'usr-pac-2',
                  'nombre': 'Mateo',
                  'apellido': 'Lozano',
                  'correo': 'mateo@gmail.com',
                  'rol': 'paciente',
                  'cuenta_activa': estadoCuentaServidor,
                  'aprobacion': 'no_aplica',
                  'total_registros': 1,
                },
              ];
            case 'cambiar_estado_cuenta':
              final activo = parametros?['p_activo'] as bool;
              final motivo = (parametros?['p_motivo'] as String).trim();
              estadoCuentaServidor = activo;
              contadorEventos += 1;
              bitacoraServidor.insert(0, {
                'id_auditoria': 'aud-$contadorEventos',
                'usuario_id': parametros?['p_usuario_id'],
                'nombre_usuario': 'Mateo Lozano',
                'correo_usuario': 'mateo@gmail.com',
                'rol_usuario': 'paciente',
                'accion': activo ? 'Reactivar cuenta' : 'Deshabilitar cuenta',
                'motivo': motivo,
                'detalle':
                    '${activo ? 'Se reactivó' : 'Se deshabilitó'} la cuenta de Mateo Lozano. Motivo: $motivo',
                'admin_id': adminAutorizado.id,
                'nombre_administrador': 'Sara Altamirano',
                'correo_administrador': adminAutorizado.correo,
                'fecha_evento': '2026-12-04T10:0$contadorEventos:00Z',
              });
              return null;
            case 'listar_historial_estado_cuenta_administracion':
              final filtroUsuario = parametros?['p_usuario_id'] as String?;
              return bitacoraServidor
                  .where(
                    (e) =>
                        filtroUsuario == null ||
                        e['usuario_id'] == filtroUsuario,
                  )
                  .toList();
            default:
              return null;
          }
        },
      );

      final controlador = ControladorAdministracion(servicio: servicio);
      addTearDown(controlador.dispose);

      await controlador.cargarUsuarios();
      expect(controlador.usuarios.single.cuentaActiva, isTrue);

      // 1. Desactivar con motivo especifico
      final desactivado = await controlador.cambiarEstadoCuenta(
        usuarioId: 'usr-pac-2',
        activo: false,
        motivo: 'Incumplimiento reiterado de normas de convivencia.',
      );
      expect(desactivado, isTrue);
      expect(controlador.usuarios.single.cuentaActiva, isFalse);

      // 2. Reactivar con un motivo distinto
      final reactivado = await controlador.cambiarEstadoCuenta(
        usuarioId: 'usr-pac-2',
        activo: true,
        motivo: 'Usuario regularizó su situación tras verificación.',
      );
      expect(reactivado, isTrue);
      expect(controlador.usuarios.single.cuentaActiva, isTrue);

      // 3. Consultar historial: conserva ambos eventos sin sobrescribir el primero
      final historial = await controlador.consultarHistorialEstadoCuenta(
        usuarioId: 'usr-pac-2',
      );
      expect(historial.length, equals(2));

      expect(historial[0].esReactivacion, isTrue);
      expect(
        historial[0].motivo,
        equals('Usuario regularizó su situación tras verificación.'),
      );
      expect(historial[0].nombreAdministrador, equals('Sara Altamirano'));
      expect(historial[0].fechaEvento, isNotNull);

      expect(historial[1].esReactivacion, isFalse);
      expect(
        historial[1].motivo,
        equals('Incumplimiento reiterado de normas de convivencia.'),
      );
      expect(historial[1].nombreAdministrador, equals('Sara Altamirano'));
      expect(historial[1].fechaEvento, isNotNull);
    });

    test('Bloquea operacion y consulta de historial para usuarios sin permisos administrativos (42501)', () async {
      final servicio = ServicioAdministracion(
        ejecutorRpc: (nombreFuncion, {parametros}) async {
          throw const PostgrestException(
            message: 'Solo un administrador activo puede consultar o modificar cuentas.',
            code: '42501',
          );
        },
      );
      final controlador = ControladorAdministracion(servicio: servicio);
      addTearDown(controlador.dispose);

      final cambio = await controlador.cambiarEstadoCuenta(
        usuarioId: 'usr-pac-3',
        activo: false,
        motivo: 'Intento sin permisos administrativos.',
      );
      expect(cambio, isFalse);
      expect(controlador.mensajeError, isNotNull);
      expect(controlador.mensajeError, isNotEmpty);

      await expectLater(
        () =>
            controlador.consultarHistorialEstadoCuenta(usuarioId: 'usr-pac-3'),
        throwsA(isA<ErrorAdministracion>()),
      );
    });

    test('Fallo en el servidor mantiene estado intacto, muestra error real y permite reintentar sin duplicar eventos', () async {
      var fallarSiguienteIntento = true;
      final bitacoraServidor = <Map<String, dynamic>>[];

      final servicio = ServicioAdministracion(
        ejecutorRpc: (nombreFuncion, {parametros}) async {
          if (nombreFuncion == 'listar_usuarios_administracion') {
            return [
              {
                'id': 'usr-pac-4',
                'nombre': 'Daniela',
                'apellido': 'Cruz',
                'correo': 'daniela@gmail.com',
                'rol': 'paciente',
                'cuenta_activa': true,
                'aprobacion': 'no_aplica',
                'total_registros': 1,
              },
            ];
          }
          if (nombreFuncion == 'cambiar_estado_cuenta') {
            if (fallarSiguienteIntento) {
              fallarSiguienteIntento = false;
              throw const PostgrestException(
                message: 'Fallo temporal al registrar auditoría en servidor.',
                code: '50000',
              );
            }
            bitacoraServidor.add({
              'id_auditoria': 'aud-unico',
              'usuario_id': parametros?['p_usuario_id'],
              'nombre_usuario': 'Daniela Cruz',
              'correo_usuario': 'daniela@gmail.com',
              'rol_usuario': 'paciente',
              'accion': 'Deshabilitar cuenta',
              'motivo': parametros?['p_motivo'],
              'detalle': 'Motivo: ${parametros?['p_motivo']}',
              'admin_id': adminAutorizado.id,
              'nombre_administrador': 'Sara Altamirano',
              'correo_administrador': adminAutorizado.correo,
              'fecha_evento': '2026-12-04T11:20:00Z',
            });
            return null;
          }
          if (nombreFuncion ==
              'listar_historial_estado_cuenta_administracion') {
            return bitacoraServidor;
          }
          return null;
        },
      );

      final controlador = ControladorAdministracion(servicio: servicio);
      addTearDown(controlador.dispose);

      await controlador.cargarUsuarios();

      // Primer intento falla en el servidor (rollback atomico: 0 eventos registrados)
      final primerIntento = await controlador.cambiarEstadoCuenta(
        usuarioId: 'usr-pac-4',
        activo: false,
        motivo: 'Solicitud de baja temporal verificada.',
      );
      expect(primerIntento, isFalse);
      expect(controlador.usuarios.single.cuentaActiva, isTrue);
      expect(controlador.mensajeError, isNotNull);
      expect(bitacoraServidor, isEmpty);

      // Reintento limpio: actualiza estado y registra un unico evento
      final reintento = await controlador.cambiarEstadoCuenta(
        usuarioId: 'usr-pac-4',
        activo: false,
        motivo: 'Solicitud de baja temporal verificada.',
      );
      expect(reintento, isTrue);
      expect(controlador.usuarios.single.cuentaActiva, isFalse);
      expect(controlador.mensajeError, isNull);

      final historial = await controlador.consultarHistorialEstadoCuenta(
        usuarioId: 'usr-pac-4',
      );
      expect(historial.length, equals(1));
      expect(
        historial.single.motivo,
        equals('Solicitud de baja temporal verificada.'),
      );
    });

    testWidgets(
      'PantallaInicioAdministrador permite desactivar, reactivar y consultar el historial con reintento ante error',
      (WidgetTester probador) async {
        probador.view.physicalSize = const Size(1280, 2400);
        probador.view.devicePixelRatio = 2.0;
        addTearDown(probador.view.resetPhysicalSize);
        addTearDown(probador.view.resetDevicePixelRatio);

        var cuentaActiva = true;
        var fallarPrimeraConsultaHistorial = true;
        final bitacora = <Map<String, dynamic>>[];

        final servicio = ServicioAdministracion(
          ejecutorRpc: (nombreFuncion, {parametros}) async {
            switch (nombreFuncion) {
              case 'listar_profesionales_pendientes':
                return const [];
              case 'listar_usuarios_administracion':
                return [
                  {
                    'id': 'usr-pac-ui',
                    'nombre': 'Valeria',
                    'apellido': 'Naranjo',
                    'correo': 'valeria@gmail.com',
                    'rol': 'paciente',
                    'cuenta_activa': cuentaActiva,
                    'aprobacion': 'no_aplica',
                    'total_registros': 1,
                  },
                ];
              case 'cambiar_estado_cuenta':
                final activo = parametros?['p_activo'] as bool;
                final motivo = (parametros?['p_motivo'] as String).trim();
                cuentaActiva = activo;
                bitacora.insert(0, {
                  'id_auditoria': 'aud-ui-${bitacora.length + 1}',
                  'usuario_id': 'usr-pac-ui',
                  'nombre_usuario': 'Valeria Naranjo',
                  'correo_usuario': 'valeria@gmail.com',
                  'rol_usuario': 'paciente',
                  'accion': activo ? 'Reactivar cuenta' : 'Deshabilitar cuenta',
                  'motivo': motivo,
                  'detalle': 'Motivo: $motivo',
                  'admin_id': adminAutorizado.id,
                  'nombre_administrador': 'Sara Altamirano',
                  'correo_administrador': adminAutorizado.correo,
                  'fecha_evento': '2026-12-04T15:0${bitacora.length}:00Z',
                });
                return null;
              case 'listar_historial_estado_cuenta_administracion':
                if (fallarPrimeraConsultaHistorial) {
                  fallarPrimeraConsultaHistorial = false;
                  throw const PostgrestException(
                    message: 'Error temporal consultando historial.',
                    code: '50000',
                  );
                }
                return bitacora;
              default:
                return const [];
            }
          },
        );

        await probador.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioAdministrador(
              perfilInicial: adminAutorizado,
              servicioAdministracion: servicio,
            ),
          ),
        );
        await probador.pumpAndSettle();

        // Ir a la pestana Usuarios
        await probador.tap(find.text('Usuarios'));
        await probador.pumpAndSettle();

        expect(find.text('Valeria Naranjo'), findsOneWidget);

        // Abrir detalle de la cuenta desde la tarjeta compacta
        await probador.tap(
          find.byKey(const Key('botonVerDetalleUsuarioAdmin_usr-pac-ui')),
        );
        await probador.pumpAndSettle();

        // Desactivar cuenta
        await probador.tap(
          find.byKey(const Key('botonEstadoCuenta_usr-pac-ui')),
        );
        await probador.pumpAndSettle();

        expect(find.text('Desactivar cuenta'), findsOneWidget);
        await probador.enterText(
          find.byType(TextField).last,
          'Cuenta suspendida por verificación de identidad.',
        );
        await probador.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(ElevatedButton, 'Desactivar'),
          ),
        );
        await probador.pumpAndSettle();

        // Reactivar cuenta con un motivo diferente
        await probador.tap(
          find.byKey(const Key('botonEstadoCuenta_usr-pac-ui')),
        );
        await probador.pumpAndSettle();

        expect(find.text('Reactivar cuenta'), findsOneWidget);
        await probador.enterText(
          find.byType(TextField).last,
          'Identidad verificada satisfactoriamente.',
        );
        await probador.tap(find.text('Confirmar reactivación'));
        await probador.pumpAndSettle();

        // Abrir historial de estado de cuenta
        await probador.tap(
          find.byKey(const Key('botonHistorialCuenta_usr-pac-ui')),
        );
        await probador.pumpAndSettle();

        expect(find.text('Historial de estado de cuenta'), findsOneWidget);
        // Primera consulta falla y ofrece boton Reintentar
        expect(
          find.byKey(const Key('botonReintentarHistorialCuenta')),
          findsOneWidget,
        );

        // Reintentar carga historial con ambos motivos conservados
        await probador.tap(
          find.byKey(const Key('botonReintentarHistorialCuenta')),
        );
        await probador.pumpAndSettle();

        expect(
          find.text('Motivo: Identidad verificada satisfactoriamente.'),
          findsOneWidget,
        );
        expect(
          find.text('Motivo: Cuenta suspendida por verificación de identidad.'),
          findsOneWidget,
        );
        expect(find.text('Administrador: Sara Altamirano'), findsNWidgets(2));
      },
    );
  });
}
