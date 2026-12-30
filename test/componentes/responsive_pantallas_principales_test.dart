import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_inicio_administrador.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_mis_citas_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_perfil_paciente.dart';
import 'package:boom/modulos/profesional/servicios/servicio_citas_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_disponibilidad_profesional.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_inicio_profesional.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

class _ServicioSesionDummy extends ServicioSesion {
  const _ServicioSesionDummy();
}

void main() {
  Widget envolverEscala(Widget child, {double escala = 1.15}) {
    return MaterialApp(
      theme: TemaPsicobloom.obtenerTema(),
      builder: (context, widget) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(escala)),
        child: widget!,
      ),
      home: child,
    );
  }

  void configurarPantallaAngosta(WidgetTester tester) {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  ServicioNotificacionesSistema notifVacio() => ServicioNotificacionesSistema(
    ejecutorRpc: (nombre, {parametros}) async => const <Map<String, dynamic>>[],
  );

  group('Responsive 360x800 con escala de texto 1.15', () {
    testWidgets(
      'Administrador: Inicio (KPIs + Donut + Pendientes), Usuarios, Profesionales, Especialidades, Citas y Menu sin overflow',
      (tester) async {
        configurarPantallaAngosta(tester);

        final errores = <FlutterErrorDetails>[];
        final previoOnError = FlutterError.onError;
        FlutterError.onError = (detalles) => errores.add(detalles);
        addTearDown(() => FlutterError.onError = previoOnError);

        final servicioAdmin = ServicioAdministracion(
          ejecutorRpc: (nombreFuncion, {parametros}) async {
            switch (nombreFuncion) {
              case 'resumen_administracion':
                return <String, dynamic>{
                  'usuarios_registrados': 124,
                  'profesionales_activos_aprobados': 18,
                  'profesionales_pendientes': 3,
                  'citas_pendientes': 7,
                  'citas_confirmadas': 42,
                  'citas_canceladas': 5,
                  'citas_rechazadas': 2,
                  'citas_finalizadas': 19,
                  'actividad_reciente': [
                    {
                      'tipo': 'nuevo_profesional',
                      'titulo': 'Nuevo profesional registrado en la plataforma',
                      'detalle': 'Camila Fernanda Ruiz Paredes solicitó acceso',
                      'fecha': '2026-12-29T18:30:00Z',
                    },
                  ],
                };
              case 'listar_profesionales_pendientes':
                return <Map<String, dynamic>>[
                  {
                    'id': 'pend-1',
                    'id_profesional': 'prof-pend-1',
                    'nombre': 'Alejandro Sebastián',
                    'apellido': 'Villagómez Paredes',
                    'correo': 'alejandro.villagomez.psicologia@gmail.com',
                    'especialidad':
                        'Psicología Clínica y Psicoterapia Familiar Sistémica',
                    'numero_registro': 'SENESCYT-1029384756',
                    'creado_en': '2026-12-29T12:00:00Z',
                  },
                ];
              case 'listar_usuarios_administracion':
                return <Map<String, dynamic>>[
                  {
                    'id': 'usr-1',
                    'nombre': 'María José',
                    'apellido': 'Chimbolema Altamirano',
                    'correo': 'mariajose.chimbolema.altamirano@gmail.com',
                    'rol': 'paciente',
                    'cuenta_activa': true,
                    'aprobacion': 'no_aplica',
                    'motivo_estado_cuenta':
                        'Verificación administrativa completada.',
                    'creado_en': '2026-12-20T17:15:00Z',
                    'total_registros': 1,
                  },
                ];
              case 'listar_profesionales_administracion':
                return <Map<String, dynamic>>[
                  {
                    'id_usuario': 'prof-1',
                    'id_profesional': 'p-1',
                    'nombre': 'Gabriela Estefanía',
                    'apellido': 'Mendoza Salazar',
                    'correo': 'gabriela.mendoza.psicoterapia@gmail.com',
                    'aprobacion': 'rechazado',
                    'cuenta_activa': true,
                    'especialidad': 'Psicología Clínica, Neuropsicología y Terapia de Pareja',
                    'numero_registro': 'MSP-0604123456',
                    'anios_experiencia': 9,
                    'telefono_contacto': '0987654321',
                    'modalidad': 'Híbrida',
                    'direccion_consultorio': 'Av. Daniel León Borja y Lavalle, Edificio Salud, Riobamba',
                    'motivo_rechazo':
                        'El certificado adjunto se encuentra ilegible.',
                    'creado_en': '2026-12-18T14:00:00Z',
                  },
                ];
              case 'listar_especialidades_administracion':
                return <Map<String, dynamic>>[
                  {
                    'id': 'esp-1',
                    'nombre': 'Psicoterapia Cognitivo Conductual y Familiar',
                    'descripcion': 'Atención clínica enfocada en ansiedad, estrés y vínculos.',
                    'activa': true,
                  },
                ];
              case 'listar_citas_administracion':
                return <Map<String, dynamic>>[
                  {
                    'id_cita': 'cita-1',
                    'paciente_nombre': 'Juan Carlos Alvarado',
                    'profesional_nombre': 'Dra. Gabriela Mendoza',
                    'fecha': '2026-12-30',
                    'hora_inicio': '09:00',
                    'hora_fin': '09:45',
                    'estado': 'confirmada',
                    'total_registros': 1,
                  },
                ];
              default:
                return const <Map<String, dynamic>>[];
            }
          },
        );

        await tester.pumpWidget(
          envolverEscala(
            PantallaInicioAdministrador(
              perfilInicial: const PerfilUsuario(
                id: 'adm-resp',
                nombre: 'Administrador',
                apellido: 'PsicoBloom Ecuador',
                correo: 'administracion.psicobloom.soporte@gmail.com',
                rol: 'administrador',
                aprobacion: 'no_aplica',
                cuentaActiva: true,
              ),
              servicioSesion: const _ServicioSesionDummy(),
              servicioAdministracion: servicioAdmin,
              servicioNotificaciones: notifVacio(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Verificar que la cabecera conserva el título completo y no se desborda
        expect(find.text('Administración PsicoBloom'), findsOneWidget);
        expect(find.byKey(const Key('botonMantenimientoAdmin')), findsNothing);
        expect(
          find.byKey(const Key('botonCerrarSesionAdministrador')),
          findsNothing,
        );

        // Desplazar Inicio para asegurar layout de KPIs, Donut y Pendientes
        await tester.scrollUntilVisible(
          find.byKey(const Key('tarjetaDonutCitasAdmin')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        // Recorrer las otras 4 pestañas
        for (final clave in const [
          'navAdmin_usuarios',
          'navAdmin_profesionales',
          'navAdmin_especialidades',
          'navAdmin_citas',
        ]) {
          await tester.tap(find.byKey(Key(clave)));
          await tester.pumpAndSettle();
        }

        // Abrir Drawer lateral con correo largo
        await tester.tap(find.byKey(const Key('botonMenuAdministrador')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('panelMenuDesplegableAdministrador')),
          findsOneWidget,
        );

        FlutterError.onError = previoOnError;
        final overflows = errores
            .where((e) => e.exceptionAsString().contains('overflowed'))
            .toList();
        expect(
          overflows,
          isEmpty,
          reason: overflows.map((e) => e.exceptionAsString()).join('\n'),
        );
      },
    );

    testWidgets(
      'Paciente: Mi perfil y Mis citas (con contadores) no se truncan ni desbordan',
      (tester) async {
        configurarPantallaAngosta(tester);

        final errores = <FlutterErrorDetails>[];
        final previoOnError = FlutterError.onError;
        FlutterError.onError = (detalles) => errores.add(detalles);
        addTearDown(() => FlutterError.onError = previoOnError);

        await tester.pumpWidget(
          envolverEscala(
            PantallaPerfilPaciente(
              perfilInicial: const PerfilUsuario(
                id: 'pac-resp',
                nombre: 'María',
                apellido: 'Salazar',
                correo: 'maria.salazar.pacientes@gmail.com',
                rol: 'paciente',
                aprobacion: 'no_aplica',
                cuentaActiva: true,
              ),
              servicioSesion: const _ServicioSesionDummy(),
              servicioNotificaciones: notifVacio(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Mi perfil'), findsOneWidget);
        expect(
          find.byKey(const Key('botonGuardarRapidoPerfilPaciente')),
          findsOneWidget,
        );

        final servicioCitasPac = ServicioCitasPaciente(
          lectorUsuarioActualId: () => 'pac-resp',
          ejecutorRpc: (nombre, [parametros]) async => [
            {
              'id_cita': 'c-prox',
              'id_paciente': 'pac-resp',
              'id_profesional': 'p-1',
              'id_disponibilidad': 'd-1',
              'nombre_profesional': 'Dra. Ana Silva',
              'especialidad_profesional': 'Psicología Clínica',
              'modalidad_profesional': 'Virtual',
              'fecha': '2027-01-10',
              'hora_inicio': '09:00:00',
              'hora_fin': '09:45:00',
              'estado': 'confirmada',
            },
            {
              'id_cita': 'c-pend',
              'id_paciente': 'pac-resp',
              'id_profesional': 'p-1',
              'id_disponibilidad': 'd-2',
              'nombre_profesional': 'Dra. Ana Silva',
              'especialidad_profesional': 'Psicología Clínica',
              'modalidad_profesional': 'Presencial',
              'fecha': '2027-01-12',
              'hora_inicio': '10:00:00',
              'hora_fin': '10:45:00',
              'estado': 'pendiente',
            },
            {
              'id_cita': 'c-hist',
              'id_paciente': 'pac-resp',
              'id_profesional': 'p-1',
              'id_disponibilidad': 'd-3',
              'nombre_profesional': 'Dra. Ana Silva',
              'especialidad_profesional': 'Psicología Clínica',
              'modalidad_profesional': 'Híbrida',
              'fecha': '2026-12-01',
              'hora_inicio': '08:00:00',
              'hora_fin': '08:45:00',
              'estado': 'finalizada',
            },
          ],
        );

        await tester.pumpWidget(
          envolverEscala(
            PantallaMisCitasPaciente(
              servicioCitas: servicioCitasPac,
              servicioSesion: const _ServicioSesionDummy(),
              servicioNotificaciones: notifVacio(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final textoHistorial = tester.widget<Text>(
          find.descendant(
            of: find.byKey(const Key('pestanaCitasHistorial')),
            matching: find.text('Historial'),
          ),
        );
        expect(textoHistorial.overflow, isNot(TextOverflow.ellipsis));

        FlutterError.onError = previoOnError;
        final overflows = errores
            .where((e) => e.exceptionAsString().contains('overflowed'))
            .toList();
        expect(
          overflows,
          isEmpty,
          reason: overflows.map((e) => e.exceptionAsString()).join('\n'),
        );
      },
    );

    testWidgets('Profesional: Inicio y Perfil no desbordan en 360x800', (
      tester,
    ) async {
      configurarPantallaAngosta(tester);

      final errores = <FlutterErrorDetails>[];
      final previoOnError = FlutterError.onError;
      FlutterError.onError = (detalles) => errores.add(detalles);
      addTearDown(() => FlutterError.onError = previoOnError);

      await tester.pumpWidget(
        envolverEscala(
          PantallaInicioProfesional(
            perfilInicial: const PerfilUsuario(
              id: 'prof-resp',
              nombre: 'Carlos',
              apellido: 'Pérez',
              correo: 'carlos.perez.psicologia@gmail.com',
              rol: 'profesional',
              aprobacion: 'aprobado',
              cuentaActiva: true,
            ),
            servicioSesion: const _ServicioSesionDummy(),
            servicioCitas: ServicioCitasProfesional(
              lectorUsuarioActualId: () => 'prof-resp',
              ejecutorRpc: (nombre, [parametros]) async =>
                  const <Map<String, dynamic>>[],
            ),
            servicioDisponibilidad: ServicioDisponibilidadProfesional(
              lectorUsuarioActualId: () => 'prof-resp',
              ejecutorRpc: (nombre, [parametros]) async =>
                  const <Map<String, dynamic>>[],
            ),
            servicioNotificaciones: notifVacio(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('pestanaProfesional_perfil')));
      await tester.pumpAndSettle();

      FlutterError.onError = previoOnError;
      final overflows = errores
          .where((e) => e.exceptionAsString().contains('overflowed'))
          .toList();
      expect(
        overflows,
        isEmpty,
        reason: overflows.map((e) => e.exceptionAsString()).join('\n'),
      );
    });
  });
}
