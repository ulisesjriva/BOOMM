import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/controladores/controlador_administracion.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';
import 'package:boom/modulos/administrador/vistas/hoja_detalle_cuenta_admin.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_inicio_administrador.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/profesional/servicios/servicio_citas_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_disponibilidad_profesional.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_inicio_profesional.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_soporte_reportes.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

class _ServicioSesionDummy extends ServicioSesion {
  const _ServicioSesionDummy();
}

void main() {
  const adminAutorizado = PerfilUsuario(
    id: 'adm-62',
    nombre: 'Sara',
    apellido: 'Altamirano',
    correo: 'admin@psicobloom.ec',
    rol: 'administrador',
    aprobacion: 'no_aplica',
    cuentaActiva: true,
  );

  ServicioNotificacionesSistema crearNotifVacio() {
    return ServicioNotificacionesSistema(
      ejecutorRpc: (nombre, {parametros}) async =>
          const <Map<String, dynamic>>[],
    );
  }

  group('Etapa 6.2 - Exportacion CSV de profesionales', () {
    test('invoca exportar_profesionales_csv con estado y especialidad opcional y valida errores', () async {
      final llamadas = <Map<String, dynamic>>[];
      var simularError = '';

      final servicio = ServicioAdministracion(
        ejecutorRpc: (nombreFuncion, {parametros}) async {
          llamadas.add({
            'funcion': nombreFuncion,
            'parametros': Map<String, dynamic>.from(parametros ?? const {}),
          });
          if (simularError == '42501') {
            throw const PostgrestException(
              message: 'Se requiere administrador activo.',
              code: '42501',
            );
          }
          if (simularError == '22023') {
            throw const PostgrestException(
              message: 'Estado de filtro no válido: otro.',
              code: '22023',
            );
          }
          return 'ID Usuario;ID Profesional;Nombre;Apellido;Correo;Especialidad;Aprobación;Cuenta Activa;N° Registro;Experiencia (años);Teléfono;Modalidad;Dirección;Fecha Creación\n'
              '"u-1";"p-1";"Ana";"Torres";"ana@correo.ec";"Psicología Clínica";"aprobado";"Sí";"MSP-1";"5";"0991234567";"Virtual";"";"2026-12-20 09:30:00"\n';
        },
      );

      final csv = await servicio.exportarProfesionalesCsv(
        estado: 'aprobado',
        especialidadId: 'esp-123',
      );
      expect(csv, contains('ID Usuario;ID Profesional;Nombre;Apellido'));
      expect(csv, contains('Psicología Clínica'));
      expect(llamadas.single['funcion'], 'exportar_profesionales_csv');
      expect(llamadas.single['parametros'], {
        'p_estado': 'aprobado',
        'p_especialidad_id': 'esp-123',
      });

      await expectLater(
        () => servicio.exportarProfesionalesCsv(estado: 'invalido'),
        throwsA(isA<ErrorAdministracion>()),
      );
      expect(llamadas, hasLength(1));

      final controlador = ControladorAdministracion(servicio: servicio);
      addTearDown(controlador.dispose);

      simularError = '42501';
      final csvSinPermiso = await controlador.exportarProfesionalesCsv(
        estado: 'todos',
      );
      expect(csvSinPermiso, isNull);
      expect(controlador.mensajeError, contains('administrador activo'));

      simularError = '22023';
      final csvFiltroMal = await controlador.exportarProfesionalesCsv(
        estado: 'rechazado',
      );
      expect(csvFiltroMal, isNull);
      expect(controlador.mensajeError, contains('no válido'));
    });

    test('formatearFechaHoraEcuadorAdmin convierte UTC a America/Guayaquil (UTC-5)', () {
      final fechaUtc = DateTime.utc(2026, 12, 29, 15, 45);
      expect(formatearFechaHoraEcuadorAdmin(fechaUtc), '29/12/2026 · 10:45');
    });
  });

  group('Etapa 6.2 - Tarjetas informativas, detalle, menu lateral y acciones admin', () {
    testWidgets(
      'tarjeta de Usuarios muestra datos utiles y accesos directos; detalle no inventa telefono',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final servicio = ServicioAdministracion(
          ejecutorRpc: (nombreFuncion, {parametros}) async {
            switch (nombreFuncion) {
              case 'listar_profesionales_pendientes':
                return const <Map<String, dynamic>>[];
              case 'listar_usuarios_administracion':
                return <Map<String, dynamic>>[
                  {
                    'id': 'pac-62',
                    'nombre': 'María',
                    'apellido': 'Salazar',
                    'correo': 'maria.salazar@correo.ec',
                    'rol': 'paciente',
                    'cuenta_activa': true,
                    'aprobacion': 'no_aplica',
                    'foto_url': null,
                    'creado_en': '2026-12-20T17:15:00Z',
                    'total_registros': 1,
                  },
                ];
              default:
                return const <Map<String, dynamic>>[];
            }
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioAdministrador(
              perfilInicial: adminAutorizado,
              pestanaInicial: 1,
              servicioSesion: const _ServicioSesionDummy(),
              servicioAdministracion: servicio,
              servicioNotificaciones: crearNotifVacio(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final tarjeta = find.byKey(const Key('tarjetaUsuarioAdmin_pac-62'));
        expect(tarjeta, findsOneWidget);
        expect(
          find.descendant(of: tarjeta, matching: find.text('María Salazar')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: tarjeta,
            matching: find.text('maria.salazar@correo.ec'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tarjeta, matching: find.text('MS')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tarjeta, matching: find.text('Paciente')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tarjeta, matching: find.text('Activo')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tarjeta, matching: find.text('Ver detalle')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tarjeta, matching: find.text('Corregir datos')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tarjeta, matching: find.text('Desactivar')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tarjeta, matching: find.text('Historial')),
          findsOneWidget,
        );

        // Al abrir Ver detalle muestra correo y fecha en hora de Ecuador sin inventar teléfono
        await tester.tap(
          find.byKey(const Key('botonVerDetalleUsuarioAdmin_pac-62')),
        );
        await tester.pumpAndSettle();

        final hoja = find.byKey(const Key('hojaDetalleUsuarioAdmin_pac-62'));
        expect(hoja, findsOneWidget);
        expect(
          find.descendant(
            of: hoja,
            matching: find.text('maria.salazar@correo.ec'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: hoja, matching: find.text('20/12/2026 · 12:15')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: hoja, matching: find.text('Teléfono')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Profesionales muestra informacion util, motivo_rechazo real solo en rechazado, accesos directos, detalle y exportacion CSV',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        String aprobacionPend = 'pendiente';
        String? motivoPend;
        bool activoPend = true;
        final llamadas = <String>[];

        final servicio = ServicioAdministracion(
          ejecutorRpc: (nombreFuncion, {parametros}) async {
            llamadas.add(nombreFuncion);
            switch (nombreFuncion) {
              case 'listar_profesionales_pendientes':
                return const <Map<String, dynamic>>[];
              case 'listar_profesionales_administracion':
                return <Map<String, dynamic>>[
                  {
                    'id_usuario': 'prof-rej',
                    'id_profesional': 'p-rej',
                    'nombre': 'Diego',
                    'apellido': 'Cueva',
                    'correo': 'diego.cueva@correo.ec',
                    'aprobacion': 'rechazado',
                    'cuenta_activa': true,
                    'especialidad':
                        'Psicología Clínica, Psicoterapia Familiar y de Pareja',
                    'numero_registro': 'SENESCYT-9988',
                    'anios_experiencia': 7,
                    'telefono_contacto': '0987654321',
                    'modalidad': 'Híbrida',
                    'direccion_consultorio': 'Av. 10 de Agosto 450, Quito',
                    'motivo_rechazo': 'Certificado ilegible en el registro.',
                    'creado_en': '2026-12-18T14:00:00Z',
                  },
                  {
                    'id_usuario': 'prof-pend',
                    'id_profesional': 'p-pend',
                    'nombre': 'Elena',
                    'apellido': 'Paredes',
                    'correo': 'elena.paredes@correo.ec',
                    'aprobacion': aprobacionPend,
                    'cuenta_activa': activoPend,
                    'especialidad': 'Neuropsicología',
                    'motivo_rechazo': motivoPend,
                    'creado_en': '2026-12-19T16:00:00Z',
                  },
                ];
              case 'aprobar_profesional':
                final decision = parametros?['p_decision'] as String;
                aprobacionPend = decision;
                motivoPend = decision == 'rechazado'
                    ? (parametros?['p_motivo'] as String?)
                    : null;
                return null;
              case 'cambiar_estado_cuenta':
                activoPend = parametros?['p_activo'] as bool;
                return null;
              case 'obtener_historial_auditoria_profesional':
                return <Map<String, dynamic>>[
                  {
                    'id_auditoria': 'aud-1',
                    'id_administrador': 'adm-62',
                    'nombre_administrador': 'Sara Altamirano',
                    'accion': 'Rechazo registrado',
                    'entidad': 'Profesionales',
                    'id_objetivo': 'prof-rej',
                    'detalle': 'Motivo guardado',
                    'creado_en': '2026-12-18T15:00:00Z',
                  },
                ];
              case 'exportar_profesionales_csv':
                return 'ID Usuario;ID Profesional;Nombre;Apellido\n"prof-rej";"p-rej";"Diego";"Cueva"\n';
              default:
                return const <Map<String, dynamic>>[];
            }
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioAdministrador(
              perfilInicial: adminAutorizado,
              pestanaInicial: 2,
              servicioSesion: const _ServicioSesionDummy(),
              servicioAdministracion: servicio,
              servicioNotificaciones: crearNotifVacio(),
              // Sin plugins nativos: fuerza el respaldo con Guardar/Copiar.
              guardadorArchivo: ({
                required nombreArchivo,
                required bytes,
                required tipoMime,
                tituloDialogo,
              }) async => throw StateError('sin soporte nativo'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tarjeta de prof-rej muestra datos utiles, motivo_rechazo real y accesos directos
        final tarjetaRech = find.byKey(
          const Key('tarjetaProfesionalAdmin_prof-rej'),
        );
        expect(tarjetaRech, findsOneWidget);
        expect(
          find.descendant(of: tarjetaRech, matching: find.text('Diego Cueva')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tarjetaRech, matching: find.text('Rechazado')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: tarjetaRech,
            matching: find.text('diego.cueva@correo.ec'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tarjetaRech, matching: find.text('0987654321')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('motivoRechazoTarjeta_prof-rej')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonEditarTarjetaProf_prof-rej')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonHistorialTarjetaProf_prof-rej')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonAprobarTarjetaProf_prof-pend')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonRechazarTarjetaProf_prof-pend')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('motivoRechazoTarjeta_prof-pend')),
          findsNothing,
        );

        // Exportación CSV desde cabecera
        await tester.tap(
          find.byKey(const Key('botonExportarProfesionalesCsv')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('dialogoCsvProfesionalesAdmin')),
          findsOneWidget,
        );
        expect(llamadas, contains('exportar_profesionales_csv'));
        expect(
          find.byKey(const Key('botonGuardarCompartirCsvProfesionales')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonCopiarTextoCsvProfesionales')),
          findsOneWidget,
        );
        await tester.tap(find.text('Cerrar'));
        await tester.pumpAndSettle();

        // Abrir detalle de prof-rej: muestra motivo_rechazo real y especialidad sin ellipsis
        await tester.tap(
          find.byKey(const Key('botonVerDetalleProfesionalAdmin_prof-rej')),
        );
        await tester.pumpAndSettle();

        final hojaRech = find.byKey(
          const Key('hojaDetalleProfesionalAdmin_prof-rej'),
        );
        expect(
          find.byKey(const Key('motivoRechazoDetalle_prof-rej')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: hojaRech,
            matching: find.text('Certificado ilegible en el registro.'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: hojaRech, matching: find.text('0987654321')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: hojaRech,
            matching: find.text('18/12/2026 · 09:00'),
          ),
          findsOneWidget,
        );

        final textoEsp = tester.widget<Text>(
          find.descendant(
            of: hojaRech,
            matching: find.text(
              'Psicología Clínica, Psicoterapia Familiar y de Pareja',
            ),
          ),
        );
        expect(textoEsp.overflow, isNot(TextOverflow.ellipsis));

        // Abrir historial de cambios desde el detalle
        await tester.tap(
          find.byKey(const Key('botonAuditoriaProfesionalAdmin_prof-rej')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Rechazo registrado'), findsOneWidget);
        await tester.tap(find.text('Cerrar'));
        await tester.pumpAndSettle();

        // Cerrar detalle de prof-rej y abrir detalle de prof-pend
        await tester.tap(
          find.byKey(const Key('botonCerrarDetalleProfesionalAdmin')),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('botonVerDetalleProfesionalAdmin_prof-pend')),
        );
        await tester.pumpAndSettle();

        // No debe mostrar motivo_rechazo si no está rechazado
        expect(
          find.byKey(const Key('motivoRechazoDetalle_prof-pend')),
          findsNothing,
        );

        // Rechazar valida motivo >= 5 caracteres
        await tester.tap(find.byKey(const Key('botonRechazarProf_prof-pend')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, 'no');
        await tester.tap(find.text('Confirmar rechazo'));
        await tester.pumpAndSettle();
        expect(
          find.text('Indica un motivo de rechazo de al menos 5 caracteres.'),
          findsOneWidget,
        );
        await tester.enterText(
          find.byType(TextField).last,
          'Falta documento actualizado de respaldo.',
        );
        await tester.tap(find.text('Confirmar rechazo'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('motivoRechazoDetalle_prof-pend')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('hojaDetalleProfesionalAdmin_prof-pend')),
            matching: find.text('Falta documento actualizado de respaldo.'),
          ),
          findsOneWidget,
        );

        // Aprobar con confirmación previa limpia motivo_rechazo
        await tester.tap(find.byKey(const Key('botonAprobarProf_prof-pend')));
        await tester.pumpAndSettle();
        expect(find.text('Confirmar aprobación'), findsNWidgets(2));
        await tester.tap(
          find.byKey(const Key('botonConfirmarAprobacionProfAdmin')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('motivoRechazoDetalle_prof-pend')),
          findsNothing,
        );

        // Desactivar valida motivo y actualiza estado en el detalle
        await tester.tap(
          find.byKey(const Key('botonEstadoCuentaProf_prof-pend')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextField).last,
          'Suspensión temporal preventiva',
        );
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(ElevatedButton, 'Desactivar'),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const Key('hojaDetalleProfesionalAdmin_prof-pend')),
            matching: find.text('Deshabilitado'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('motivoEstadoProfesional_prof-pend')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'menu lateral administrador muestra las 9 opciones, badge de reportes y abre popover de notificaciones',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final valorPrevio =
            ServicioSoporteReportes.contadorPendientesAdmin.value;
        ServicioSoporteReportes.contadorPendientesAdmin.value = 3;
        addTearDown(() {
          ServicioSoporteReportes.contadorPendientesAdmin.value = valorPrevio;
        });

        final servicio = ServicioAdministracion(
          ejecutorRpc: (nombreFuncion, {parametros}) async {
            switch (nombreFuncion) {
              case 'listar_profesionales_pendientes':
                return const <Map<String, dynamic>>[];
              case 'resumen_administracion':
                return <String, dynamic>{
                  'usuarios_registrados': 2,
                  'profesionales_activos_aprobados': 1,
                  'profesionales_pendientes': 0,
                  'citas_pendientes': 0,
                  'citas_confirmadas': 0,
                  'citas_canceladas': 0,
                  'citas_rechazadas': 0,
                  'citas_finalizadas': 0,
                };
              default:
                return const <Map<String, dynamic>>[];
            }
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioAdministrador(
              perfilInicial: adminAutorizado,
              servicioSesion: const _ServicioSesionDummy(),
              servicioAdministracion: servicio,
              servicioNotificaciones: crearNotifVacio(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Notificaciones abre popover flotante superior derecho
        await tester.tap(find.byKey(const Key('botonNotificacionesAdmin')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('popoverNotificacionesSuperiorDerecho')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('barreraPopoverNotificaciones')));
        await tester.pumpAndSettle();

        // Abrir menu lateral y verificar las secciones combinadas + badge
        await tester.tap(find.byKey(const Key('botonMenuAdministrador')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('panelMenuDesplegableAdministrador')),
          findsOneWidget,
        );
        final scrollMenu = find.descendant(
          of: find.byKey(const Key('panelMenuDesplegableAdministrador')),
          matching: find.byType(Scrollable),
        );

        Future<void> verificarVisible(Key clave) async {
          await tester.scrollUntilVisible(
            find.byKey(clave),
            180,
            scrollable: scrollMenu,
          );
          expect(find.byKey(clave), findsOneWidget);
        }

        // Pie fijo del menu (Ajustes y Cerrar sesion siempre visibles)
        expect(find.byKey(const Key('menuAdmin_ajustes')), findsOneWidget);
        expect(find.byKey(const Key('menuAdmin_cerrarSesion')), findsOneWidget);

        // Mi cuenta
        expect(find.byKey(const Key('menuAdmin_perfilCuenta')), findsOneWidget);
        expect(find.byKey(const Key('menuAdmin_apariencia')), findsOneWidget);
        expect(find.byKey(const Key('menuAdmin_idioma')), findsOneWidget);
        expect(find.byKey(const Key('menuAdmin_cambiarClave')), findsOneWidget);

        // Administracion (incluyendo Reportes y soporte con badge)
        await verificarVisible(const Key('menuAdmin_reportesSoporte'));
        expect(find.byKey(const Key('badgeReportesMenuAdmin')), findsOneWidget);
        await verificarVisible(const Key('menuAdmin_profPendientes'));
        await verificarVisible(const Key('menuAdmin_especialidades'));
        await verificarVisible(const Key('menuAdmin_profDeshabilitados'));
        await verificarVisible(const Key('menuAdmin_correcciones'));

        // Sistema
        await verificarVisible(const Key('menuAdmin_notificaciones'));
        await verificarVisible(
          const Key('menuAdmin_preferenciasNotificaciones'),
        );
        await verificarVisible(const Key('menuAdmin_estados'));
        await verificarVisible(const Key('menuAdmin_registrosPrueba'));
        await verificarVisible(const Key('menuAdmin_apoyoCrisis'));

        // Volver arriba para abrir Perfil / cuenta del administrador
        await tester.scrollUntilVisible(
          find.byKey(const Key('menuAdmin_perfilCuenta')),
          -200,
          scrollable: scrollMenu,
        );
        await tester.tap(find.byKey(const Key('menuAdmin_perfilCuenta')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('dialogoCuentaAdministrador')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('botonCambiarClaveAdmin')), findsOneWidget);
        await tester.tap(find.text('Cerrar'));
        await tester.pumpAndSettle();

        // Abrir Gestion de estados
        await tester.tap(find.byKey(const Key('botonMenuAdministrador')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('menuAdmin_estados')),
          180,
          scrollable: find.descendant(
            of: find.byKey(const Key('panelMenuDesplegableAdministrador')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.tap(find.byKey(const Key('menuAdmin_estados')));
        await tester.pumpAndSettle();
        expect(find.text('Estados válidos del sistema'), findsOneWidget);
        await tester.tap(find.text('Entendido'));
        await tester.pumpAndSettle();

        // Ir a Especialidades desde el menu lateral
        await tester.tap(find.byKey(const Key('botonMenuAdministrador')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('menuAdmin_especialidades')),
          180,
          scrollable: find.descendant(
            of: find.byKey(const Key('panelMenuDesplegableAdministrador')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.tap(find.byKey(const Key('menuAdmin_especialidades')));
        await tester.pumpAndSettle();
        final barra = tester.widget<NavigationBar>(find.byType(NavigationBar));
        expect(barra.selectedIndex, 3);
      },
    );
  });

  group('Etapa 6.2 - Archivo .csv real de profesionales', () {
    test('nombre en hora de Ecuador y BOM UTF-8 con tildes y ñ intactas', () {
      // 2026-12-30 02:05 UTC equivale a 29/12/2026 21:05 en Ecuador (UTC-5).
      final archivo = ServicioAdministracion.construirArchivoProfesionalesCsv(
        csv: 'Nombre;Especialidad\n"Álvarez";"Psicología Niñez"\n',
        estado: 'aprobado',
        ahoraUtc: DateTime.utc(2026, 12, 30, 2, 5),
      );
      expect(
        archivo.nombreArchivo,
        'profesionales_psicobloom_aprobado_20261229_2105.csv',
      );
      expect(archivo.bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      final texto = utf8.decode(archivo.bytes.sublist(3));
      expect(texto, contains('Álvarez'));
      expect(texto, contains('Psicología Niñez'));
    });

    test('no duplica el BOM si el contenido ya lo trae', () {
      final archivo = ServicioAdministracion.construirArchivoProfesionalesCsv(
        csv: '\uFEFFa;b\n',
        ahoraUtc: DateTime.utc(2026, 1, 1, 12, 0),
      );
      expect(archivo.bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      expect(archivo.bytes.sublist(3, 5), [0x61, 0x3B]);
      expect(
        archivo.nombreArchivo,
        'profesionales_psicobloom_todos_20260101_0700.csv',
      );
    });

    testWidgets(
      'Exportar CSV entrega el archivo al guardador sin diálogo y muestra aviso flotante',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        String? nombreGuardado;
        List<int>? bytesGuardados;
        String? mimeGuardado;

        final servicio = ServicioAdministracion(
          ejecutorRpc: (nombreFuncion, {parametros}) async {
            switch (nombreFuncion) {
              case 'exportar_profesionales_csv':
                return 'Nombre;Especialidad\n"Álvarez";"Psicología"\n';
              default:
                return const <Map<String, dynamic>>[];
            }
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioAdministrador(
              perfilInicial: adminAutorizado,
              pestanaInicial: 2,
              servicioSesion: const _ServicioSesionDummy(),
              servicioAdministracion: servicio,
              servicioNotificaciones: crearNotifVacio(),
              guardadorArchivo:
                  ({
                    required nombreArchivo,
                    required bytes,
                    required tipoMime,
                    tituloDialogo,
                  }) async {
                    nombreGuardado = nombreArchivo;
                    bytesGuardados = bytes;
                    mimeGuardado = tipoMime;
                    return '/descargas/$nombreArchivo';
                  },
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('botonExportarProfesionalesCsv')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          nombreGuardado,
          matches(RegExp(r'^profesionales_psicobloom_todos_\d{8}_\d{4}\.csv$')),
        );
        expect(mimeGuardado, 'text/csv');
        expect(bytesGuardados!.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
        expect(utf8.decode(bytesGuardados!.sublist(3)), contains('Álvarez'));
        expect(
          find.byKey(const Key('dialogoCsvProfesionalesAdmin')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('avisoCsvProfesionalesGenerado')),
          findsOneWidget,
        );
        await tester.pumpAndSettle(const Duration(seconds: 6));
      },
    );
  });

  group('Etapa 6.2 - Regresion del modulo Profesional', () {
    testWidgets(
      'conserva 4 pestanas, iconos independientes de Mensajes y Notificaciones, y Ayuda y soporte en menu lateral',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioProfesional(
              perfilInicial: const PerfilUsuario(
                id: 'prof-62',
                nombre: 'Carlos',
                apellido: 'Pérez',
                correo: 'carlos@psicobloom.ec',
                rol: 'profesional',
                aprobacion: 'aprobado',
                cuentaActiva: true,
              ),
              servicioSesion: const _ServicioSesionDummy(),
              servicioCitas: ServicioCitasProfesional(
                lectorUsuarioActualId: () => 'prof-62',
                ejecutorRpc: (nombre, [parametros]) async =>
                    const <Map<String, dynamic>>[],
              ),
              servicioDisponibilidad: ServicioDisponibilidadProfesional(
                lectorUsuarioActualId: () => 'prof-62',
                ejecutorRpc: (nombre, [parametros]) async =>
                    const <Map<String, dynamic>>[],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('barraNavegacionProfesional')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('pestanaProfesional_inicio')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('pestanaProfesional_solicitudes')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('pestanaProfesional_agenda')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('pestanaProfesional_perfil')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonMensajesProfesional')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonNotificacionesProfesional')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('botonMenuProfesional')));
        await tester.pumpAndSettle();
        final itemAyudaSoporte = find.byKey(const Key('menuProf_ayudaSoporte'));
        await tester.scrollUntilVisible(
          itemAyudaSoporte,
          200,
          scrollable: find
              .descendant(
                of: find.byKey(const Key('panelMenuDesplegableProfesional')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        expect(itemAyudaSoporte, findsOneWidget);
      },
    );
  });
}
