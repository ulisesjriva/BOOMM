import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/modulos/paciente/controladores/controlador_calificaciones_paciente.dart';
import 'package:boom/modulos/paciente/modelos/cita_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_calificaciones_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_mis_citas_paciente.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_push.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

void main() {
  final referenciaUtc = DateTime.utc(2026, 11, 16, 15, 0);

  ServicioCitasPaciente crearServicioCitas({
    required List<Map<String, dynamic>> filas,
  }) {
    return ServicioCitasPaciente(
      lectorUsuarioActualId: () => 'usr-pac-1',
      proveedorAhoraUtc: () => referenciaUtc,
      ejecutorRpc: (nombre, [parametros]) async {
        if (nombre == 'listar_citas_paciente_propias') {
          return filas;
        }
        return const <dynamic>[];
      },
    );
  }

  group('Etapa 4 Calificar atencion con estrellas (paciente)', () {
    testWidgets(
      'Elegibilidad estricta del servidor, seleccion 1..5, envio correcto, recarga y actualizacion en nueva cita',
      (tester) async {
        int? estrellasGuardadas;
        String? ultimaCitaGuardada;
        List<String> citasCalificables = <String>['cita-elig-1'];
        final llamadasCalificar = <Map<String, dynamic>>[];

        final filasCitas = <Map<String, dynamic>>[
          <String, dynamic>{
            'id_cita': 'cita-elig-1',
            'id_paciente': 'pac-1',
            'id_profesional': 'prof-1',
            'id_disponibilidad': 'disp-1',
            'nombre_profesional': 'Lucia Mendez',
            'especialidad_profesional': 'Psicología Clínica',
            'modalidad_profesional': 'Presencial',
            'direccion_consultorio': 'Av. Principal',
            'fecha': '2026-11-10',
            'hora_inicio': '09:00:00',
            'hora_fin': '10:00:00',
            'estado': 'finalizada',
          },
          <String, dynamic>{
            'id_cita': 'cita-no-elig',
            'id_paciente': 'pac-1',
            'id_profesional': 'prof-1',
            'id_disponibilidad': 'disp-2',
            'nombre_profesional': 'Lucia Mendez',
            'especialidad_profesional': 'Psicología Clínica',
            'modalidad_profesional': 'Presencial',
            'direccion_consultorio': 'Av. Principal',
            'fecha': '2026-11-08',
            'hora_inicio': '09:00:00',
            'hora_fin': '10:00:00',
            'estado': 'finalizada',
          },
        ];

        final servicioCalificaciones = ServicioCalificacionesPaciente(
          lectorUsuarioActualId: () => 'usr-pac-1',
          ejecutorRpc: (nombre, [parametros]) async {
            if (nombre == 'listar_calificaciones_paciente_propias') {
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_profesional': 'prof-1',
                  'id_ultima_cita': ultimaCitaGuardada,
                  'estrellas': estrellasGuardadas,
                  'actualizado_en': estrellasGuardadas != null
                      ? '2026-11-16T15:00:00Z'
                      : null,
                  'citas_calificables': citasCalificables,
                },
              ];
            }
            if (nombre == 'calificar_cita_profesional') {
              llamadasCalificar.add(Map<String, dynamic>.from(parametros!));
              estrellasGuardadas = parametros['p_estrellas'] as int;
              ultimaCitaGuardada = parametros['p_id_cita'] as String;
              citasCalificables = <String>[];
              return <String, dynamic>{
                'id_calificacion': 'cal-1',
                'id_profesional': 'prof-1',
                'id_cita': ultimaCitaGuardada,
                'estrellas': estrellasGuardadas,
                'actualizada': llamadasCalificar.length > 1,
              };
            }
            return const <dynamic>[];
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaMisCitasPaciente(
              servicioCitas: crearServicioCitas(filas: filasCitas),
              servicioCalificaciones: servicioCalificaciones,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('pestanaCitasHistorial')));
        await tester.pumpAndSettle();

        // Solo la cita devuelta por el servidor muestra "Calificar"
        expect(
          find.byKey(const Key('botonCalificarAtencion_cita-elig-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonCalificarAtencion_cita-no-elig')),
          findsNothing,
        );
        expect(find.text('Calificar'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('botonCalificarAtencion_cita-elig-1')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('botonCalificarAtencion_cita-elig-1')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('dialogoCalificarAtencion')),
          findsOneWidget,
        );
        expect(find.text('¿Cómo fue tu atención?'), findsOneWidget);
        expect(find.text('Selecciona de 1 a 5 estrellas.'), findsOneWidget);
        expect(find.text('Ahora no'), findsOneWidget);
        expect(find.text('Enviar calificación'), findsOneWidget);

        // Ninguna seleccionada por defecto -> boton Enviar deshabilitado
        final botonEnviarAntes = tester.widget<ElevatedButton>(
          find.byKey(const Key('botonEnviarCalificacion')),
        );
        expect(botonEnviarAntes.onPressed, isNull);

        // Selecciona 4 estrellas
        await tester.tap(find.byKey(const Key('estrellaCalificacion_4')));
        await tester.pumpAndSettle();

        final botonEnviarDespues = tester.widget<ElevatedButton>(
          find.byKey(const Key('botonEnviarCalificacion')),
        );
        expect(botonEnviarDespues.onPressed, isNotNull);

        await tester.tap(find.byKey(const Key('botonEnviarCalificacion')));
        await tester.pumpAndSettle();

        expect(llamadasCalificar, hasLength(1));
        expect(
          llamadasCalificar.first,
          equals(<String, dynamic>{
            'p_id_cita': 'cita-elig-1',
            'p_estrellas': 4,
          }),
        );

        // Muestra valoracion vigente del profesional y ya no permite calificar la misma cita
        expect(
          find.textContaining('Tu calificación del profesional: 4 de 5'),
          findsWidgets,
        );
        expect(
          find.byKey(const Key('botonCalificarAtencion_cita-elig-1')),
          findsNothing,
        );

        // Nueva cita elegible del mismo profesional muestra "Actualizar calificación"
        filasCitas.add(<String, dynamic>{
          'id_cita': 'cita-elig-2',
          'id_paciente': 'pac-1',
          'id_profesional': 'prof-1',
          'id_disponibilidad': 'disp-3',
          'nombre_profesional': 'Lucia Mendez',
          'especialidad_profesional': 'Psicología Clínica',
          'modalidad_profesional': 'Presencial',
          'direccion_consultorio': 'Av. Principal',
          'fecha': '2026-11-15',
          'hora_inicio': '09:00:00',
          'hora_fin': '10:00:00',
          'estado': 'finalizada',
        });
        citasCalificables = <String>['cita-elig-2'];

        await tester.drag(find.byType(ListView), const Offset(0, 600));
        await tester.pumpAndSettle();
        await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('botonCalificarAtencion_cita-elig-2')),
          findsOneWidget,
        );
        expect(find.text('Calificar'), findsOneWidget);
      },
    );

    testWidgets(
      'Error al cargar elegibilidad muestra Reintentar y error al enviar conserva estrellas seleccionadas para reintentar',
      (tester) async {
        var fallarListado = true;
        var fallarEnvio = true;

        final filasCitas = <Map<String, dynamic>>[
          <String, dynamic>{
            'id_cita': 'cita-1',
            'id_paciente': 'pac-1',
            'id_profesional': 'prof-1',
            'id_disponibilidad': 'disp-1',
            'nombre_profesional': 'Lucia Mendez',
            'especialidad_profesional': 'Psicología Clínica',
            'modalidad_profesional': 'Presencial',
            'direccion_consultorio': '',
            'fecha': '2026-11-10',
            'hora_inicio': '09:00:00',
            'hora_fin': '10:00:00',
            'estado': 'finalizada',
          },
        ];

        final servicioCalificaciones = ServicioCalificacionesPaciente(
          lectorUsuarioActualId: () => 'usr-pac-1',
          ejecutorRpc: (nombre, [parametros]) async {
            if (nombre == 'listar_calificaciones_paciente_propias') {
              if (fallarListado) {
                throw const PostgrestException(
                  message: 'Fallo temporal de red',
                  code: '500',
                );
              }
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_profesional': 'prof-1',
                  'id_ultima_cita': null,
                  'estrellas': null,
                  'actualizado_en': null,
                  'citas_calificables': <String>['cita-1'],
                },
              ];
            }
            if (nombre == 'calificar_cita_profesional') {
              if (fallarEnvio) {
                throw const PostgrestException(
                  message: 'Tiempo agotado al guardar',
                  code: '500',
                );
              }
              return <String, dynamic>{
                'id_calificacion': 'cal-1',
                'id_profesional': 'prof-1',
                'id_cita': 'cita-1',
                'estrellas': parametros!['p_estrellas'],
                'actualizada': false,
              };
            }
            return const <dynamic>[];
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaMisCitasPaciente(
              servicioCitas: crearServicioCitas(filas: filasCitas),
              servicioCalificaciones: servicioCalificaciones,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('pestanaCitasHistorial')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('avisoErrorCalificacionesPaciente')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonCalificarAtencion_cita-1')),
          findsNothing,
        );

        // Reintenta carga de elegibilidad con exito
        fallarListado = false;
        await tester.tap(
          find.byKey(const Key('botonReintentarCalificacionesPaciente')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('avisoErrorCalificacionesPaciente')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('botonCalificarAtencion_cita-1')),
          findsOneWidget,
        );

        // Abre dialogo, elige 5 estrellas y falla envio -> conserva seleccion
        await tester.ensureVisible(
          find.byKey(const Key('botonCalificarAtencion_cita-1')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('botonCalificarAtencion_cita-1')),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('estrellaCalificacion_5')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonEnviarCalificacion')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('dialogoCalificarAtencion')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('errorDialogoCalificacion')),
          findsOneWidget,
        );
        expect(
          find.text('Selecciona de 1 a 5 estrellas. Elegiste 5 de 5.'),
          findsOneWidget,
        );

        // Reintenta con exito sin volver a seleccionar estrellas
        fallarEnvio = false;
        await tester.tap(find.byKey(const Key('botonEnviarCalificacion')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('dialogoCalificarAtencion')), findsNothing);
      },
    );

    test('Doble pulsacion bloquea envios simultaneos y cambio de sesion descarta respuestas pendientes', () async {
      String? usuarioActivo = 'usr-pac-1';
      final completerListado = Completer<dynamic>();
      final completerEnvio = Completer<dynamic>();
      var llamadasEnvio = 0;

      final servicio = ServicioCalificacionesPaciente(
        lectorUsuarioActualId: () => usuarioActivo,
        ejecutorRpc: (nombre, [parametros]) async {
          if (nombre == 'listar_calificaciones_paciente_propias') {
            if (!completerListado.isCompleted) {
              return completerListado.future;
            }
            return <Map<String, dynamic>>[
              <String, dynamic>{
                'id_profesional': 'prof-1',
                'id_ultima_cita': null,
                'estrellas': null,
                'actualizado_en': null,
                'citas_calificables': <String>['cita-1'],
              },
            ];
          }
          if (nombre == 'calificar_cita_profesional') {
            llamadasEnvio++;
            return completerEnvio.future;
          }
          return const <dynamic>[];
        },
      );

      final controlador = ControladorCalificacionesPaciente(servicio: servicio);

      // 1. Inicia carga en usr-pac-1 y cambia a usr-pac-2 antes de responder
      final cargaAntigua = controlador.cargarCalificacionesPropias();
      usuarioActivo = 'usr-pac-2';
      controlador.sincronizarSesion();

      completerListado.complete(<Map<String, dynamic>>[
        <String, dynamic>{
          'id_profesional': 'prof-1',
          'id_ultima_cita': 'cita-ajena',
          'estrellas': 2,
          'actualizado_en': '2026-11-16T15:00:00Z',
          'citas_calificables': <String>['cita-ajena'],
        },
      ]);
      await cargaAntigua;

      // No debe contaminar la sesion de usr-pac-2
      expect(controlador.calificacionDeProfesional('prof-1'), isNull);
      expect(
        controlador.esCitaCalificable(
          CitaPaciente(
            idCita: 'cita-ajena',
            idPaciente: 'pac-1',
            idProfesional: 'prof-1',
            idDisponibilidad: 'disp-1',
            nombreProfesional: 'Lucia',
            especialidadProfesional: 'Psicología',
            modalidadProfesional: 'Presencial',
            direccionConsultorio: '',
            fecha: DateTime(2026, 11, 10),
            horaInicio: '09:00',
            horaFin: '10:00',
            estado: 'finalizada',
          ),
        ),
        isFalse,
      );

      // 2. Doble pulsacion en enviarCalificacion ejecuta solo una RPC
      final envioA = controlador.enviarCalificacion(
        idCita: 'cita-1',
        estrellas: 5,
      );
      final envioB = controlador.enviarCalificacion(
        idCita: 'cita-1',
        estrellas: 3,
      );
      expect(controlador.estaEnviando, isTrue);
      expect(await envioB, isNull);
      expect(llamadasEnvio, equals(1));

      completerEnvio.complete(<String, dynamic>{
        'id_calificacion': 'cal-1',
        'id_profesional': 'prof-1',
        'id_cita': 'cita-1',
        'estrellas': 5,
        'actualizada': false,
      });
      final resultado = await envioA;
      expect(resultado, isNotNull);
      expect(resultado!.estrellas, equals(5));
    });

    testWidgets(
      'Filtro Por calificar encuentra citas mas alla de paginacion, ordena por finalizadaEn, maneja Ahora no, error y vacio',
      (tester) async {
        final filas = List<Map<String, dynamic>>.generate(7, (indice) {
          final numero = indice + 1;
          return <String, dynamic>{
            'id_cita': 'cita-$numero',
            'id_paciente': 'pac-1',
            'id_profesional': 'prof-$numero',
            'id_disponibilidad': 'disp-$numero',
            'nombre_profesional': 'Profesional $numero',
            'especialidad_profesional': 'Psicología Clínica',
            'modalidad_profesional': 'Presencial',
            'direccion_consultorio': 'Consultorio $numero',
            'fecha': '2026-11-${(15 - indice).toString().padLeft(2, '0')}',
            'hora_inicio': '09:00',
            'hora_fin': '10:00',
            'estado': 'finalizada',
            'finalizada_en': indice == 6
                ? '2026-11-16T14:30:00Z'
                : '2026-11-10T10:00:00Z',
          };
        });

        var calificables = <String>['cita-7', 'cita-2'];
        var fallarCalificaciones = false;

        final servicioCalificaciones = ServicioCalificacionesPaciente(
          lectorUsuarioActualId: () => 'usr-pac-1',
          ejecutorRpc: (nombre, [parametros]) async {
            if (nombre == 'listar_calificaciones_paciente_propias') {
              if (fallarCalificaciones) {
                throw Exception('Fallo de red');
              }
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_profesional': 'prof-7',
                  'id_ultima_cita': null,
                  'estrellas': null,
                  'actualizado_en': null,
                  'citas_calificables': calificables
                      .where((id) => id == 'cita-7')
                      .toList(),
                },
                <String, dynamic>{
                  'id_profesional': 'prof-2',
                  'id_ultima_cita': null,
                  'estrellas': null,
                  'actualizado_en': null,
                  'citas_calificables': calificables
                      .where((id) => id == 'cita-2')
                      .toList(),
                },
              ];
            }
            if (nombre == 'calificar_cita_profesional') {
              final idCita = parametros?['p_id_cita']?.toString() ?? '';
              calificables.remove(idCita);
              return <String, dynamic>{
                'id_calificacion': 'cal-nueva',
                'id_profesional': 'prof-7',
                'id_cita': idCita,
                'estrellas': 5,
                'actualizada': false,
              };
            }
            return const <dynamic>[];
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaMisCitasPaciente(
              servicioCitas: crearServicioCitas(filas: filas),
              servicioCalificaciones: servicioCalificaciones,
              seccionInicial: SeccionMisCitas.historial,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // En "Todas" (paginado a 5 inicialmente), cita-7 (indice 6) no esta visible aun
        expect(find.text('Profesional 7'), findsNothing);

        // Cambiar a filtro "Por calificar" en la hoja de filtros busca sobre TODAS las citas y ordena por finalizadaEn desc
        await tester.tap(
          find.byKey(const Key('botonAbrirFiltrosHistorialPaciente')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('opcionFiltroHistorial_porCalificar')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonAplicarFiltrosHistorial')));
        await tester.pumpAndSettle();

        expect(find.text('Profesional 7'), findsOneWidget);
        expect(find.text('Profesional 2'), findsOneWidget);
        expect(find.text('Profesional 1'), findsNothing);

        // Verifica orden: Profesional 7 (finalizadaEn 16 nov) aparece antes que Profesional 2 (10 nov)
        final top7 = tester.getTopLeft(find.text('Profesional 7')).dy;
        final top2 = tester.getTopLeft(find.text('Profesional 2')).dy;
        expect(top7, lessThan(top2));

        // Abrir dialogo y pulsar "Ahora no" conserva elegibilidad
        await tester.ensureVisible(
          find.byKey(const Key('botonCalificarAtencion_cita-7')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('botonCalificarAtencion_cita-7')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ahora no'));
        await tester.pumpAndSettle();
        expect(find.text('Profesional 7'), findsOneWidget);

        // Enviar calificacion en cita-7 la retira de "Por calificar"
        await tester.ensureVisible(
          find.byKey(const Key('botonCalificarAtencion_cita-7')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('botonCalificarAtencion_cita-7')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('estrellaCalificacion_5')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonEnviarCalificacion')));
        await tester.pumpAndSettle();

        expect(find.text('Profesional 7'), findsNothing);
        expect(find.text('Profesional 2'), findsOneWidget);

        // Simular error de carga en "Por calificar" -> muestra aviso y reintento
        fallarCalificaciones = true;
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaMisCitasPaciente(
              key: const Key('misCitas_error'),
              servicioCitas: crearServicioCitas(filas: filas),
              servicioCalificaciones: servicioCalificaciones,
              seccionInicial: SeccionMisCitas.historial,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('botonAbrirFiltrosHistorialPaciente')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('opcionFiltroHistorial_porCalificar')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonAplicarFiltrosHistorial')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('avisoErrorCalificacionesPaciente')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonReintentarCalificacionesPaciente')),
          findsOneWidget,
        );

        // Reintentar con lista vacia -> muestra "No tienes atenciones por calificar"
        fallarCalificaciones = false;
        calificables = <String>[];
        await tester.tap(
          find.byKey(const Key('botonReintentarCalificacionesPaciente')),
        );
        await tester.pumpAndSettle();

        expect(find.text('No tienes atenciones por calificar'), findsOneWidget);
      },
    );

    testWidgets(
      'Apertura desde notificacion abre dialogo una sola vez, detecta cita ya calificada o no disponible y guarda destino pendiente sin sesion',
      (tester) async {
        // 1. Destino pendiente sin sesion
        final destino = DestinoNotificacionPush.desdeMapa(<String, dynamic>{
          'tipo_evento': 'cita_finalizada_calificar',
          'id_cita': 'cita-elegible',
        });
        expect(destino.ruta, equals('calificar_atencion'));
        ServicioNotificacionesPush.instancia.guardarDestinoPendienteInicio(
          destino,
        );
        final tomado = ServicioNotificacionesPush.instancia
            .tomarDestinoPendienteInicio();
        expect(tomado?.idCita, equals('cita-elegible'));
        expect(
          ServicioNotificacionesPush.instancia.tomarDestinoPendienteInicio(),
          isNull,
        );

        final filas = <Map<String, dynamic>>[
          <String, dynamic>{
            'id_cita': 'cita-elegible',
            'id_paciente': 'pac-1',
            'id_profesional': 'prof-1',
            'id_disponibilidad': 'disp-1',
            'nombre_profesional': 'Dra. Ana Torres',
            'especialidad_profesional': 'Psicología',
            'modalidad_profesional': 'Presencial',
            'direccion_consultorio': 'Consultorio 1',
            'fecha': '2026-11-15',
            'hora_inicio': '09:00',
            'hora_fin': '10:00',
            'estado': 'finalizada',
            'finalizada_en': '2026-11-15T15:00:00Z',
          },
          <String, dynamic>{
            'id_cita': 'cita-ya-calificada',
            'id_paciente': 'pac-1',
            'id_profesional': 'prof-2',
            'id_disponibilidad': 'disp-2',
            'nombre_profesional': 'Dr. Luis Vega',
            'especialidad_profesional': 'Psicología',
            'modalidad_profesional': 'Virtual',
            'direccion_consultorio': '',
            'fecha': '2026-11-12',
            'hora_inicio': '09:00',
            'hora_fin': '10:00',
            'estado': 'finalizada',
            'finalizada_en': '2026-11-12T15:00:00Z',
          },
        ];

        final servicioCalificaciones = ServicioCalificacionesPaciente(
          lectorUsuarioActualId: () => 'usr-pac-1',
          ejecutorRpc: (nombre, [parametros]) async {
            if (nombre == 'listar_calificaciones_paciente_propias') {
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_profesional': 'prof-1',
                  'id_ultima_cita': null,
                  'estrellas': null,
                  'actualizado_en': null,
                  'citas_calificables': <String>['cita-elegible'],
                },
                <String, dynamic>{
                  'id_profesional': 'prof-2',
                  'id_ultima_cita': 'cita-ya-calificada',
                  'estrellas': 5,
                  'actualizado_en': '2026-11-13T10:00:00Z',
                  'citas_calificables': const <String>[],
                },
              ];
            }
            return const <dynamic>[];
          },
        );

        // 2. Cita elegible -> abre dialogo directo una sola vez
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaMisCitasPaciente(
              key: const Key('misCitas_notif_1'),
              servicioCitas: crearServicioCitas(filas: filas),
              servicioCalificaciones: servicioCalificaciones,
              seccionInicial: SeccionMisCitas.historial,
              idCitaCalificarInicial: 'cita-elegible',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('dialogoCalificarAtencion')),
          findsOneWidget,
        );
        await tester.tap(find.text('Ahora no'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('dialogoCalificarAtencion')), findsNothing);

        // 3. Cita ya calificada -> muestra aviso y no abre dialogo
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaMisCitasPaciente(
              key: const Key('misCitas_notif_2'),
              servicioCitas: crearServicioCitas(filas: filas),
              servicioCalificaciones: servicioCalificaciones,
              seccionInicial: SeccionMisCitas.historial,
              idCitaCalificarInicial: 'cita-ya-calificada',
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byKey(const Key('dialogoCalificarAtencion')), findsNothing);
        expect(find.text('Esta atención ya fue calificada'), findsOneWidget);

        // 4. Cita inexistente / de otro usuario -> aviso sin abrir dialogo
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaMisCitasPaciente(
              key: const Key('misCitas_notif_3'),
              servicioCitas: crearServicioCitas(filas: filas),
              servicioCalificaciones: servicioCalificaciones,
              seccionInicial: SeccionMisCitas.historial,
              idCitaCalificarInicial: 'cita-ajena',
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byKey(const Key('dialogoCalificarAtencion')), findsNothing);
        expect(
          find.text('No encontramos esa atención en tu cuenta.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Filtros Todas / Por calificar y recuadro Tu calificacion del profesional reaccionan inmediatamente a los 4 temas',
      (tester) async {
        addTearDown(() {
          ControladorTemaPsicobloom.instancia.value =
              TemaAparienciaPsicobloom.clasico;
        });

        final filas = <Map<String, dynamic>>[
          <String, dynamic>{
            'id_cita': 'cita-tema-1',
            'id_paciente': 'pac-1',
            'id_profesional': 'prof-1',
            'id_disponibilidad': 'disp-1',
            'nombre_profesional': 'Dra. Ana Torres',
            'especialidad_profesional': 'Psicología',
            'modalidad_profesional': 'Presencial',
            'direccion_consultorio': 'Consultorio 1',
            'fecha': '2026-11-15',
            'hora_inicio': '09:00',
            'hora_fin': '10:00',
            'estado': 'finalizada',
            'finalizada_en': '2026-11-15T15:00:00Z',
          },
        ];

        final servicioCalificaciones = ServicioCalificacionesPaciente(
          lectorUsuarioActualId: () => 'usr-pac-1',
          ejecutorRpc: (nombre, [parametros]) async {
            if (nombre == 'listar_calificaciones_paciente_propias') {
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_profesional': 'prof-1',
                  'id_ultima_cita': 'cita-tema-0',
                  'estrellas': 5,
                  'actualizado_en': '2026-11-10T10:00:00Z',
                  'citas_calificables': <String>['cita-tema-1'],
                },
              ];
            }
            return const <dynamic>[];
          },
        );

        await tester.pumpWidget(
          ValueListenableBuilder<TemaAparienciaPsicobloom>(
            valueListenable: ControladorTemaPsicobloom.instancia,
            builder: (context, apariencia, _) {
              return MaterialApp(
                theme: TemaPsicobloom.obtenerTemaPorApariencia(apariencia),
                home: PantallaMisCitasPaciente(
                  key: const Key('misCitas_temas'),
                  servicioCitas: crearServicioCitas(filas: filas),
                  servicioCalificaciones: servicioCalificaciones,
                  seccionInicial: SeccionMisCitas.historial,
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        for (final apariencia in TemaAparienciaPsicobloom.values) {
          ControladorTemaPsicobloom.instancia.value = apariencia;
          await tester.pumpAndSettle();

          final paletaEsperada = PaletaPsicobloom.porApariencia(apariencia);

          final chipTodas = tester.widget<ChoiceChip>(
            find.byKey(const Key('filtroHistorialTodas')),
          );
          expect(
            chipTodas.selectedColor,
            equals(paletaEsperada.colorPrincipal),
          );
          expect(
            find.byKey(const Key('botonAbrirFiltrosHistorialPaciente')),
            findsOneWidget,
          );

          final recuadroCalif = tester.widget<Container>(
            find.byKey(const Key('calificacionVigenteProfesional_cita-tema-1')),
          );
          final decoracion = recuadroCalif.decoration! as BoxDecoration;
          expect(
            decoracion.color,
            equals(paletaEsperada.colorLavanda.withValues(alpha: 0.5)),
          );
          final textoCalif = tester.widget<Text>(
            find.descendant(
              of: find.byKey(
                const Key('calificacionVigenteProfesional_cita-tema-1'),
              ),
              matching: find.byType(Text),
            ),
          );
          expect(
            textoCalif.style?.color,
            equals(paletaEsperada.colorPrincipalOscuro),
          );
        }
      },
    );
  });
}
