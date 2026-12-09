import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/autenticacion/vistas/navegador_roles.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_citas_profesional.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_disponibilidad_profesional.dart';
import 'package:boom/nucleo/componentes/hoja_notificaciones_sistema.dart';
import 'package:boom/nucleo/componentes/tarjeta_preferencias_notificaciones.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_push.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

class _ServicioSesionDummy extends ServicioSesion {
  const _ServicioSesionDummy();
}

void main() {
  group('Modelos de notificaciones push del sistema', () {
    test(
      'DestinoNotificacionPush.desdeMapa normaliza rutas y tipos por rol',
      () {
        final destinoPac = DestinoNotificacionPush.desdeMapa({
          'tipo_evento': 'cita_confirmada',
          'ruta': 'detalle_cita_paciente',
          'id_cita': 'cita-1',
          'mostrar_qr': 'true',
          'fecha': '2026-12-10',
        });
        expect(destinoPac.ruta, 'detalle_cita_paciente');
        expect(destinoPac.idCita, 'cita-1');
        expect(destinoPac.mostrarQr, isTrue);
        expect(destinoPac.fechaIso, '2026-12-10');

        final destinoProfInferido = DestinoNotificacionPush.desdeMapa({
          'tipo_evento': 'nueva_solicitud_cita',
          'id_cita': 'cita-2',
        });
        expect(destinoProfInferido.ruta, 'solicitudes_profesional');

        final destinoAdmin = DestinoNotificacionPush.desdeMapa({
          'tipo_evento': 'nuevo_profesional_pendiente',
          'ruta': 'admin_profesionales',
          'id_profesional': 'prof-10',
        });
        expect(destinoAdmin.ruta, 'admin_profesionales');
        expect(destinoAdmin.idProfesional, 'prof-10');
      },
    );

    test('NotificacionSistema.desdeMapa interpreta datos_json, estado leida y fecha', () {
      final item = NotificacionSistema.desdeMapa({
        'id_evento': 'ev-100',
        'tipo_evento': 'cita_rechazada',
        'titulo': 'Solicitud no aprobada',
        'cuerpo': 'Puedes elegir otro horario.',
        'datos_json': {
          'ruta': 'mis_citas_paciente',
          'filtro': 'rechazadas',
          'id_cita': 'cita-99',
        },
        'es_critico': false,
        'leida': false,
        'creado_en': '2026-12-09T14:00:00Z',
      });

      expect(item.idEvento, 'ev-100');
      expect(item.leida, isFalse);
      expect(item.creadoEn, isNotNull);
      expect(item.destino.ruta, 'mis_citas_paciente');
      expect(item.destino.filtro, 'rechazadas');
    });
  });

  group('ServicioNotificacionesSistema y ServicioNotificacionesPush', () {
    test('invoca exactamente las RPC esperadas para tokens, preferencias e historial', () async {
      final llamadas = <Map<String, dynamic>>[];
      final servicio = ServicioNotificacionesSistema(
        ejecutorRpc: (nombreFuncion, {parametros}) async {
          llamadas.add(<String, dynamic>{
            'fn': nombreFuncion,
            'params': parametros,
          });
          switch (nombreFuncion) {
            case 'obtener_preferencias_notificaciones_propias':
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'push_habilitado': true,
                  'recordatorios_habilitados': false,
                  'resumen_diario_habilitado': true,
                },
              ];
            case 'listar_notificaciones_propias':
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_evento': 'ev-1',
                  'tipo_evento': 'cita_confirmada',
                  'titulo': 'Cita confirmada',
                  'cuerpo': 'Tu cita fue confirmada.',
                  'datos_json': <String, dynamic>{
                    'ruta': 'detalle_cita_paciente',
                  },
                  'es_critico': false,
                  'leida': false,
                },
              ];
            default:
              return null;
          }
        },
      );

      await servicio.registrarTokenFcm(
        'token_fcm_valido_1234567890123456',
        plataforma: 'android',
      );
      final prefs = await servicio.obtenerPreferencias();
      await servicio.guardarPreferencias(
        prefs.copiarCon(recordatoriosHabilitados: true),
      );
      final lista = await servicio.listarNotificaciones(limite: 15);
      await servicio.marcarLeida('ev-1');
      await servicio.marcarTodasLeidas();
      await servicio.eliminarTokenFcm('token_fcm_valido_1234567890123456');

      expect(prefs.recordatoriosHabilitados, isFalse);
      expect(lista, hasLength(1));
      expect(llamadas.map((c) => c['fn']).toList(), [
        'registrar_token_fcm_propio',
        'obtener_preferencias_notificaciones_propias',
        'guardar_preferencias_notificaciones_propias',
        'listar_notificaciones_propias',
        'marcar_notificacion_leida_propia',
        'marcar_todas_notificaciones_leidas_propias',
        'eliminar_token_fcm_propio',
      ]);
    });

    test('ServicioNotificacionesPush registra token al sincronizar y lo elimina al cerrar sesion', () async {
      final acciones = <String>[];
      final servicioSistema = ServicioNotificacionesSistema(
        ejecutorRpc: (nombreFuncion, {parametros}) async {
          acciones.add('$nombreFuncion:${parametros?['p_token_fcm']}');
          return null;
        },
      );

      final push = ServicioNotificacionesPush(
        servicioSistema: servicioSistema,
        verificadorPlataformaMovil: () => true,
        solicitantePermiso: () async => true,
        lectorToken: () async => 'token_dispositivo_android_987654321',
      );

      await push.sincronizarTokenSesionActiva();
      await push.desvincularTokenAlCerrarSesion();

      expect(acciones, [
        'registrar_token_fcm_propio:token_dispositivo_android_987654321',
        'eliminar_token_fcm_propio:token_dispositivo_android_987654321',
      ]);
    });
  });

  group('Preferencias y centro de notificaciones en interfaz', () {
    testWidgets(
      'TarjetaPreferenciasNotificaciones adapta los interruptores por rol y guarda en RPC',
      (tester) async {
        var guardados = 0;
        final servicio = ServicioNotificacionesSistema(
          ejecutorRpc: (nombreFuncion, {parametros}) async {
            if (nombreFuncion ==
                'obtener_preferencias_notificaciones_propias') {
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'push_habilitado': true,
                  'recordatorios_habilitados': true,
                  'resumen_diario_habilitado': true,
                },
              ];
            }
            if (nombreFuncion ==
                'guardar_preferencias_notificaciones_propias') {
              guardados++;
            }
            return null;
          },
        );

        // 1. Rol Paciente: muestra recordatorios y NO resumen diario
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Scaffold(
              body: TarjetaPreferenciasNotificaciones(
                rol: 'paciente',
                servicio: servicio,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('switchNotificacionesPush')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('switchRecordatoriosCitas')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('switchResumenDiarioAdmin')), findsNothing);

        await tester.tap(find.byKey(const Key('switchRecordatoriosCitas')));
        await tester.pump();
        expect(guardados, 1);
        expect(
          find.text('Preferencias de notificaciones guardadas.'),
          findsOneWidget,
        );
        await tester.pumpAndSettle(const Duration(seconds: 4));

        // 2. Rol Administrador: muestra resumen diario y NO recordatorios
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Scaffold(
              body: TarjetaPreferenciasNotificaciones(
                rol: 'administrador',
                servicio: servicio,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('switchNotificacionesPush')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('switchResumenDiarioAdmin')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('switchRecordatoriosCitas')), findsNothing);
      },
    );

    testWidgets(
      'HojaNotificacionesSistema lista avisos, marca todas como leidas y navega al tocar',
      (tester) async {
        var marcoTodas = false;
        NotificacionSistema? seleccionada;

        final servicio = ServicioNotificacionesSistema(
          ejecutorRpc: (nombreFuncion, {parametros}) async {
            if (nombreFuncion == 'listar_notificaciones_propias') {
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_evento': 'ev-admin-1',
                  'tipo_evento': 'nuevo_profesional_pendiente',
                  'titulo': 'Nuevo profesional por revisar',
                  'cuerpo': 'Laura Gómez espera aprobación.',
                  'datos_json': <String, dynamic>{
                    'ruta': 'admin_profesionales',
                  },
                  'es_critico': false,
                  'leida': false,
                },
              ];
            }
            if (nombreFuncion == 'marcar_todas_notificaciones_leidas_propias') {
              marcoTodas = true;
            }
            return null;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: ElevatedButton(
                    key: const Key('abrirHojaPrueba'),
                    onPressed: () {
                      showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => HojaNotificacionesSistema(
                          servicio: servicio,
                          alSeleccionarNotificacion: (item) {
                            seleccionada = item;
                          },
                        ),
                      );
                    },
                    child: const Text('Abrir'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('abrirHojaPrueba')));
        await tester.pumpAndSettle();

        expect(find.text('Nuevo profesional por revisar'), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('botonMarcarTodasNotificacionesSistemaLeidas')),
        );
        await tester.pump();
        expect(marcoTodas, isTrue);
        await tester.pumpAndSettle(const Duration(seconds: 4));

        await tester.tap(
          find.byKey(const Key('itemNotificacionSistema_ev-admin-1')),
        );
        await tester.pumpAndSettle();

        expect(seleccionada, isNotNull);
        expect(seleccionada!.destino.ruta, 'admin_profesionales');
      },
    );
  });

  group('Navegacion directa (deep linking) por rol desde NavegadorRoles', () {
    testWidgets(
      'profesional abre Agenda en ruta agenda_profesional y Solicitudes en solicitudes_profesional',
      (tester) async {
        const perfilProf = PerfilUsuario(
          id: 'usr-prof-1',
          nombre: 'Carlos',
          apellido: 'Pérez',
          correo: 'carlos@psicobloom.ec',
          rol: 'profesional',
          aprobacion: 'aprobado',
          cuentaActiva: true,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: NavegadorRoles.construirDestinoPorPerfil(
              perfilProf,
              servicioSesion: const _ServicioSesionDummy(),
              destinoNotificacionInicial: const DestinoNotificacionPush(
                ruta: 'agenda_profesional',
                fechaIso: '2026-12-10',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(PantallaDisponibilidadProfesional), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: KeyedSubtree(
              key: const Key('subarbolSolicitudesProf'),
              child: NavegadorRoles.construirDestinoPorPerfil(
                perfilProf,
                servicioSesion: const _ServicioSesionDummy(),
                destinoNotificacionInicial: const DestinoNotificacionPush(
                  ruta: 'solicitudes_profesional',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(PantallaCitasProfesional), findsOneWidget);
      },
    );

    testWidgets(
      'administrador abre Profesionales cuando la notificacion indica admin_profesionales',
      (tester) async {
        const perfilAdmin = PerfilUsuario(
          id: 'usr-admin-1',
          nombre: 'Admin',
          apellido: 'Bloom',
          correo: 'admin@psicobloom.ec',
          rol: 'administrador',
          aprobacion: 'no_aplica',
          cuentaActiva: true,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: NavegadorRoles.construirDestinoPorPerfil(
              perfilAdmin,
              servicioSesion: const _ServicioSesionDummy(),
              destinoNotificacionInicial: const DestinoNotificacionPush(
                ruta: 'admin_profesionales',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final barra = tester.widget<NavigationBar>(find.byType(NavigationBar));
        expect(barra.selectedIndex, 2);
      },
    );
  });
}
