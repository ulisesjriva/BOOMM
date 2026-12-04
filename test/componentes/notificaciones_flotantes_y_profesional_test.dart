import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/profesional/componentes/hoja_notificaciones_profesional.dart';
import 'package:boom/modulos/profesional/controladores/controlador_citas_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_citas_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_disponibilidad_profesional.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_citas_profesional.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_inicio_profesional.dart';
import 'package:boom/nucleo/componentes/notificacion_flotante_bloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

class _ServicioSesionDummy extends ServicioSesion {
  const _ServicioSesionDummy();
}

void main() {
  final fechaBaseUtc = DateTime.utc(2026, 12, 4, 14, 0);

  group('NotificacionFlotanteBloom (UX / W3C)', () {
    testWidgets(
      'aparece, desaparece automaticamente en pocos segundos y se descarta al deslizar a la derecha',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: ElevatedButton(
                    key: const Key('botonDispararNotificacion'),
                    onPressed: () {
                      NotificacionFlotanteBloom.mostrar(
                        context,
                        clave: const Key('avisoPruebaDeslizable'),
                        mensaje: 'Cita confirmada con Ana Torres.',
                        tipo: TipoNotificacionFlotante.exito,
                        duracion: const Duration(milliseconds: 1200),
                      );
                    },
                    child: const Text('Mostrar'),
                  ),
                ),
              ),
            ),
          ),
        );

        // 1. Dispara la notificacion y verifica auto-cierre breve
        await tester.tap(find.byKey(const Key('botonDispararNotificacion')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Cita confirmada con Ana Torres.'), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 1500));
        await tester.pumpAndSettle();
        expect(find.text('Cita confirmada con Ana Torres.'), findsNothing);

        // 2. Dispara nuevamente y descarta deslizando hacia la derecha
        await tester.tap(find.byKey(const Key('botonDispararNotificacion')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Cita confirmada con Ana Torres.'), findsOneWidget);

        await tester.fling(
          find.byKey(const Key('avisoPruebaDeslizable')),
          const Offset(400, 0),
          1200,
        );
        await tester.pumpAndSettle();
        expect(find.text('Cita confirmada con Ana Torres.'), findsNothing);
      },
    );
  });

  group('Centro real de notificaciones del profesional y avisos de citas', () {
    ServicioCitasProfesional crearServicioCitasFalso(
      List<Map<String, dynamic>> filas,
    ) {
      return ServicioCitasProfesional(
        lectorUsuarioActualId: () => 'usr-prof-1',
        proveedorAhoraUtc: () => fechaBaseUtc,
        ejecutorRpc:
            (String nombreFuncion, [Map<String, dynamic>? parametros]) async {
              switch (nombreFuncion) {
                case 'listar_citas_profesional_propias':
                  return filas
                      .map((f) => Map<String, dynamic>.from(f))
                      .toList();
                case 'responder_solicitud_cita_profesional':
                  final id = parametros?['p_id_cita']?.toString();
                  final decision = parametros?['p_decision']?.toString();
                  final fila = filas.firstWhere((f) => f['id_cita'] == id);
                  fila['estado'] = decision ?? 'confirmada';
                  return <Map<String, dynamic>>[
                    Map<String, dynamic>.from(fila),
                  ];
                default:
                  return const <Map<String, dynamic>>[];
              }
            },
      );
    }

    ServicioDisponibilidadProfesional crearServicioDispVacio() {
      return ServicioDisponibilidadProfesional(
        lectorUsuarioActualId: () => 'usr-prof-1',
        proveedorAhoraUtc: () => fechaBaseUtc,
        ejecutorRpc: (
          String nombreFuncion, [
          Map<String, dynamic>? parametros,
        ]) async => const <Map<String, dynamic>>[],
      );
    }

    testWidgets(
      'la campana profesional muestra badge real, abre la hoja, navega a Solicitudes y marca leidas',
      (tester) async {
        final filas = <Map<String, dynamic>>[
          <String, dynamic>{
            'id_cita': 'cita-pend-1',
            'id_paciente': 'pac-1',
            'id_profesional': 'prof-1',
            'id_disponibilidad': 'disp-1',
            'nombre_paciente': 'María López',
            'correo_paciente': 'maria@correo.ec',
            'fecha': '2026-12-08',
            'hora_inicio': '10:00',
            'hora_fin': '11:00',
            'modalidad': 'Presencial',
            'estado': 'pendiente',
          },
          <String, dynamic>{
            'id_cita': 'cita-conf-1',
            'id_paciente': 'pac-2',
            'id_profesional': 'prof-1',
            'id_disponibilidad': 'disp-2',
            'nombre_paciente': 'Luis Paredes',
            'correo_paciente': 'luis@correo.ec',
            'fecha': '2026-12-09',
            'hora_inicio': '15:00',
            'hora_fin': '16:00',
            'modalidad': 'Virtual',
            'estado': 'confirmada',
          },
        ];

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioProfesional(
              perfilInicial: const PerfilUsuario(
                id: 'usr-prof-1',
                nombre: 'Carlos',
                apellido: 'Mendoza',
                correo: 'carlos@psicobloom.ec',
                rol: 'profesional',
                aprobacion: 'aprobado',
                cuentaActiva: true,
              ),
              servicioSesion: const _ServicioSesionDummy(),
              servicioCitas: crearServicioCitasFalso(filas),
              servicioDisponibilidad: crearServicioDispVacio(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('badgeNotificacionesProfesional')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('botonNotificacionesProfesional')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('hojaNotificacionesProfesional')),
          findsOneWidget,
        );
        expect(find.text('Nueva solicitud de María López'), findsOneWidget);
        expect(find.text('Cita confirmada con Luis Paredes'), findsOneWidget);

        // Tocar la notificacion de solicitud pendiente navega a Solicitudes
        await tester.tap(
          find.byKey(
            const Key('itemNotificacionProfesional_pendiente_cita-pend-1'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Solicitudes de citas'), findsOneWidget);

        // Volver a abrir y marcar todas como leidas quita el badge y muestra aviso flotante
        await tester.tap(
          find.byKey(const Key('botonNotificacionesProfesional')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('botonMarcarNotificacionesLeidas')),
        );
        await tester.pump();
        expect(
          find.text('Todas las notificaciones fueron marcadas como leídas.'),
          findsOneWidget,
        );
        await tester.pumpAndSettle(const Duration(seconds: 4));
        expect(
          find.byKey(const Key('badgeNotificacionesProfesional')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'confirmar y rechazar citas en Solicitudes muestran notificacion flotante breve',
      (tester) async {
        final filas = <Map<String, dynamic>>[
          <String, dynamic>{
            'id_cita': 'cita-ok-1',
            'id_paciente': 'pac-1',
            'id_profesional': 'prof-1',
            'id_disponibilidad': 'disp-1',
            'nombre_paciente': 'Camila Ruiz',
            'correo_paciente': 'camila@correo.ec',
            'fecha': '2026-12-10',
            'hora_inicio': '09:00',
            'hora_fin': '10:00',
            'modalidad': 'Presencial',
            'estado': 'pendiente',
          },
          <String, dynamic>{
            'id_cita': 'cita-rej-2',
            'id_paciente': 'pac-2',
            'id_profesional': 'prof-1',
            'id_disponibilidad': 'disp-2',
            'nombre_paciente': 'Diego Vera',
            'correo_paciente': 'diego@correo.ec',
            'fecha': '2026-12-11',
            'hora_inicio': '11:00',
            'hora_fin': '12:00',
            'modalidad': 'Virtual',
            'estado': 'pendiente',
          },
        ];

        final controlador = ControladorCitasProfesional(
          servicio: crearServicioCitasFalso(filas),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaCitasProfesional(controlador: controlador),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Confirmar primera cita
        await tester.tap(find.byKey(const Key('botonAceptarCita_cita-ok-1')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonConfirmarAceptacionCita')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(
          find.byKey(const Key('avisoCitaConfirmadaProfesional')),
          findsOneWidget,
        );
        expect(find.text('Cita confirmada con Camila Ruiz.'), findsOneWidget);
        await tester.pumpAndSettle(const Duration(seconds: 4));

        // 2. Rechazar segunda cita
        await tester.tap(find.byKey(const Key('botonRechazarCita_cita-rej-2')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonConfirmarRechazoCita')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(
          find.byKey(const Key('avisoCitaRechazadaProfesional')),
          findsOneWidget,
        );
        expect(find.text('Solicitud de Diego Vera rechazada.'), findsOneWidget);
        await tester.pumpAndSettle(const Duration(seconds: 4));
      },
    );

    test('construirNotificacionesProfesional genera aviso de cuenta cuando esta en revision', () {
      final lista = construirNotificacionesProfesional(
        citas: const [],
        horarios: const [],
        aprobacion: 'pendiente',
        ahoraEnEcuador: DateTime(2026, 12, 4, 9, 0),
        ahoraUtc: fechaBaseUtc,
      );
      expect(lista, hasLength(1));
      expect(lista.first.tipo, TipoNotificacionProfesional.estadoCuenta);
      expect(lista.first.destino, DestinoNotificacionProfesional.perfil);
    });
  });
}
