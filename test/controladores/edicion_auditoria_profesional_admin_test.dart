import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/controladores/controlador_administracion.dart';
import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_inicio_administrador.dart';
import 'package:boom/modulos/administrador/vistas/selector_ubicacion_mapa.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_mis_citas_paciente.dart';
import 'package:boom/modulos/profesional/controladores/controlador_citas_profesional.dart';
import 'package:boom/modulos/profesional/modelos/cita_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_citas_profesional.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_citas_profesional.dart';
import 'package:boom/nucleo/componentes/ilustracion_adaptativa_bloom.dart';
import 'package:boom/nucleo/servicios/servicio_geoapify.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

class _ServicioSesionPrueba extends ServicioSesion {
  const _ServicioSesionPrueba();
}

class _ServicioGeoapifySimulado extends ServicioGeoapify {
  const _ServicioGeoapifySimulado();

  @override
  Future<List<DireccionGeoapify>> buscarDireccion(String texto) async {
    return const <DireccionGeoapify>[
      DireccionGeoapify(
        direccion: 'Av. Daniel León Borja y Lavalle, Riobamba',
        latitud: -1.6705,
        longitud: -78.6481,
      ),
    ];
  }
}

void main() {
  group('Modelos y controlador de edicion/auditoria admin', () {
    test('EntradaAuditoriaProfesional.desdeMapa y ProfesionalAdministracion.copyWith conservan datos y motivoEstadoCuenta', () {
      final entrada = EntradaAuditoriaProfesional.desdeMapa({
        'id_auditoria': 'aud-1',
        'id_administrador': 'adm-1',
        'nombre_administrador': 'Carlos Admin',
        'accion': 'Edición completa de profesional',
        'entidad': 'Profesionales',
        'id_objetivo': 'usr-prof-1',
        'detalle': 'Se actualizó modalidad y especialidad',
        'creado_en': '2026-12-10T10:30:00Z',
      });

      expect(entrada.idAuditoria, 'aud-1');
      expect(entrada.nombreAdministrador, 'Carlos Admin');
      expect(entrada.accion, 'Edición completa de profesional');

      const original = ProfesionalAdministracion(
        idUsuario: 'usr-prof-1',
        idProfesional: 'prof-1',
        nombre: 'Ana',
        apellido: 'Torres',
        correo: 'ana@psicobloom.ec',
        aprobacion: 'aprobado',
        cuentaActiva: false,
        especialidad: 'Psicología Clínica',
        modalidad: 'Presencial',
        motivoEstadoCuenta: 'Suspensión temporal preventiva',
      );

      final actualizado = original.copyWith(
        modalidad: 'Híbrida',
        direccionConsultorio: 'Av. Unidad Nacional 120',
      );

      expect(actualizado.modalidad, 'Híbrida');
      expect(actualizado.direccionConsultorio, 'Av. Unidad Nacional 120');
      expect(actualizado.motivoEstadoCuenta, 'Suspensión temporal preventiva');
    });

    test('ControladorAdministracion edita profesional, actualiza ubicacion y consulta auditoria', () async {
      final llamadasRpc = <String>[];
      final controlador = ControladorAdministracion(
        servicio: ServicioAdministracion(
          ejecutorRpc: (nombreFuncion, {parametros}) async {
            llamadasRpc.add(nombreFuncion);
            switch (nombreFuncion) {
              case 'listar_profesionales_administracion':
                return <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id_usuario': 'usr-prof-1',
                    'id_profesional': 'prof-1',
                    'nombre': 'Ana',
                    'apellido': 'Torres',
                    'correo': 'ana@psicobloom.ec',
                    'aprobacion': 'aprobado',
                    'cuenta_activa': true,
                    'especialidad': 'Psicología Clínica',
                    'modalidad': 'Presencial',
                    'motivo_estado_cuenta': 'Verificada',
                  },
                ];
              case 'obtener_historial_auditoria_profesional':
                return <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id_auditoria': 'aud-99',
                    'id_administrador': 'usr-admin-1',
                    'nombre_administrador': 'Admin Bloom',
                    'accion': 'Actualización de ubicación de profesional',
                    'entidad': 'Profesionales',
                    'id_objetivo': 'usr-prof-1',
                    'detalle': 'Se actualizó dirección/coordenadas',
                    'creado_en': '2026-12-10T11:00:00Z',
                  },
                ];
              default:
                return null;
            }
          },
        ),
      );

      await controlador.cargarProfesionales();
      final okEdicion = await controlador.editarProfesionalCompleto(
        usuarioId: 'usr-prof-1',
        nombre: 'Ana María',
        modalidad: 'Virtual',
      );
      expect(okEdicion, isTrue);
      expect(controlador.profesionales.first.nombre, 'Ana María');
      expect(controlador.profesionales.first.modalidad, 'Virtual');
      expect(controlador.profesionales.first.motivoEstadoCuenta, 'Verificada');

      final okUbicacion = await controlador.actualizarUbicacionProfesional(
        usuarioId: 'usr-prof-1',
        direccionConsultorio: 'Av. 11 de Noviembre',
        latitud: -1.6635,
        longitud: -78.6542,
      );
      expect(okUbicacion, isTrue);
      expect(
        controlador.profesionales.first.direccionConsultorio,
        'Av. 11 de Noviembre',
      );

      final historial = await controlador.obtenerHistorialAuditoriaProfesional(
        usuarioId: 'usr-prof-1',
      );
      expect(historial, hasLength(1));
      expect(historial.first.idAuditoria, 'aud-99');
      expect(llamadasRpc, [
        'listar_profesionales_administracion',
        'editar_profesional_completo_administracion',
        'actualizar_ubicacion_profesional_administracion',
        'obtener_historial_auditoria_profesional',
      ]);
    });
  });

  group('Integracion UI Administrador y SelectorUbicacionMapa', () {
    testWidgets(
      'SelectorUbicacionMapa consulta ServicioGeoapify, selecciona sugerencia y devuelve ResultadoUbicacion',
      (tester) async {
        ResultadoUbicacion? resultado;

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  key: const Key('abrirSelectorPrueba'),
                  onPressed: () async {
                    resultado = await SelectorUbicacionMapa.mostrar(
                      context,
                      servicioGeoapify: const _ServicioGeoapifySimulado(),
                    );
                  },
                  child: const Text('Abrir'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('abrirSelectorPrueba')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('campoBuscarDireccionAdmin')),
          'Daniel León Borja',
        );
        await tester.tap(find.byKey(const Key('botonBuscarDireccionAdmin')));
        await tester.pumpAndSettle();

        expect(
          find.text('Av. Daniel León Borja y Lavalle, Riobamba'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('sugerenciaDireccionAdmin_0')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('botonConfirmarUbicacionAdmin')));
        await tester.pumpAndSettle();

        expect(resultado, isNotNull);
        expect(resultado!.coordenadas.latitude, closeTo(-1.6705, 0.0001));
        expect(resultado!.coordenadas.longitude, closeTo(-78.6481, 0.0001));
        expect(
          resultado!.direccion,
          'Av. Daniel León Borja y Lavalle, Riobamba',
        );
      },
    );

    testWidgets(
      'PantallaInicioAdministrador conserva las 5 pestanas (incluida Citas) y expone Editar, Vista previa y Auditoria en Profesionales',
      (tester) async {
        final servicioAdmin = ServicioAdministracion(
          ejecutorRpc: (nombreFuncion, {parametros}) async {
            switch (nombreFuncion) {
              case 'listar_profesionales_pendientes':
                return const <Map<String, dynamic>>[];
              case 'resumen_administracion':
                return <String, dynamic>{
                  'usuarios_registrados': 4,
                  'profesionales_activos_aprobados': 1,
                  'profesionales_pendientes': 0,
                  'citas_pendientes': 0,
                  'citas_confirmadas': 0,
                  'citas_canceladas': 0,
                  'citas_rechazadas': 0,
                  'citas_finalizadas': 0,
                };
              case 'listar_profesionales_administracion':
                return <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id_usuario': 'usr-prof-1',
                    'id_profesional': 'prof-1',
                    'nombre': 'Ana',
                    'apellido': 'Torres',
                    'correo': 'ana@psicobloom.ec',
                    'aprobacion': 'aprobado',
                    'cuenta_activa': true,
                    'especialidad': 'Psicología Clínica',
                    'modalidad': 'Presencial',
                  },
                ];
              default:
                return const <Map<String, dynamic>>[];
            }
          },
        );

        final servicioNotif = ServicioNotificacionesSistema(
          ejecutorRpc: (nombreFuncion, {parametros}) async =>
              const <Map<String, dynamic>>[],
        );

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
            home: PantallaInicioAdministrador(
              perfilInicial: perfilAdmin,
              pestanaInicial: 2,
              servicioSesion: const _ServicioSesionPrueba(),
              servicioAdministracion: servicioAdmin,
              servicioNotificaciones: servicioNotif,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final barra = tester.widget<NavigationBar>(find.byType(NavigationBar));
        expect(barra.destinations, hasLength(5));
        expect(find.text('Citas'), findsOneWidget);

        final botonDetalle = find.byKey(
          const Key('botonVerDetalleProfesionalAdmin_usr-prof-1'),
        );
        await tester.ensureVisible(botonDetalle);
        await tester.pumpAndSettle();
        expect(botonDetalle, findsOneWidget);
        await tester.tap(botonDetalle);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('botonEditarProfesionalAdmin_usr-prof-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonVistaPreviaProfesionalAdmin_usr-prof-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonAuditoriaProfesionalAdmin_usr-prof-1')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('hojaDetalleProfesionalAdmin_usr-prof-1')),
            matching: find.text('Incompleto'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'PantallaMisCitasPaciente omite el boton de refresco redundante y muestra la mascota con CTA',
      (tester) async {
        final servicioCitasPac = ServicioCitasPaciente(
          lectorUsuarioActualId: () => 'usr-pac-1',
          ejecutorRpc: (nombreFuncion, [parametros]) async =>
              const <Map<String, dynamic>>[],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaMisCitasPaciente(
              servicioCitas: servicioCitasPac,
              servicioSesion: const _ServicioSesionPrueba(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('botonActualizarMisCitas')), findsNothing);
        expect(
          find.byKey(const Key('botonDescargarCitasPaciente')),
          findsOneWidget,
        );
        expect(
          find.text('Horario de Ecuador (América/Guayaquil)'),
          findsNothing,
        );
        expect(find.text('Consulta y organiza tus solicitudes.'), findsNothing);
        expect(
          find.byKey(const Key('ilustracionPacienteProximasVacio')),
          findsOneWidget,
        );
        expect(find.text('No tienes citas próximas'), findsOneWidget);
        expect(find.text('Buscar profesional'), findsOneWidget);
      },
    );

    testWidgets(
      'PantallaCitasProfesional muestra ilustraciones distintas para Rechazadas y Canceladas vacias',
      (tester) async {
        final controlador = ControladorCitasProfesional(
          servicio: ServicioCitasProfesional(
            lectorUsuarioActualId: () => 'usr-prof-1',
            ejecutorRpc: (nombreFuncion, [parametros]) async =>
                const <Map<String, dynamic>>[],
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Scaffold(
              body: PantallaCitasProfesional(controlador: controlador),
            ),
          ),
        );
        await tester.pumpAndSettle();

        controlador.cambiarFiltro(FiltroEstadoCitaProfesional.rechazadas);
        await tester.pumpAndSettle();
        final ilusRechazadas = tester.widget<IlustracionAdaptativaBloom>(
          find.byKey(const Key('ilustracionRechazadasVacio')),
        );

        controlador.cambiarFiltro(FiltroEstadoCitaProfesional.canceladas);
        await tester.pumpAndSettle();
        final ilusCanceladas = tester.widget<IlustracionAdaptativaBloom>(
          find.byKey(const Key('ilustracionCanceladasVacio')),
        );

        expect(ilusRechazadas.tipo, TipoIlustracionAdaptativa.rechazadasVacio);
        expect(ilusCanceladas.tipo, TipoIlustracionAdaptativa.canceladasVacio);
        expect(ilusRechazadas.tipo, isNot(equals(ilusCanceladas.tipo)));
      },
    );
  });
}
