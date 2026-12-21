import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_seguridad_cuenta.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/autenticacion/vistas/navegador_roles.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_opciones_acceso.dart';
import 'package:boom/modulos/paciente/controladores/gestor_favoritos.dart';
import 'package:boom/modulos/paciente/modelos/cita_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_buscar_profesionales.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_inicio_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_mis_citas_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_perfil_paciente.dart';
import 'package:boom/nucleo/componentes/calendario_mensual_bloom.dart';
import 'package:boom/nucleo/componentes/dialogo_cambiar_clave.dart';
import 'package:boom/nucleo/componentes/dialogo_eliminar_cuenta.dart';
import 'package:boom/nucleo/componentes/ilustracion_adaptativa_bloom.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/utilidades/traductor_errores_supabase.dart';
import 'package:boom/nucleo/vistas/pantalla_ajustes_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_apariencia_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_apoyo_crisis.dart';
import 'package:boom/nucleo/vistas/pantalla_cambiar_clave.dart';
import 'package:boom/nucleo/vistas/pantalla_documentos_legales.dart';
import 'package:boom/nucleo/vistas/pantalla_historial_citas.dart';

class _ServicioSesionStub extends ServicioSesion {
  const _ServicioSesionStub();

  @override
  Future<void> cerrarSesion() async {}
}

class _ServicioSeguridadStub extends ServicioSeguridadCuenta {
  _ServicioSeguridadStub({
    this.soloExterno = false,
    EstadoCambioClave? estadoCambioClave,
    this.elegibilidad = const ElegibilidadEliminacionCuenta(
      puedeEliminar: true,
    ),
    this.alCambiarClave,
    this.alSolicitarCodigo,
    this.alEnviarEmergencia,
    this.alEliminarCuenta,
  }) : estadoCambioClave =
           estadoCambioClave ??
           EstadoCambioClave(
             tieneClaveLocal: !soloExterno,
             usaGoogle: soloExterno,
             controlServidorActivo: true,
           );

  final bool soloExterno;
  final EstadoCambioClave estadoCambioClave;
  final ElegibilidadEliminacionCuenta elegibilidad;
  final Future<void> Function(
    String actual,
    String nueva,
    String? codigo,
    bool cerrarOtras,
  )?
  alCambiarClave;
  final Future<void> Function()? alSolicitarCodigo;
  final Future<void> Function()? alEnviarEmergencia;
  final Future<ResultadoEliminacionCuenta> Function(
    String? clave,
    String? motivo,
  )?
  alEliminarCuenta;

  @override
  String obtenerCorreoUsuarioActual() => 'usuario@correo.ec';

  @override
  bool esCuentaSoloProveedorExterno() => soloExterno;

  @override
  Future<EstadoCambioClave> consultarEstadoCambioClave() async =>
      estadoCambioClave;

  @override
  Future<void> solicitarCodigoReautenticacion() async {
    if (alSolicitarCodigo != null) {
      await alSolicitarCodigo!();
    }
  }

  @override
  Future<void> enviarEnlaceEmergenciaRecuperacion() async {
    if (alEnviarEmergencia != null) {
      await alEnviarEmergencia!();
    }
  }

  @override
  Future<ResultadoCambioClave> cambiarContrasena({
    required String claveActual,
    required String nuevaClave,
    String? codigoReautenticacion,
    bool cerrarOtrasSesiones = true,
    EstadoCambioClave? estadoPrevio,
  }) async {
    if (alCambiarClave != null) {
      await alCambiarClave!(
        claveActual,
        nuevaClave,
        codigoReautenticacion,
        cerrarOtrasSesiones,
      );
    }
    return ResultadoCambioClave(
      estadoActualizado: estadoCambioClave,
      fueCreacionInicial: estadoCambioClave.esSoloGoogle,
      cerroOtrasSesiones: cerrarOtrasSesiones,
      mensaje: estadoCambioClave.esSoloGoogle
          ? 'Contraseña de acceso configurada correctamente.'
          : 'Contraseña actualizada correctamente.',
    );
  }

  @override
  Future<ElegibilidadEliminacionCuenta>
  verificarElegibilidadEliminacion() async {
    return elegibilidad;
  }

  @override
  Future<ResultadoEliminacionCuenta> eliminarCuenta({
    String? claveConfirmacion,
    String? motivo,
  }) async {
    if (alEliminarCuenta != null) {
      return alEliminarCuenta!(claveConfirmacion, motivo);
    }
    return const ResultadoEliminacionCuenta(
      eliminada: true,
      modoBaja: 'eliminacion_total',
      mensaje: 'Tu cuenta fue eliminada definitivamente.',
    );
  }
}

void main() {
  setUp(() {
    ControladorTemaPsicobloom.instancia.restablecerParaPruebas();
    GestorFavoritos.instancia.limpiar();
  });

  tearDown(() {
    ControladorTemaPsicobloom.instancia.restablecerParaPruebas();
    GestorFavoritos.instancia.limpiar();
  });

  group('Etapa 1 y 5 — Menu izquierdo del paciente sin duplicados, favoritos, crisis y ajustes', () {
    testWidgets(
      'abre Drawer izquierdo del paciente con apariencia, cambio de clave, favoritos, crisis y navega a Ajustes sin duplicados',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        GestorFavoritos.instancia.alternarFavorito('prof-fav-1');
        GestorFavoritos.instancia.alternarFavorito('prof-fav-2');

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioPaciente(
              nombrePaciente: 'Sara',
              perfilInicial: const PerfilUsuario(
                id: 'pac-1',
                nombre: 'Sara',
                apellido: 'Altamirano',
                correo: 'sara@correo.ec',
                rol: 'paciente',
                aprobacion: 'no_aplica',
                cuentaActiva: true,
              ),
              servicioSesion: const _ServicioSesionStub(),
              servicioCitas: ServicioCitasPaciente(
                lectorUsuarioActualId: () => 'pac-1',
                ejecutorRpc: (nombre, [parametros]) async => const [],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Boton hamburguesa ubicado a la izquierda de la campana
        final xMenu = tester
            .getTopLeft(find.byKey(const Key('botonMenuPaciente')))
            .dx;
        final xCampana = tester
            .getTopLeft(find.byKey(const Key('botonNotificacionesPaciente')))
            .dx;
        expect(xMenu, lessThan(xCampana));

        await tester.tap(find.byKey(const Key('botonMenuPaciente')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('panelMenuDesplegablePaciente')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('menuPac_miCuenta')), findsOneWidget);
        expect(find.byKey(const Key('menuPac_apariencia')), findsOneWidget);
        expect(find.byKey(const Key('menuPac_idioma')), findsOneWidget);
        expect(find.byKey(const Key('menuPac_cambiarClave')), findsOneWidget);
        expect(find.byKey(const Key('menuPac_favoritos')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('menuPac_favoritos')),
            matching: find.text('2'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('menuPac_historialCitas')), findsOneWidget);
        expect(find.byKey(const Key('menuPac_notificaciones')), findsOneWidget);
        final listaMenuPac = find.descendant(
          of: find.byKey(const Key('panelMenuDesplegablePaciente')),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('menuPac_apoyoCrisis')),
          120,
          scrollable: listaMenuPac,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('menuPac_apoyoCrisis')), findsOneWidget);
        expect(find.byKey(const Key('menuPac_ajustes')), findsOneWidget);
        expect(find.byKey(const Key('menuPac_cerrarSesion')), findsOneWidget);
        // Documentos legales ahora vive exclusivamente en Ajustes
        expect(
          find.byKey(const Key('menuPac_documentosLegales')),
          findsNothing,
        );

        // Navega a Lineas de ayuda y crisis desde el Drawer
        await tester.ensureVisible(
          find.byKey(const Key('menuPac_apoyoCrisis')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('menuPac_apoyoCrisis')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pantallaApoyoCrisis')), findsOneWidget);
        expect(find.textContaining('ECU 911'), findsAtLeastNWidgets(1));
        expect(find.textContaining('171'), findsAtLeastNWidgets(1));

        // Regresa, abre Ajustes y verifica cero duplicados + Documentos legales
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonMenuPaciente')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('menuPac_ajustes')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('pantallaAjustesPsicobloom')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('tarjetaUbicacionAjustesPaciente')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('tarjetaPreferenciasAjustes_paciente')),
          findsOneWidget,
        );
        final listaAjustesPac = find.descendant(
          of: find.byKey(const Key('pantallaAjustesPsicobloom')),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('ajuste_eliminarCuenta')),
          200,
          scrollable: listaAjustesPac,
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('ajuste_documentosLegales')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('ajuste_eliminarCuenta')), findsOneWidget);
        // Cero duplicados con el menu hamburguesa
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

        await tester.ensureVisible(
          find.byKey(const Key('ajuste_documentosLegales')),
        );
        await tester.tap(find.byKey(const Key('ajuste_documentosLegales')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('pantallaDocumentosLegales')),
          findsOneWidget,
        );
        expect(find.text('Versión 1.0.0'), findsOneWidget);
        expect(
          find.text(PantallaDocumentosLegales.lemaOficial),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('avisoOrientacionIaLegal')),
          findsOneWidget,
        );
      },
    );
  });

  group('Etapa 2 — Historial de citas unificado', () {
    testWidgets('agrupa por fecha y filtra por estado y modalidad', (
      tester,
    ) async {
      final referenciaUtc = DateTime.utc(2026, 12, 20, 18, 0);
      final citas = <CitaPaciente>[
        CitaPaciente(
          idCita: 'c-1',
          idPaciente: 'pac-1',
          idProfesional: 'prof-1',
          idDisponibilidad: 'd-1',
          nombreProfesional: 'Dra. Elena Ruiz',
          especialidadProfesional: 'Psicología Clínica',
          modalidadProfesional: 'Virtual',
          direccionConsultorio: '',
          fecha: DateTime(2026, 12, 16),
          horaInicio: '09:00',
          horaFin: '10:00',
          estado: 'confirmada',
        ),
        CitaPaciente(
          idCita: 'c-2',
          idPaciente: 'pac-1',
          idProfesional: 'prof-2',
          idDisponibilidad: 'd-2',
          nombreProfesional: 'Dr. Marco León',
          especialidadProfesional: 'Terapia Familiar',
          modalidadProfesional: 'Presencial',
          direccionConsultorio: 'Riobamba',
          fecha: DateTime(2026, 12, 4),
          horaInicio: '15:00',
          horaFin: '16:00',
          estado: 'cancelada',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaHistorialCitas(
            elementos: citas
                .map(
                  (c) => ElementoHistorialCita.desdeCitaPaciente(
                    c,
                    referenciaUtc: referenciaUtc,
                  ),
                )
                .toList(),
            esProfesional: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('16 dic 2026'), findsOneWidget);
      expect(find.text('4 dic 2026'), findsOneWidget);
      expect(find.byKey(const Key('tarjetaHistorialCita_c-1')), findsOneWidget);
      expect(find.byKey(const Key('tarjetaHistorialCita_c-2')), findsOneWidget);

      // Filtra por Canceladas
      await tester.ensureVisible(
        find.byKey(const Key('chipFiltroHistorial_canceladas')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chipFiltroHistorial_canceladas')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('tarjetaHistorialCita_c-1')), findsNothing);
      expect(find.byKey(const Key('tarjetaHistorialCita_c-2')), findsOneWidget);

      // Vuelve a Todas y filtra por Virtual
      await tester.ensureVisible(
        find.byKey(const Key('chipFiltroHistorial_todas')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chipFiltroHistorial_todas')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chipModalidadHistorial_Virtual')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('tarjetaHistorialCita_c-1')), findsOneWidget);
      expect(find.byKey(const Key('tarjetaHistorialCita_c-2')), findsNothing);
    });
  });

  group('Etapa 3 — Seguridad de cuenta (Cambiar clave y Eliminar cuenta)', () {
    testWidgets(
      'PantallaCambiarClave abre en pantalla completa, valida requisitos y ejecuta cambio con cierre de otras sesiones',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        String? actualEnviada;
        String? nuevaEnviada;
        bool? cerrarOtrasEnviado;
        final servicio = _ServicioSeguridadStub(
          alCambiarClave: (actual, nueva, codigo, cerrarOtras) async {
            actualEnviada = actual;
            nuevaEnviada = nueva;
            cerrarOtrasEnviado = cerrarOtras;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () =>
                      DialogoCambiarClave.mostrar(context, servicio: servicio),
                  child: const Text('Abrir clave'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir clave'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('pantallaCambiarClave')), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
        expect(
          find.byKey(const Key('checklistRequisitosClave')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('insigniaCuotaSemanalClave')),
          findsOneWidget,
        );
        expect(
          find.textContaining('2 de 2 cambios disponibles'),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('campoClaveActualCambio')),
          'ClaveAnterior1!',
        );
        await tester.enterText(
          find.byKey(const Key('campoClaveNuevaCambio')),
          'NuevaClaveSegura2026!',
        );
        await tester.enterText(
          find.byKey(const Key('campoConfirmarClaveCambio')),
          'NuevaClaveSegura2026!',
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('botonConfirmarCambiarClave')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonConfirmarCambiarClave')));
        await tester.pumpAndSettle();

        expect(actualEnviada, 'ClaveAnterior1!');
        expect(nuevaEnviada, 'NuevaClaveSegura2026!');
        expect(cerrarOtrasEnviado, isTrue);
        expect(find.byKey(const Key('pantallaCambiarClave')), findsNothing);
      },
    );

    testWidgets(
      'PantallaCambiarClave activa flujo OTP automatico ante reauthentication_needed y completa con nonce',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        var codigoSolicitado = false;
        String? codigoRecibido;
        final servicio = _ServicioSeguridadStub(
          alSolicitarCodigo: () async {
            codigoSolicitado = true;
          },
          alCambiarClave: (actual, nueva, codigo, cerrarOtras) async {
            if (codigo == null || codigo.isEmpty) {
              throw const ErrorSeguridadCuenta(
                'Confirma tu identidad con el código de 6 dígitos.',
                codigo: ErrorSeguridadCuenta.codigoReautenticacionRequerida,
              );
            }
            codigoRecibido = codigo;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () =>
                      PantallaCambiarClave.abrir(context, servicio: servicio),
                  child: const Text('Abrir'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('campoClaveActualCambio')),
          'ClaveAnterior1!',
        );
        await tester.enterText(
          find.byKey(const Key('campoClaveNuevaCambio')),
          'NuevaClaveSegura2026!',
        );
        await tester.enterText(
          find.byKey(const Key('campoConfirmarClaveCambio')),
          'NuevaClaveSegura2026!',
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('botonConfirmarCambiarClave')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonConfirmarCambiarClave')));
        await tester.pumpAndSettle();

        expect(codigoSolicitado, isTrue);
        expect(
          find.byKey(const Key('seccionCodigoReautenticacion')),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('campoCodigoReautenticacion')),
          '482910',
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('botonConfirmarCambiarClave')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonConfirmarCambiarClave')));
        await tester.pumpAndSettle();

        expect(codigoRecibido, '482910');
        expect(find.byKey(const Key('pantallaCambiarClave')), findsNothing);
      },
    );

    testWidgets(
      'PantallaCambiarClave adapta vista para cuenta solo Google sin pedir contraseña actual',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        String? nuevaGuardada;
        final servicioGoogle = _ServicioSeguridadStub(
          soloExterno: true,
          estadoCambioClave: const EstadoCambioClave(
            puedeCambiar: true,
            cambiosUltimaSemana: 0,
            limiteSemanal: 2,
            cambiosRestantes: 2,
            tieneClaveLocal: false,
            usaGoogle: true,
            proveedores: ['google'],
            controlServidorActivo: true,
          ),
          alCambiarClave: (actual, nueva, codigo, cerrarOtras) async {
            nuevaGuardada = nueva;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaCambiarClave(servicio: servicioGoogle),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Crear contraseña'), findsOneWidget);
        expect(find.text('Acceso con Google'), findsOneWidget);
        expect(find.byKey(const Key('campoClaveActualCambio')), findsNothing);

        await tester.enterText(
          find.byKey(const Key('campoClaveNuevaCambio')),
          'ClaveGoogleNueva2026!',
        );
        await tester.enterText(
          find.byKey(const Key('campoConfirmarClaveCambio')),
          'ClaveGoogleNueva2026!',
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('botonConfirmarCambiarClave')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonConfirmarCambiarClave')));
        await tester.pumpAndSettle();

        expect(nuevaGuardada, 'ClaveGoogleNueva2026!');
      },
    );

    testWidgets(
      'PantallaCambiarClave bloquea cambios voluntarios al llegar a 2 en 7 dias y permite recuperacion de emergencia',
      (tester) async {
        var emergenciaEnviada = false;
        final servicioLimite = _ServicioSeguridadStub(
          estadoCambioClave: EstadoCambioClave(
            puedeCambiar: false,
            cambiosUltimaSemana: 2,
            limiteSemanal: 2,
            cambiosRestantes: 0,
            ultimoCambioEn: DateTime(2026, 12, 18, 10, 30),
            proximoDisponibleEn: DateTime(2026, 12, 23, 14, 0),
            tieneClaveLocal: true,
            usaGoogle: false,
            controlServidorActivo: true,
          ),
          alEnviarEmergencia: () async {
            emergenciaEnviada = true;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaCambiarClave(servicio: servicioLimite),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('bloqueoLimiteSemanalClave')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('campoClaveNuevaCambio')), findsNothing);
        expect(
          find.textContaining('0 de 2 cambios disponibles'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('botonEmergenciaOlvideClave')));
        await tester.pumpAndSettle();

        expect(emergenciaEnviada, isTrue);
      },
    );

    testWidgets(
      'PantallaCambiarClave muestra notificacion flotante temporal de 5s al enviar enlace de recuperacion sin recuadro permanente',
      (tester) async {
        var debeFallar = false;
        final servicio = _ServicioSeguridadStub(
          estadoCambioClave: EstadoCambioClave(
            puedeCambiar: false,
            cambiosUltimaSemana: 2,
            limiteSemanal: 2,
            cambiosRestantes: 0,
            tieneClaveLocal: true,
            usaGoogle: false,
            controlServidorActivo: true,
          ),
          alEnviarEmergencia: () async {
            if (debeFallar) {
              throw const ErrorSeguridadCuenta(
                'No se pudo enviar el correo de recuperación.',
              );
            }
          },
        );
        final correoStub = servicio.obtenerCorreoUsuarioActual();

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaCambiarClave(servicio: servicio),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Si falla el servicio, no muestra la notificacion de exito
        debeFallar = true;
        await tester.tap(find.byKey(const Key('botonEmergenciaOlvideClave')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('notificacionFlotanteEnlaceRecuperacion')),
          findsNothing,
        );
        expect(
          find.text('No se pudo enviar el correo de recuperación.'),
          findsOneWidget,
        );

        // 2. En exito muestra la notificacion flotante por 5 segundos y desaparece
        debeFallar = false;
        await tester.tap(find.byKey(const Key('botonEmergenciaOlvideClave')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        final mensajeEsperado = correoStub.isNotEmpty
            ? 'Enviamos un enlace de recuperación a $correoStub. Revisa tu bandeja de entrada o correo no deseado.'
            : 'Enviamos un enlace de recuperación a tu correo electrónico.';
        expect(
          find.byKey(const Key('notificacionFlotanteEnlaceRecuperacion')),
          findsOneWidget,
        );
        expect(find.text(mensajeEsperado), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('notificacionFlotanteEnlaceRecuperacion')),
            matching: find.text(mensajeEsperado),
          ),
          findsOneWidget,
        );

        // A los 3s sigue visible; tras superar 5s se cierra automaticamente
        await tester.pump(const Duration(seconds: 3));
        expect(
          find.byKey(const Key('notificacionFlotanteEnlaceRecuperacion')),
          findsOneWidget,
        );
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('notificacionFlotanteEnlaceRecuperacion')),
          findsNothing,
        );
      },
    );

    test('TraductorErroresSupabase traduce reauthentication_needed, nonce invalido y contraseña filtrada', () {
      final msgReauth = TraductorErroresSupabase.traducirErrorAutenticacion(
        const AuthException(
          'Password update requires reauthentication',
          code: 'reauthentication_needed',
          statusCode: '400',
        ),
      );
      expect(msgReauth, contains('código de verificación'));

      final msgNonce = TraductorErroresSupabase.traducirErrorAutenticacion(
        const AuthException(
          'Invalid reauthentication nonce',
          code: 'reauthentication_not_valid',
          statusCode: '400',
        ),
      );
      expect(msgNonce, contains('código de verificación no es válido'));

      final msgPwned = TraductorErroresSupabase.traducirErrorAutenticacion(
        const AuthException(
          'Password is known to be weak and easy to guess (pwned)',
          code: 'weak_password',
          statusCode: '422',
        ),
      );
      expect(msgPwned, contains('filtraciones de seguridad'));
    });

    testWidgets(
      'DialogoEliminarCuenta bloquea baja si hay citas activas o devoluciones pendientes',
      (tester) async {
        final servicioBloqueado = _ServicioSeguridadStub(
          elegibilidad: const ElegibilidadEliminacionCuenta(
            puedeEliminar: false,
            citasActivas: 2,
            devolucionesPendientes: 1,
            motivoBloqueo: 'Tienes 2 cita(s) pendiente(s) o confirmada(s). Cancela o concluye tus citas activas antes de eliminar tu cuenta.',
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => DialogoEliminarCuenta.mostrar(
                    context,
                    servicio: servicioBloqueado,
                  ),
                  child: const Text('Abrir baja'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir baja'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('bloqueoEliminacionCuenta')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonConfirmarEliminarCuenta')),
          findsNothing,
        );
        expect(
          find.textContaining('Citas activas o pendientes: 2'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'DialogoEliminarCuenta permite confirmar escribiendo ELIMINAR cuando es elegible',
      (tester) async {
        var eliminado = false;
        final servicioLibre = _ServicioSeguridadStub(
          soloExterno: true,
          elegibilidad: const ElegibilidadEliminacionCuenta(
            puedeEliminar: true,
            tieneHistorialProtegido: true,
          ),
          alEliminarCuenta: (_, _) async {
            eliminado = true;
            return const ResultadoEliminacionCuenta(
              eliminada: true,
              modoBaja: 'anonimizacion_bloqueo',
              mensaje: 'Cuenta eliminada de forma segura.',
            );
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => DialogoEliminarCuenta.mostrar(
                    context,
                    servicio: servicioLibre,
                    alCompletarEliminacion: () {},
                  ),
                  child: const Text('Abrir baja libre'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir baja libre'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('campoPalabraEliminarCuenta')),
          'ELIMINAR',
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('botonConfirmarEliminarCuenta')));
        await tester.pumpAndSettle();

        expect(eliminado, isTrue);
      },
    );
  });

  group(
    'Etapa 4 — Pantalla dedicada Colores y tema visual (4 temas claros)',
    () {
      testWidgets(
        'permite alternar en vivo entre Clasico, Verde pastel, Azul y blanco y Blanco y naranja',
        (tester) async {
          await tester.pumpWidget(
            ValueListenableBuilder<TemaAparienciaPsicobloom>(
              valueListenable: ControladorTemaPsicobloom.instancia,
              builder: (context, apariencia, _) => MaterialApp(
                theme: TemaPsicobloom.obtenerTemaPorApariencia(apariencia),
                home: const PantallaAparienciaPsicobloom(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            ControladorTemaPsicobloom.instancia.value,
            TemaAparienciaPsicobloom.clasico,
          );

          await tester.ensureVisible(
            find.byKey(const Key('opcionTema_verdePastel')),
          );
          await tester.tap(find.byKey(const Key('opcionTema_verdePastel')));
          await tester.pumpAndSettle();
          expect(
            ControladorTemaPsicobloom.instancia.value,
            TemaAparienciaPsicobloom.verdePastel,
          );
          var scaffold = tester.widget<Scaffold>(
            find.byKey(const Key('pantallaAparienciaPsicobloom')),
          );
          expect(
            scaffold.backgroundColor,
            PaletaPsicobloom.verdePastel.colorFondo,
          );

          await tester.ensureVisible(
            find.byKey(const Key('opcionTema_azulBlanco')),
          );
          await tester.tap(find.byKey(const Key('opcionTema_azulBlanco')));
          await tester.pumpAndSettle();
          expect(
            ControladorTemaPsicobloom.instancia.value,
            TemaAparienciaPsicobloom.azulBlanco,
          );
          scaffold = tester.widget<Scaffold>(
            find.byKey(const Key('pantallaAparienciaPsicobloom')),
          );
          expect(
            scaffold.backgroundColor,
            PaletaPsicobloom.azulBlanco.colorFondo,
          );

          await tester.ensureVisible(
            find.byKey(const Key('opcionTema_blancoNaranja')),
          );
          await tester.tap(find.byKey(const Key('opcionTema_blancoNaranja')));
          await tester.pumpAndSettle();
          expect(
            ControladorTemaPsicobloom.instancia.value,
            TemaAparienciaPsicobloom.blancoNaranja,
          );
          scaffold = tester.widget<Scaffold>(
            find.byKey(const Key('pantallaAparienciaPsicobloom')),
          );
          expect(
            scaffold.backgroundColor,
            PaletaPsicobloom.blancoNaranja.colorFondo,
          );
        },
      );

      testWidgets(
        'PantallaAjustesPsicobloom no duplica opciones que viven en el menu hamburguesa',
        (tester) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: TemaPsicobloom.obtenerTema(),
              home: const PantallaAjustesPsicobloom(rol: 'paciente'),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('tarjetaUbicacionAjustesPaciente')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('tarjetaPreferenciasAjustes_paciente')),
            findsOneWidget,
          );
          await tester.scrollUntilVisible(
            find.byKey(const Key('ajuste_eliminarCuenta')),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('ajuste_documentosLegales')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('ajuste_eliminarCuenta')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('tarjetaSelectorApariencia')),
            findsNothing,
          );
          expect(find.byKey(const Key('ajuste_miCuenta')), findsNothing);
          expect(find.byKey(const Key('ajuste_cambiarClave')), findsNothing);
          expect(find.byKey(const Key('ajuste_apoyoCrisis')), findsNothing);
          expect(find.byKey(const Key('ajuste_cerrarSesion')), findsNothing);
        },
      );
    },
  );

  group('Etapa 5 — Llamada en Apoyo en crisis', () {
    testWidgets('boton ECU 911 invoca URI tel:911', (tester) async {
      Uri? uriInvocada;
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaApoyoCrisis(
            lanzadorLlamada: (uri) async {
              uriInvocada = uri;
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('botonLlamarEcu911')));
      await tester.pumpAndSettle();

      expect(uriInvocada, Uri(scheme: 'tel', path: '911'));
    });
  });

  group('UX/W3C en todas las pestanas del rol paciente', () {
    testWidgets(
      'Buscar, Citas y Perfil tienen menu hamburguesa izquierdo, campana real y Perfil muestra completitud sin notificaciones ni engranaje',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // 1. Buscar: [Menu] [Logo] [PsicoBloom] ... [Campana]
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: const PantallaBuscarProfesionales(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('botonMenuPaciente')), findsOneWidget);
        expect(
          find.byKey(const Key('botonNotificacionesPaciente')),
          findsOneWidget,
        );
        expect(find.text('PsicoBloom'), findsOneWidget);

        // 2. Mis citas: [Menu] Mis citas ... [Descargar] [Campana] (sin flecha volver)
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaMisCitasPaciente(
              servicioCitas: ServicioCitasPaciente(
                lectorUsuarioActualId: () => 'pac-1',
                ejecutorRpc: (nombre, [parametros]) async => const [],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
        expect(find.byKey(const Key('botonMenuPaciente')), findsOneWidget);
        expect(
          find.byKey(const Key('botonDescargarCitasPaciente')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonNotificacionesPaciente')),
          findsOneWidget,
        );
        final xDescarga = tester
            .getTopLeft(find.byKey(const Key('botonDescargarCitasPaciente')))
            .dx;
        final xCampanaCitas = tester
            .getTopLeft(find.byKey(const Key('botonNotificacionesPaciente')))
            .dx;
        expect(xDescarga, lessThan(xCampanaCitas));

        // 3. Perfil paciente: [Menu] Mi perfil ... [Guardar] [Campana], completitud %, Sesion de la cuenta sin engranaje ni notificaciones
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: const PantallaPerfilPaciente(
              perfilInicial: PerfilUsuario(
                id: 'pac-1',
                nombre: 'John',
                apellido: 'Chimbolema',
                correo: 'john@correo.ec',
                rol: 'paciente',
                aprobacion: 'no_aplica',
                cuentaActiva: true,
              ),
              servicioSesion: _ServicioSesionStub(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('botonMenuPaciente')), findsOneWidget);
        expect(
          find.byKey(const Key('botonGuardarRapidoPerfilPaciente')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonNotificacionesPaciente')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonAjustesDesdePerfilPaciente')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('indicadorCompletitudPerfilPaciente')),
          findsOneWidget,
        );
        expect(find.text('75%'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Sesión de la cuenta'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Sesión de la cuenta'), findsOneWidget);
        expect(find.text('Cerrar sesión'), findsOneWidget);
        expect(find.text('Preferencias de notificaciones'), findsNothing);
        expect(find.text('Cambiar contraseña'), findsNothing);
        expect(find.text('Eliminar mi cuenta'), findsNothing);
      },
    );
  });

  group('Coherencia multi-tema WCAG AA e ilustraciones vectoriales', () {
    double calcularContrasteWcag(Color a, Color b) {
      final l1 = a.computeLuminance();
      final l2 = b.computeLuminance();
      final mayor = l1 > l2 ? l1 : l2;
      final menor = l1 > l2 ? l2 : l1;
      return (mayor + 0.05) / (menor + 0.05);
    }

    test('tema Clasico conserva sus tonos exactos y las 4 paletas cumplen contraste WCAG AA >= 4.5:1', () {
      expect(PaletaPsicobloom.clasica.colorPrincipal, const Color(0xFF6D4BC3));
      expect(
        PaletaPsicobloom.clasica.colorPrincipalOscuro,
        const Color(0xFF4C328F),
      );
      expect(PaletaPsicobloom.clasica.colorLavanda, const Color(0xFFEDE6FA));
      expect(PaletaPsicobloom.clasica.colorFondo, const Color(0xFFFAF8FD));

      for (final apariencia in TemaAparienciaPsicobloom.values) {
        final paleta = PaletaPsicobloom.porApariencia(apariencia);
        expect(
          calcularContrasteWcag(
            paleta.colorPrincipal,
            paleta.colorSobrePrincipal,
          ),
          greaterThanOrEqualTo(4.5),
          reason:
              'Contraste primario/texto en ${apariencia.name} debe cumplir WCAG AA',
        );
        expect(
          calcularContrasteWcag(paleta.colorTexto, paleta.colorSuperficie),
          greaterThanOrEqualTo(7.0),
          reason:
              'Texto principal en ${apariencia.name} debe tener alto contraste',
        );
        expect(
          calcularContrasteWcag(
            paleta.colorPrincipalOscuro,
            paleta.colorContenedorAcento,
          ),
          greaterThanOrEqualTo(4.5),
          reason:
              'Texto oscuro sobre contenedor de acento en ${apariencia.name} debe cumplir WCAG AA',
        );
      }
    });

    testWidgets(
      'CalendarioMensualBloom e IlustracionAdaptativaBloom adoptan la paleta Blanco y naranja sin vestigios morados',
      (tester) async {
        final fechaSeleccionada = DateTime(2026, 12, 18);
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTemaPorApariencia(
              TemaAparienciaPsicobloom.blancoNaranja,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    CalendarioMensualBloom(
                      mesVisible: DateTime(2026, 12, 1),
                      fechaSeleccionada: fechaSeleccionada,
                      fechaHoy: fechaSeleccionada,
                      alCambiarMes: (_) {},
                      alSeleccionarFecha: (_) {},
                    ),
                    const IlustracionAdaptativaBloom(
                      key: Key('ilustracionAdaptativaTest'),
                      tipo: TipoIlustracionAdaptativa.confirmadasVacio,
                      alto: 140,
                    ),
                    const IlustracionAdaptativaBloom(
                      key: Key('ilustracionAgendaTest'),
                      tipo: TipoIlustracionAdaptativa.agendaHorarios,
                      alto: 120,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final diaSeleccionadoMaterial = tester.widget<Material>(
          find
              .ancestor(
                of: find.byKey(const Key('celdaCalendarioMensual_2026-12-18')),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(
          diaSeleccionadoMaterial.color,
          PaletaPsicobloom.blancoNaranja.colorPrincipal,
        );
        expect(
          diaSeleccionadoMaterial.color,
          isNot(TemaPsicobloom.colorPrincipal),
        );

        expect(
          find.byKey(const Key('ilustracionAdaptativaTest')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('ilustracionAgendaTest')), findsOneWidget);
      },
    );

    testWidgets(
      'todas las ilustraciones hibridas con mascota real y escenarios vectoriales renderizan limpiamente en los 4 temas',
      (tester) async {
        for (final apariencia in TemaAparienciaPsicobloom.values) {
          await tester.pumpWidget(
            MaterialApp(
              theme: TemaPsicobloom.obtenerTemaPorApariencia(apariencia),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final tipo in TipoIlustracionAdaptativa.values)
                        IlustracionAdaptativaBloom(
                          key: Key('ilus_${tipo.name}'),
                          tipo: tipo,
                          alto: 140,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          for (final tipo in TipoIlustracionAdaptativa.values) {
            expect(find.byKey(Key('ilus_${tipo.name}')), findsOneWidget);
          }
        }
      },
    );

    testWidgets(
      'al cerrar sesion desde ruta construida por NavegadorRoles el tema vuelve a Clasico en PantallaOpcionesAcceso sin recargar el tema del usuario anterior',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          'psicobloom_apariencia_usuario_usuario-paciente-1': 'blanco_naranja',
        });
        final controlador = ControladorTemaPsicobloom.instancia;
        controlador.restablecerParaPruebas(
          apariencia: TemaAparienciaPsicobloom.clasico,
        );
        await controlador.cargarParaUsuario('usuario-paciente-1');
        expect(controlador.value, TemaAparienciaPsicobloom.blancoNaranja);

        const perfil = PerfilUsuario(
          id: 'usuario-paciente-1',
          nombre: 'John',
          apellido: 'Perez',
          correo: 'john@psicobloom.test',
          rol: 'paciente',
          aprobacion: 'no_aplica',
          cuentaActiva: true,
        );
        final claveNav = GlobalKey<NavigatorState>();

        await tester.pumpWidget(
          ValueListenableBuilder<TemaAparienciaPsicobloom>(
            valueListenable: controlador,
            builder: (_, apariencia, _) => MaterialApp(
              navigatorKey: claveNav,
              theme: TemaPsicobloom.obtenerTemaPorApariencia(apariencia),
              home: Builder(
                builder: (_) => NavegadorRoles.construirDestinoPorPerfil(
                  perfil,
                  servicioSesion: const ServicioSesion(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Cierre de sesion real: el tema cambia a Clasico mientras la ruta anterior sigue montada
        await const ServicioSesion().cerrarSesion();
        await tester.pump();
        claveNav.currentState!.pushAndRemoveUntil<void>(
          MaterialPageRoute<void>(
            builder: (_) => const PantallaOpcionesAcceso(),
          ),
          (_) => false,
        );
        await tester.pumpAndSettle();

        expect(controlador.value, TemaAparienciaPsicobloom.clasico);
        expect(controlador.usuarioActivoId, isNull);
        final scaffoldAcceso = tester.widget<Scaffold>(
          find.byType(Scaffold).first,
        );
        expect(
          scaffoldAcceso.backgroundColor,
          PaletaPsicobloom.clasica.colorFondo,
        );
      },
    );

    testWidgets(
      'cerrar sesion desde el menu hamburguesa en Buscar (fuera de Inicio) muestra dialogo y navega a PantallaOpcionesAcceso',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: const PantallaBuscarProfesionales(),
          ),
        );
        await tester.pumpAndSettle();

        // Abre el menu lateral izquierdo desde Buscar (usa construirDrawerEstandar)
        await tester.tap(find.byKey(const Key('botonMenuPaciente')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('menuPac_cerrarSesion')), findsOneWidget);

        // Pulsa Cerrar sesion: el Drawer se cierra y el dialogo debe abrirse sin error
        await tester.tap(find.byKey(const Key('menuPac_cerrarSesion')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('botonConfirmarCerrarSesionMenuPac')),
          findsOneWidget,
        );

        // Confirma el cierre y verifica navegacion a PantallaOpcionesAcceso
        await tester.tap(
          find.byKey(const Key('botonConfirmarCerrarSesionMenuPac')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(PantallaOpcionesAcceso), findsOneWidget);
      },
    );

    testWidgets(
      'navegar entre pestanas del paciente (Inicio -> Buscar -> Citas -> Perfil -> Inicio) responde limpiamente y vuelve a Inicio',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: const PantallaInicioPaciente(nombrePaciente: 'María'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Hola, María 👋'), findsOneWidget);

        // Inicio -> Buscar
        await tester.tap(find.text('Buscar'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('bannerBuscarProfesional')),
          findsOneWidget,
        );

        // Buscar -> Citas
        await tester.tap(find.text('Citas'));
        await tester.pumpAndSettle();
        expect(find.text('Mis citas'), findsOneWidget);

        // Citas -> Perfil
        await tester.tap(find.text('Perfil'));
        await tester.pumpAndSettle();
        expect(find.text('Mi perfil'), findsOneWidget);

        // Perfil -> Inicio (debe volver directo a Inicio, no a una pestana intermedia)
        await tester.tap(find.text('Inicio'));
        await tester.pumpAndSettle();
        expect(find.text('Hola, María 👋'), findsOneWidget);
      },
    );
  });
}
