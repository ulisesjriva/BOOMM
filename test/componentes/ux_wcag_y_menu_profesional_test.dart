import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boom/modelos/especialidad.dart';
import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/paciente/modelos/cita_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_mis_citas_paciente.dart';
import 'package:boom/modulos/profesional/controladores/controlador_citas_profesional.dart';
import 'package:boom/modulos/profesional/modelos/perfil_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_citas_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_disponibilidad_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_perfil_profesional.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_citas_profesional.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_inicio_profesional.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/repositorios/repositorio_especialidades.dart';

class _ServicioSesionDummy extends ServicioSesion {
  const _ServicioSesionDummy();
}

class _ServicioPerfilProfesionalStub extends ServicioPerfilProfesional {
  const _ServicioPerfilProfesionalStub(this.perfil);
  final PerfilProfesional perfil;

  @override
  Future<PerfilProfesional> obtenerPerfilPropio() async => perfil;
}

class _RepositorioEspecialidadesStub implements RepositorioEspecialidades {
  const _RepositorioEspecialidadesStub();

  @override
  Future<List<Especialidad>> obtenerCatalogoEspecialidades() async => const [
    Especialidad(
      id: 'esp-1',
      nombre: 'Psicología Clínica',
      descripcion: 'Atención clínica',
      activa: true,
    ),
  ];

  @override
  Future<void> guardarEspecialidadesProfesional(
    List<String> especialidadesIds,
  ) async {}
}

void main() {
  final fechaBaseUtc = DateTime.utc(2026, 12, 4, 14, 0);

  const perfilProfesionalPrueba = PerfilProfesional(
    id: 'prof-ux-1',
    nombre: 'Carlos',
    apellido: 'Pérez',
    correo: 'perezcarlos088@gmail.com',
    aprobacion: 'aprobado',
    cuentaActiva: true,
    especialidadTexto: 'Psicología Clínica',
    especialidadesIds: ['esp-1'],
    especialidadesNombres: ['Psicología Clínica'],
    numeroRegistro: '0601234567',
    aniosExperiencia: 6,
    telefonoContacto: '0991234567',
    descripcion: 'Psicoterapia cognitivo-conductual.',
    modalidad: 'Híbrida',
    direccionConsultorio: 'Av. Daniel León Borja, Riobamba',
  );

  ServicioCitasProfesional crearServicioCitasProf(
    List<Map<String, dynamic>> filas,
  ) {
    return ServicioCitasProfesional(
      lectorUsuarioActualId: () => 'usr-prof-1',
      proveedorAhoraUtc: () => fechaBaseUtc,
      ejecutorRpc: (nombre, [parametros]) async {
        if (nombre == 'listar_citas_profesional_propias') {
          return filas.map((f) => Map<String, dynamic>.from(f)).toList();
        }
        return const <Map<String, dynamic>>[];
      },
    );
  }

  ServicioDisponibilidadProfesional crearServicioDispVacio() {
    return ServicioDisponibilidadProfesional(
      lectorUsuarioActualId: () => 'usr-prof-1',
      proveedorAhoraUtc: () => fechaBaseUtc,
      ejecutorRpc: (nombre, [parametros]) async =>
          const <Map<String, dynamic>>[],
    );
  }

  group('WCAG 2.2 en tarjetas de citas (ambos roles)', () {
    testWidgets(
      'tarjetas de paciente tienen chip de estado con icono + etiqueta y botones >= 44 px',
      (tester) async {
        final servicioCitas = ServicioCitasPaciente(
          lectorUsuarioActualId: () => 'pac-1',
          proveedorAhoraUtc: () => fechaBaseUtc,
          ejecutorRpc: (nombre, [parametros]) async => [
            {
              'id_cita': 'cita-pac-1',
              'id_paciente': 'pac-1',
              'id_profesional': 'prof-1',
              'id_disponibilidad': 'disp-1',
              'nombre_profesional': 'Dra. Ana Silva',
              'especialidad_profesional': 'Psicología Clínica',
              'modalidad_profesional': 'Virtual',
              'direccion_consultorio': '',
              'fecha': '2026-12-10',
              'hora_inicio': '10:00:00',
              'hora_fin': '11:00:00',
              'estado': 'pendiente',
            },
          ],
        );
        final servicioAdelantos = ServicioAdelantosCitas(
          lectorUsuarioActualId: () => 'pac-1',
          ejecutorRpc: (nombre, {parametros}) async => [
            {
              'id_cita': 'cita-pac-1',
              'estado_adelanto': 'pendiente_adelanto',
              'moneda': 'USD',
              'precio_consulta': '30.00',
              'monto_adelanto': '10.00',
              'saldo_despues_adelanto': '20.00',
            },
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaMisCitasPaciente(
              servicioCitas: servicioCitas,
              servicioAdelantos: servicioAdelantos,
              seccionInicial: SeccionMisCitas.pendientes,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final chipEstado = find.byKey(const Key('chipEstadoCita_cita-pac-1'));
        expect(chipEstado, findsOneWidget);
        expect(
          find.descendant(of: chipEstado, matching: find.byType(Icon)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: chipEstado, matching: find.byType(Text)),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('botonVerMasDetalleCita_cita-pac-1')),
        );
        await tester.pumpAndSettle();

        final tamanoAdelanto = tester.getSize(
          find.byKey(const Key('botonVerAdelantoPaciente_cita-pac-1')),
        );
        final tamanoHistorial = tester.getSize(
          find.byKey(const Key('botonVerHistorialCita_cita-pac-1')),
        );
        final tamanoCancelar = tester.getSize(
          find.byKey(const Key('botonCancelarCita_cita-pac-1')),
        );

        expect(tamanoAdelanto.height, greaterThanOrEqualTo(44));
        expect(tamanoHistorial.height, greaterThanOrEqualTo(44));
        expect(tamanoCancelar.height, greaterThanOrEqualTo(44));
        expect(tamanoAdelanto.height, equals(tamanoHistorial.height));
        expect(tamanoHistorial.height, equals(tamanoCancelar.height));
      },
    );

    testWidgets(
      'tarjetas de profesional cumplen objetivo tactil >= 44-48 px e icono + etiqueta',
      (tester) async {
        final controlador = ControladorCitasProfesional(
          servicio: crearServicioCitasProf([
            {
              'id_cita': 'cita-prof-1',
              'id_paciente': 'pac-1',
              'id_profesional': 'prof-1',
              'id_disponibilidad': 'disp-1',
              'nombre_paciente': 'Lucía Morales',
              'correo_paciente': 'lucia@correo.ec',
              'fecha': '2026-12-10',
              'hora_inicio': '09:00',
              'hora_fin': '10:00',
              'modalidad': 'Presencial',
              'estado': 'pendiente',
            },
          ]),
        );
        addTearDown(controlador.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Scaffold(
              body: PantallaCitasProfesional(
                controlador: controlador,
                esVistaIntegrada: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final pestanaPend = find.byKey(
          const Key('filtroCitasProfesional_pendiente'),
        );
        expect(tester.getSize(pestanaPend).height, greaterThanOrEqualTo(44));
        expect(
          find.descendant(of: pestanaPend, matching: find.byType(Icon)),
          findsOneWidget,
        );

        final tamanoAceptar = tester.getSize(
          find.byKey(const Key('botonAceptarCita_cita-prof-1')),
        );
        final tamanoRechazar = tester.getSize(
          find.byKey(const Key('botonRechazarCita_cita-prof-1')),
        );
        final tamanoGestion = tester.getSize(
          find.byKey(const Key('gestionCancelacion_cita-prof-1')),
        );

        expect(tamanoAceptar.height, greaterThanOrEqualTo(48));
        expect(tamanoRechazar.height, greaterThanOrEqualTo(48));
        expect(tamanoGestion.height, greaterThanOrEqualTo(44));
      },
    );
  });

  group('Menu hamburguesa izquierdo, cabeceras integradas y Ajustes pantalla completa profesional', () {
    testWidgets(
      'muestra cabecera integrada sin AppBar ni engranaje en Perfil, Solicitudes y Agenda, y abre Ajustes en pantalla completa',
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
                id: 'usr-prof-1',
                nombre: 'Carlos',
                apellido: 'Pérez',
                correo: 'perezcarlos088@gmail.com',
                rol: 'profesional',
                aprobacion: 'aprobado',
                cuentaActiva: true,
              ),
              pestanaInicial: 3,
              servicioSesion: const _ServicioSesionDummy(),
              servicioCitas: crearServicioCitasProf(const []),
              servicioDisponibilidad: crearServicioDispVacio(),
              servicioPerfilProfesional: const _ServicioPerfilProfesionalStub(
                perfilProfesionalPrueba,
              ),
              repositorioEspecialidades: const _RepositorioEspecialidadesStub(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // No debe existir AppBar horizontal ni engranaje suelto en cabecera
        expect(find.byType(AppBar), findsNothing);
        expect(find.byKey(const Key('botonAjustesProfesional')), findsNothing);

        // En Perfil integrado: [Menu 3 rayas] Mi perfil ... [Guardar] [Campana]
        final xMenu = tester
            .getTopLeft(find.byKey(const Key('botonMenuProfesional')))
            .dx;
        final xGuardar = tester
            .getTopLeft(
              find.byKey(const Key('botonGuardarRapidoPerfilProfesional')),
            )
            .dx;
        final xCampana = tester
            .getTopLeft(find.byKey(const Key('botonNotificacionesProfesional')))
            .dx;
        expect(xMenu, lessThan(xGuardar));
        expect(xGuardar, lessThan(xCampana));

        // Objetivos tactiles >= 44 px en la cabecera integrada
        expect(
          tester.getSize(find.byKey(const Key('botonMenuProfesional'))).height,
          greaterThanOrEqualTo(44),
        );
        expect(
          tester
              .getSize(find.byKey(const Key('botonNotificacionesProfesional')))
              .height,
          greaterThanOrEqualTo(44),
        );

        // Perfil integrado limpio: solo datos personales/profesionales, sin barra de chips ni otras secciones
        expect(
          find.byKey(const Key('indicadorCompletitudPerfilProfesional')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('barraAtajosSeccionesPerfilProfesional')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('seccionPerfil_fotografia')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('seccionPerfil_datosProfesionales')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('tarjetaPreferenciasNotificacionesProfesional')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('seccionPerfil_avisosTelegram')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('seccionPerfil_especialidadesServicios')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('seccionPerfil_modalidadConsultorio')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('seccionPerfil_horariosArchivos')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('seccionPerfil_cobroAdelanto')),
          findsNothing,
        );

        // Abrir menu hamburguesa (3 rayas) en el lado izquierdo:
        // 7 accesos claros sin duplicados con la barra inferior ni con Ajustes
        await tester.tap(find.byKey(const Key('botonMenuProfesional')));
        await tester.pumpAndSettle();
        final panelMenu = find.byKey(
          const Key('panelMenuDesplegableProfesional'),
        );
        expect(panelMenu, findsOneWidget);
        expect(tester.getTopLeft(panelMenu).dx, equals(0.0));
        expect(find.byKey(const Key('menuProf_datos')), findsOneWidget);
        expect(find.byKey(const Key('menuProf_vistaPrevia')), findsOneWidget);
        expect(find.byKey(const Key('menuProf_apariencia')), findsOneWidget);
        expect(find.byKey(const Key('menuProf_idioma')), findsOneWidget);
        expect(find.byKey(const Key('menuProf_cambiarClave')), findsOneWidget);
        expect(
          find.byKey(const Key('menuProf_historialCitas')),
          findsOneWidget,
        );
        final listaMenuProf = find.descendant(
          of: panelMenu,
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('menuProf_apoyoCrisis')),
          120,
          scrollable: listaMenuProf,
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('menuProf_notificaciones')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('menuProf_apoyoCrisis')), findsOneWidget);
        expect(find.byKey(const Key('menuProf_ajustes')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('menuProf_ajustes')),
            matching: find.text('Ajustes'),
          ),
          findsOneWidget,
        );
        expect(find.textContaining('Ajustes ('), findsNothing);
        expect(find.byKey(const Key('menuProf_cerrarSesion')), findsOneWidget);

        // Regresa arriba del menu para verificar cero duplicados y abrir Apariencia
        await tester.scrollUntilVisible(
          find.byKey(const Key('menuProf_apariencia')),
          -120,
          scrollable: listaMenuProf,
        );
        await tester.pumpAndSettle();

        // Cero duplicados en el Drawer: consulta, barra inferior y legal ya no se repiten aqui
        expect(find.byKey(const Key('menuProf_especialidades')), findsNothing);
        expect(find.byKey(const Key('menuProf_consultorio')), findsNothing);
        expect(find.byKey(const Key('menuProf_cobro')), findsNothing);
        expect(find.byKey(const Key('menuProf_horarios')), findsNothing);
        expect(find.byKey(const Key('menuProf_telegram')), findsNothing);
        expect(find.byKey(const Key('menuProf_solicitudes')), findsNothing);
        expect(find.byKey(const Key('menuProf_agenda')), findsNothing);
        expect(
          find.byKey(const Key('menuProf_documentosLegales')),
          findsNothing,
        );

        // Desde Mi perfil y cuenta en el Drawer, abre Colores y tema visual (4 temas claros)
        await tester.tap(find.byKey(const Key('menuProf_apariencia')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('pantallaAparienciaPsicobloom')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('tarjetaSelectorApariencia')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('opcionTema_clasico')), findsOneWidget);
        expect(find.byKey(const Key('opcionTema_verdePastel')), findsOneWidget);
        expect(find.byKey(const Key('opcionTema_azulBlanco')), findsOneWidget);
        expect(
          find.byKey(const Key('opcionTema_blancoNaranja')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('opcionTema_oscuro')), findsNothing);

        // Regresa a Perfil, abre el menu y entra a Ajustes en pantalla completa
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonMenuProfesional')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('menuProf_ajustes')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('hojaAjustesProfesional')), findsOneWidget);
        expect(
          find.byKey(const Key('pantallaAjustesPsicobloom')),
          findsOneWidget,
        );
        expect(find.textContaining('América/Guayaquil'), findsOneWidget);
        expect(
          find.byKey(const Key('ajusteProf_especialidades')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('ajusteProf_consultorio')), findsOneWidget);
        expect(find.byKey(const Key('ajusteProf_cobro')), findsOneWidget);
        expect(find.byKey(const Key('ajusteProf_horarios')), findsOneWidget);

        // Cero duplicados en Ajustes del profesional
        expect(
          find.byKey(const Key('tarjetaSelectorApariencia')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('tarjetaSelectorAparienciaAjustes')),
          findsNothing,
        );
        expect(find.byKey(const Key('ajuste_miCuenta')), findsNothing);
        expect(find.byKey(const Key('ajuste_cambiarClave')), findsNothing);
        expect(find.byKey(const Key('ajuste_apoyoCrisis')), findsNothing);
        expect(find.byKey(const Key('ajuste_cerrarSesion')), findsNothing);
        expect(find.byKey(const Key('ajusteProf_agenda')), findsNothing);
        expect(find.byKey(const Key('ajusteProf_vistaPrevia')), findsNothing);

        // Abre Especialidades y servicios desde Ajustes del profesional
        await tester.tap(find.byKey(const Key('ajusteProf_especialidades')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(
            const Key('pantallaSeccionProfesional_especialidadesServicios'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('seccionPerfil_especialidadesServicios')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('seccionPerfil_datosProfesionales')),
          findsNothing,
        );

        // Volver desde la pantalla dedicada a Perfil
        await tester.tap(
          find.byKey(const Key('botonVolverSeccionProfesional')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('seccionPerfil_datosProfesionales')),
          findsOneWidget,
        );

        // Reabre Ajustes y desplaza hasta Avisos por Telegram + Informacion legal + Baja
        await tester.tap(find.byKey(const Key('botonMenuProfesional')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('menuProf_ajustes')));
        await tester.pumpAndSettle();

        final listaAjustes = find.descendant(
          of: find.byKey(const Key('pantallaAjustesPsicobloom')),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('ajuste_eliminarCuenta')),
          220,
          scrollable: listaAjustes.first,
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('ajuste_documentosLegales')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('ajuste_eliminarCuenta')), findsOneWidget);

        await tester.scrollUntilVisible(
          find.byKey(const Key('ajusteProf_telegram')),
          -220,
          scrollable: listaAjustes.first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('ajusteProf_telegram')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('pantallaSeccionProfesional_telegram')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('seccionPerfil_avisosTelegram')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('seccionPerfil_datosProfesionales')),
          findsNothing,
        );

        await tester.tap(
          find.byKey(const Key('botonVolverSeccionProfesional')),
        );
        await tester.pumpAndSettle();

        // Verifica pestanas Solicitudes y Agenda sin AppBar, con menu izquierdo y campana derecha
        await tester.tap(
          find.byKey(const Key('pestanaProfesional_solicitudes')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AppBar), findsNothing);
        expect(find.text('Solicitudes de citas'), findsOneWidget);
        expect(find.byKey(const Key('botonMenuProfesional')), findsOneWidget);
        expect(
          find.byKey(const Key('botonNotificacionesProfesional')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('pestanaProfesional_agenda')));
        await tester.pumpAndSettle();
        expect(find.byType(AppBar), findsNothing);
        expect(
          find.byKey(const Key('cabeceraIntegradaAgendaProfesional')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('botonMenuProfesional')), findsOneWidget);
        expect(
          find.byKey(const Key('botonNotificacionesProfesional')),
          findsOneWidget,
        );
      },
    );
  });
}
