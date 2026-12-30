import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/paciente/componentes/navegacion_lateral_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_inicio_paciente.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_inicio_profesional.dart';
import 'package:boom/nucleo/componentes/boton_mensajes_barra.dart';
import 'package:boom/nucleo/componentes/hoja_detalle_adelanto_cita.dart';
import 'package:boom/nucleo/componentes/hoja_historial_notificaciones.dart';
import 'package:boom/nucleo/componentes/hoja_notificaciones_sistema.dart';
import 'package:boom/nucleo/componentes/pantalla_gestion_cancelacion_cita.dart';
import 'package:boom/nucleo/controladores/controlador_conversacion_chat.dart';
import 'package:boom/nucleo/modelos/chat_mensajeria.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_cancelaciones_citas.dart';
import 'package:boom/nucleo/servicios/servicio_chat.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_push.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_bandeja_chat.dart';
import 'package:boom/nucleo/vistas/pantalla_conversacion_chat.dart';

Map<String, dynamic> _crearConvMapa({
  required String id,
  String nombre = 'Dra. Ana Pérez',
  String? foto,
  String? ultimoMensaje = 'Hola, gracias por escribir.',
  String ultimoMensajeEn = '2026-12-29T16:30:00Z',
  int noLeidos = 0,
  bool puedeEnviar = true,
}) {
  return <String, dynamic>{
    'id_conversacion': id,
    'id_paciente': 'pac-1',
    'id_profesional': 'prof-1',
    'id_otro_usuario': 'usr-otro-1',
    'nombre_otro_usuario': nombre,
    'foto_otro_usuario': foto,
    'ultimo_mensaje': ultimoMensaje,
    'ultimo_mensaje_en': ultimoMensajeEn,
    'no_leidos': noLeidos,
    'creado_en': '2026-12-29T15:00:00Z',
    'actualizado_en': ultimoMensajeEn,
    'puede_enviar': puedeEnviar,
  };
}

Map<String, dynamic> _crearMsgMapa({
  required String id,
  required String idConversacion,
  required String contenido,
  required bool esPropio,
  String? idCita,
  String creadoEn = '2026-12-29T16:30:00Z',
  String? leidoEn,
}) {
  return <String, dynamic>{
    'id_mensaje': id,
    'id_conversacion': idConversacion,
    'id_remitente': esPropio ? 'usr-propio' : 'usr-otro',
    'contenido': contenido,
    'id_cita': idCita,
    'creado_en': creadoEn,
    'leido_en': leidoEn,
    'es_propio': esPropio,
  };
}

void main() {
  setUp(() {
    ServicioChat.contadorNoLeidos.value = 0;
    NavegacionLateralPaciente.contadorNoLeidas.value = 0;
    HojaDetalleAdelantoCita.limpiarPendientesParaPruebas();
  });

  group('Etapa 5 - Servicio RPC, modelos y validaciones del chat', () {
    test('abrir_conversacion_propia, listar_conversaciones_propias y contar_mensajes_no_leidos_propios usan parametros exactos', () async {
      final llamadas = <Map<String, dynamic>>[];
      final servicio = ServicioChat(
        ejecutorRpc: (nombre, {parametros}) async {
          llamadas.add(<String, dynamic>{'rpc': nombre, 'params': parametros});
          switch (nombre) {
            case 'abrir_conversacion_propia':
              return 'conv-cita-cancelada';
            case 'listar_conversaciones_propias':
              return <Map<String, dynamic>>[
                _crearConvMapa(id: 'conv-1', noLeidos: 3, puedeEnviar: false),
              ];
            case 'contar_mensajes_no_leidos_propios':
              return 7;
            default:
              return null;
          }
        },
      );

      final idConv = await servicio.abrirConversacionPropia('cita-canc-1');
      expect(idConv, 'conv-cita-cancelada');

      final lista = await servicio.listarConversacionesPropias(
        limite: 150,
        offset: -5,
      );
      expect(lista.length, 1);
      expect(lista.first.idConversacion, 'conv-1');
      expect(lista.first.noLeidos, 3);
      expect(lista.first.puedeEnviar, isFalse);

      final noLeidos = await servicio.contarMensajesNoLeidosPropios();
      expect(noLeidos, 7);

      expect(llamadas[0]['rpc'], 'abrir_conversacion_propia');
      expect(llamadas[0]['params'], equals({'p_id_cita': 'cita-canc-1'}));
      expect(llamadas[1]['rpc'], 'listar_conversaciones_propias');
      expect(llamadas[1]['params'], equals({'p_limite': 100, 'p_offset': 0}));
      expect(llamadas[2]['rpc'], 'contar_mensajes_no_leidos_propios');
      expect(llamadas[2]['params'], isNull);
    });

    test('enviar_mensaje_propio valida vacio/2000 caracteres y nunca envia id_remitente', () async {
      Map<String, dynamic>? paramsEnviados;
      final servicio = ServicioChat(
        ejecutorRpc: (nombre, {parametros}) async {
          if (nombre == 'enviar_mensaje_propio') {
            paramsEnviados = parametros;
            return <Map<String, dynamic>>[
              _crearMsgMapa(
                id: 'm-nuevo',
                idConversacion: 'conv-1',
                contenido: parametros?['p_contenido'] as String? ?? '',
                esPropio: true,
                idCita: parametros?['p_id_cita'] as String?,
              ),
            ];
          }
          return null;
        },
      );

      expect(
        () => servicio.enviarMensajePropio(
          idConversacion: 'conv-1',
          contenido: '   ',
          claveIdempotencia: 'k1',
        ),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => servicio.enviarMensajePropio(
          idConversacion: 'conv-1',
          contenido: 'a' * 2001,
          claveIdempotencia: 'k2',
        ),
        throwsA(isA<FormatException>()),
      );

      final enviado = await servicio.enviarMensajePropio(
        idConversacion: 'conv-1',
        contenido: '  Hola doctora  ',
        claveIdempotencia: 'clave-abc',
        idCita: 'cita-9',
      );
      expect(enviado.idMensaje, 'm-nuevo');
      expect(enviado.esPropio, isTrue);
      expect(paramsEnviados, isNotNull);
      expect(paramsEnviados!.containsKey('p_id_remitente'), isFalse);
      expect(paramsEnviados!.containsKey('id_remitente'), isFalse);
      expect(
        paramsEnviados,
        equals(<String, dynamic>{
          'p_id_conversacion': 'conv-1',
          'p_contenido': 'Hola doctora',
          'p_clave_idempotencia': 'clave-abc',
          'p_id_cita': 'cita-9',
        }),
      );
    });

    test('controlador conserva misma clave de idempotencia ante error de red y pagina mensajes anteriores con p_antes_de', () async {
      final clavesRecibidas = <String>[];
      final antesDeRecibidos = <String?>[];
      var fallarPrimerEnvio = true;
      var conteoNoLeidos = 2;

      final servicio = ServicioChat(
        ejecutorRpc: (nombre, {parametros}) async {
          if (nombre == 'listar_mensajes_conversacion_propia') {
            final antesDe = parametros?['p_antes_de'] as String?;
            antesDeRecibidos.add(antesDe);
            if (antesDe == null) {
              // Orden descendente (mas reciente primero)
              return <Map<String, dynamic>>[
                _crearMsgMapa(
                  id: 'm-3',
                  idConversacion: 'conv-1',
                  contenido: 'Mensaje 3',
                  esPropio: false,
                  creadoEn: '2026-12-29T16:32:00Z',
                ),
                _crearMsgMapa(
                  id: 'm-2',
                  idConversacion: 'conv-1',
                  contenido: 'Mensaje 2',
                  esPropio: true,
                  creadoEn: '2026-12-29T16:31:00Z',
                ),
              ];
            }
            return <Map<String, dynamic>>[
              _crearMsgMapa(
                id: 'm-1',
                idConversacion: 'conv-1',
                contenido: 'Mensaje 1 antiguo',
                esPropio: false,
                creadoEn: '2026-12-29T16:30:00Z',
              ),
            ];
          }
          if (nombre == 'enviar_mensaje_propio') {
            final clave = parametros?['p_clave_idempotencia'] as String;
            clavesRecibidas.add(clave);
            if (fallarPrimerEnvio) {
              fallarPrimerEnvio = false;
              throw Exception('SocketException: Failed host lookup');
            }
            return <Map<String, dynamic>>[
              _crearMsgMapa(
                id: 'm-4',
                idConversacion: 'conv-1',
                contenido: parametros?['p_contenido'] as String,
                esPropio: true,
                creadoEn: '2026-12-29T16:33:00Z',
              ),
            ];
          }
          if (nombre == 'marcar_mensajes_leidos_propios') {
            conteoNoLeidos = 0;
            return 1;
          }
          if (nombre == 'contar_mensajes_no_leidos_propios') {
            return conteoNoLeidos;
          }
          return <Map<String, dynamic>>[];
        },
      );

      final controlador = ControladorConversacionChat(
        idConversacion: 'conv-1',
        servicio: servicio,
        tamanoPagina: 2,
        intervaloConsultaPeriodica: Duration.zero,
      );
      addTearDown(controlador.dispose);

      await controlador.cargarMensajes();
      expect(
        controlador.mensajes.map((m) => m.idMensaje).toList(),
        equals(<String>['m-2', 'm-3']),
      );
      expect(controlador.hayMensajesAnteriores, isTrue);

      // Pagina anteriores usando el id mas antiguo cargado ("m-2")
      await controlador.cargarMensajesAnteriores();
      expect(antesDeRecibidos.last, 'm-2');
      expect(
        controlador.mensajes.map((m) => m.idMensaje).toList(),
        equals(<String>['m-1', 'm-2', 'm-3']),
      );

      // Primer envio falla por red y conserva la clave
      final primero = await controlador.enviarMensaje('Hola de nuevo');
      expect(primero, isFalse);
      expect(controlador.mensajeErrorEnvio, contains('Sin conexión'));
      expect(clavesRecibidas.length, 1);

      // Reintento del mismo texto reutiliza exactamente la misma clave
      final segundo = await controlador.enviarMensaje('Hola de nuevo');
      expect(segundo, isTrue);
      expect(clavesRecibidas.length, 2);
      expect(clavesRecibidas[0], equals(clavesRecibidas[1]));
      expect(controlador.mensajes.where((m) => m.idMensaje == 'm-4').length, 1);
    });

    test('DestinoNotificacionPush reconoce id_conversacion, id_mensaje y rutas chat/mensaje', () {
      final destinoChat = DestinoNotificacionPush.desdeMapa(<String, dynamic>{
        'tipo_evento': 'nuevo_mensaje',
        'ruta': 'chat',
        'id_conversacion': 'conv-xyz',
        'id_mensaje': 'msg-123',
      });
      expect(destinoChat.esDestinoChat, isTrue);
      expect(destinoChat.idConversacion, 'conv-xyz');
      expect(destinoChat.idMensaje, 'msg-123');

      final destinoMensaje = DestinoNotificacionPush.desdeMapa(
        <String, dynamic>{'ruta': 'mensaje', 'id_conversacion': 'conv-abc'},
      );
      expect(destinoMensaje.esDestinoChat, isTrue);
      expect(destinoMensaje.idConversacion, 'conv-abc');

      final notif = NotificacionSistema.desdeMapa(<String, dynamic>{
        'id_evento': 'ev-msg-1',
        'tipo_evento': 'nuevo_mensaje',
        'titulo': 'Nuevo mensaje',
        'cuerpo': 'Tienes un nuevo mensaje en PsicoBloom.',
        'datos_json': <String, dynamic>{
          'tipo_evento': 'nuevo_mensaje',
          'ruta': 'chat',
          'id_conversacion': 'conv-xyz',
          'id_mensaje': 'msg-123',
        },
      });
      expect(notif.categoria, 'mensaje');
      expect(notif.destino.idConversacion, 'conv-xyz');
      expect(notif.destino.idMensaje, 'msg-123');
    });

    test('formateo de hora y fecha usa America/Guayaquil (UTC-5)', () {
      // 2026-12-29T16:30:00Z == 11:30 en Ecuador
      expect(
        formatearHoraMensajeEcuador(DateTime.utc(2026, 12, 29, 16, 30)),
        '11:30',
      );
      expect(
        formatearFechaListaConversacionEcuador(
          DateTime.utc(2026, 12, 29, 16, 30),
          referenciaActual: DateTime.utc(2026, 12, 29, 18, 0),
        ),
        '11:30',
      );
      expect(
        formatearFechaListaConversacionEcuador(
          DateTime.utc(2026, 12, 28, 16, 30),
          referenciaActual: DateTime.utc(2026, 12, 29, 18, 0),
        ),
        'Ayer',
      );
    });
  });

  group('Etapa 5 - UI bandeja, conversacion, contadores e integraciones', () {
    testWidgets(
      'contadores independientes de mensajes y notificaciones se muestran juntos en Paciente y Profesional',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final servicioChat = ServicioChat(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'contar_mensajes_no_leidos_propios') return 4;
            if (nombre == 'listar_conversaciones_propias') {
              return <Map<String, dynamic>>[
                _crearConvMapa(id: 'conv-1', noLeidos: 4),
              ];
            }
            return null;
          },
        );
        final servicioNotif = ServicioNotificacionesSistema(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'contar_notificaciones_no_leidas_propias') return 2;
            return <Map<String, dynamic>>[];
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioPaciente(
              nombrePaciente: 'María',
              servicioChat: servicioChat,
              servicioNotificaciones: servicioNotif,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('badgeMensajesPaciente')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('badgeMensajesPaciente')),
            matching: find.text('4'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('badgeNotificacionesPaciente')),
            matching: find.text('2'),
          ),
          findsOneWidget,
        );

        // Abre la bandeja desde el icono de mensajes
        await tester.tap(find.byKey(const Key('botonMensajesPaciente')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pantallaBandejaChat')), findsOneWidget);
        expect(find.text('Dra. Ana Pérez'), findsOneWidget);
        expect(
          find.byKey(const Key('badgeNoLeidosConversacion_conv-1')),
          findsOneWidget,
        );

        // Verifica el icono independiente en Profesional
        await tester.pumpWidget(
          MaterialApp(
            key: const ValueKey('appProfesionalPruebaChat'),
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioProfesional(
              perfilInicial: const PerfilUsuario(
                id: 'prof-1',
                nombre: 'Carlos',
                apellido: 'Mendoza',
                correo: 'carlos@psicobloom.ec',
                rol: 'profesional',
                aprobacion: 'aprobado',
                cuentaActiva: true,
              ),
              servicioChat: servicioChat,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('botonMensajesProfesional')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('badgeMensajesProfesional')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'conversacion posiciona burbujas por es_propio, marca leidos, evita doble envio y bloquea envio cuando puede_enviar es falso',
      (tester) async {
        final llamadasEnvio = <Map<String, dynamic>>[];
        final llamadasLeido = <Map<String, dynamic>>[];
        final completerEnvio = Completer<List<Map<String, dynamic>>>();
        var envioBloqueado = true;

        final servicio = ServicioChat(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'listar_mensajes_conversacion_propia') {
              return <Map<String, dynamic>>[
                _crearMsgMapa(
                  id: 'm-rec',
                  idConversacion: 'conv-ui',
                  contenido: 'Mensaje recibido del profesional',
                  esPropio: false,
                  creadoEn: '2026-12-29T16:31:00Z',
                ),
                _crearMsgMapa(
                  id: 'm-mio',
                  idConversacion: 'conv-ui',
                  contenido: 'Mi mensaje enviado',
                  esPropio: true,
                  creadoEn: '2026-12-29T16:30:00Z',
                  leidoEn: '2026-12-29T16:30:30Z',
                ),
              ];
            }
            if (nombre == 'marcar_mensajes_leidos_propios') {
              llamadasLeido.add(Map<String, dynamic>.from(parametros!));
              return 1;
            }
            if (nombre == 'enviar_mensaje_propio') {
              llamadasEnvio.add(Map<String, dynamic>.from(parametros!));
              if (envioBloqueado) {
                return completerEnvio.future;
              }
              return <Map<String, dynamic>>[
                _crearMsgMapa(
                  id: 'm-new',
                  idConversacion: 'conv-ui',
                  contenido: parametros['p_contenido'] as String,
                  esPropio: true,
                ),
              ];
            }
            if (nombre == 'contar_mensajes_no_leidos_propios') return 0;
            return <Map<String, dynamic>>[];
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaConversacionChat(
              idConversacion: 'conv-ui',
              conversacionInicial: ConversacionChat.desdeMapa(
                _crearConvMapa(id: 'conv-ui', puedeEnviar: true),
              ),
              servicioChat: servicio,
              intervaloConsultaPeriodica: Duration.zero,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Verifica alineacion por es_propio
        final alignMio = tester.widget<Align>(
          find.byKey(const Key('burbujaMensajeChat_m-mio')),
        );
        final alignRec = tester.widget<Align>(
          find.byKey(const Key('burbujaMensajeChat_m-rec')),
        );
        expect(alignMio.alignment, Alignment.centerRight);
        expect(alignRec.alignment, Alignment.centerLeft);

        // Marca leidos enviando el id del mensaje mas reciente visualizado ("m-rec")
        expect(
          llamadasLeido.first,
          equals(<String, dynamic>{
            'p_id_conversacion': 'conv-ui',
            'p_hasta_id_mensaje': 'm-rec',
          }),
        );

        // Evita doble pulsacion mientras el envio esta en curso
        await tester.enterText(
          find.byKey(const Key('campoMensajeChat')),
          'Texto de prueba',
        );
        await tester.tap(find.byKey(const Key('botonEnviarMensajeChat')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('botonEnviarMensajeChat')));
        await tester.pump();
        expect(llamadasEnvio.length, 1);

        envioBloqueado = false;
        completerEnvio.complete(<Map<String, dynamic>>[
          _crearMsgMapa(
            id: 'm-new',
            idConversacion: 'conv-ui',
            contenido: 'Texto de prueba',
            esPropio: true,
          ),
        ]);
        await tester.pumpAndSettle();
        expect(find.text('Texto de prueba'), findsOneWidget);

        // Verifica bloqueo cuando puede_enviar == false
        await tester.pumpWidget(
          MaterialApp(
            key: const ValueKey('appSoloLecturaChat'),
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaConversacionChat(
              key: const ValueKey('conv-ro'),
              idConversacion: 'conv-ro',
              conversacionInicial: ConversacionChat.desdeMapa(
                _crearConvMapa(id: 'conv-ro', puedeEnviar: false),
              ),
              servicioChat: servicio,
              intervaloConsultaPeriodica: Duration.zero,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('avisoSoloLecturaChat')), findsOneWidget);
        expect(find.byKey(const Key('campoMensajeChat')), findsNothing);
        expect(find.byKey(const Key('botonEnviarMensajeChat')), findsNothing);
        expect(find.text('Mensaje recibido del profesional'), findsOneWidget);
      },
    );

    testWidgets('bandeja maneja perdida de conexion y permite reintentar', (
      tester,
    ) async {
      var fallar = true;
      final servicio = ServicioChat(
        ejecutorRpc: (nombre, {parametros}) async {
          if (nombre == 'listar_conversaciones_propias') {
            if (fallar) {
              throw Exception('SocketException: timeout');
            }
            return <Map<String, dynamic>>[
              _crearConvMapa(id: 'conv-ok', nombre: 'Dr. Luis Vega'),
            ];
          }
          if (nombre == 'contar_mensajes_no_leidos_propios') return 0;
          return null;
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaBandejaChat(
            servicioChat: servicio,
            intervaloConsultaPeriodica: Duration.zero,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Sin conexión'), findsOneWidget);
      fallar = false;
      await tester.tap(find.byKey(const Key('botonReintentarBandejaChat')));
      await tester.pumpAndSettle();
      expect(find.text('Dr. Luis Vega'), findsOneWidget);
    });

    testWidgets(
      'tras cancelar una cita, "Enviar mensaje" precarga el borrador editable sin enviar automaticamente',
      (tester) async {
        var mensajesEnviados = 0;
        final servicioChat = ServicioChat(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'abrir_conversacion_propia') {
              expect(parametros?['p_id_cita'], 'cita-canc-99');
              return 'conv-canc-99';
            }
            if (nombre == 'listar_mensajes_conversacion_propia') {
              return <Map<String, dynamic>>[];
            }
            if (nombre == 'enviar_mensaje_propio') {
              mensajesEnviados++;
              return <Map<String, dynamic>>[];
            }
            if (nombre == 'listar_conversaciones_propias') {
              return <Map<String, dynamic>>[_crearConvMapa(id: 'conv-canc-99')];
            }
            return 0;
          },
        );

        final servicioCancelaciones = ServicioCancelacionesCitas(
          lectorUsuarioActualId: () => 'pac-1',
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'obtener_gestion_cancelacion') {
              return <String, dynamic>{
                'id_cita': 'cita-canc-99',
                'rol': 'paciente',
                'estado_cita': 'cancelada',
                'estado_pago': 'no_reportado',
                'estado_devolucion': 'no_aplica',
                'puede_cancelar': false,
                'corresponde_devolucion': false,
                'puede_revisar_pago': false,
                'puede_registrar_devolucion': false,
                'cancelada_en': '2026-12-29T16:00:00Z',
                'monto_adelanto': 5.0,
                'moneda': 'USD',
                'eventos': <Map<String, dynamic>>[],
              };
            }
            return null;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaGestionCancelacionCita(
              idCita: 'cita-canc-99',
              modo: ModoGestionReserva.cancelar,
              servicio: servicioCancelaciones,
              servicioChat: servicioChat,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Se conserva eliminado el enlace "Ver historial de la reserva" en paciente
        expect(find.text('Ver historial de la reserva'), findsNothing);

        await tester.tap(
          find.byKey(const Key('botonEnviarMensajeTrasCancelacion')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('pantallaConversacionChat')),
          findsOneWidget,
        );
        final campo = tester.widget<TextField>(
          find.byKey(const Key('campoMensajeChat')),
        );
        expect(
          campo.controller?.text,
          BorradoresMensajeChat.trasCancelacionCita,
        );
        expect(mensajesEnviados, 0);
      },
    );

    testWidgets(
      'tras reportar incidencia de pago, "Enviar mensaje" precarga el borrador editable sin enviar automaticamente ni alterar estado',
      (tester) async {
        var mensajesEnviados = 0;
        final servicioChat = ServicioChat(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'abrir_conversacion_propia') {
              expect(parametros?['p_id_cita'], 'cita-inc-77');
              return 'conv-inc-77';
            }
            if (nombre == 'listar_mensajes_conversacion_propia') {
              return <Map<String, dynamic>>[];
            }
            if (nombre == 'enviar_mensaje_propio') {
              mensajesEnviados++;
              return <Map<String, dynamic>>[];
            }
            if (nombre == 'listar_conversaciones_propias') {
              return <Map<String, dynamic>>[_crearConvMapa(id: 'conv-inc-77')];
            }
            return 0;
          },
        );

        final servicioAdelantos = ServicioAdelantosCitas(
          lectorUsuarioActualId: () => 'pac-1',
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'obtener_detalle_adelanto_cita') {
              return <String, dynamic>{
                'id_cita': 'cita-inc-77',
                'rol': 'paciente',
                'estado_cita': 'pendiente',
                'estado_adelanto': 'incidencia_pago',
                'precio_consulta': 30.0,
                'monto_adelanto': 10.0,
                'saldo_despues_adelanto': 20.0,
                'moneda': 'USD',
                'condiciones_aceptadas': 'Condiciones aceptadas.',
                'incidencias': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id_incidencia': 'inc-1',
                    'detalle': 'No cargó la foto del comprobante.',
                    'estado_incidencia': 'pendiente_revision',
                    'horario_ya_liberado': false,
                    'creado_en': '2026-12-29T16:00:00Z',
                  },
                ],
                'comprobantes': <Map<String, dynamic>>[],
                'observaciones': <Map<String, dynamic>>[],
              };
            }
            return null;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: HojaDetalleAdelantoCita(
              idCita: 'cita-inc-77',
              esProfesional: false,
              servicio: servicioAdelantos,
              servicioChat: servicioChat,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const Key('botonEnviarMensajeTrasIncidenciaPago')),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(
          find.byKey(const Key('botonEnviarMensajeTrasIncidenciaPago')),
        );
        await tester.pumpAndSettle();

        final campo = tester.widget<TextField>(
          find.byKey(const Key('campoMensajeChat')),
        );
        expect(
          campo.controller?.text,
          BorradoresMensajeChat.trasIncidenciaPago,
        );
        expect(mensajesEnviados, 0);
      },
    );

    testWidgets(
      'notificacion de chat sin id_conversacion muestra error discreto y desde FCM con id_conversacion abre la conversacion',
      (tester) async {
        final servicioChat = ServicioChat(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'listar_mensajes_conversacion_propia') {
              return <Map<String, dynamic>>[
                _crearMsgMapa(
                  id: 'm-fcm',
                  idConversacion: 'conv-fcm-1',
                  contenido: 'Hola desde FCM',
                  esPropio: false,
                ),
              ];
            }
            if (nombre == 'marcar_mensajes_leidos_propios') return 1;
            if (nombre == 'contar_mensajes_no_leidos_propios') return 0;
            return <Map<String, dynamic>>[
              _crearConvMapa(id: 'conv-fcm-1', nombre: 'Dra. Sofía León'),
            ];
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    ElevatedButton(
                      key: const Key('abrirSinId'),
                      onPressed: () =>
                          CoordinadorChatPsicobloom.abrirConversacionDesdeNotificacion(
                            context,
                            destino: const DestinoNotificacionPush(
                              ruta: 'chat',
                              tipoEvento: 'nuevo_mensaje',
                            ),
                            servicioChat: servicioChat,
                            intervaloConsultaPeriodica: Duration.zero,
                          ),
                      child: const Text('Sin ID'),
                    ),
                    ElevatedButton(
                      key: const Key('abrirConId'),
                      onPressed: () =>
                          CoordinadorChatPsicobloom.abrirConversacionDesdeNotificacion(
                            context,
                            destino: const DestinoNotificacionPush(
                              ruta: 'chat',
                              tipoEvento: 'nuevo_mensaje',
                              idConversacion: 'conv-fcm-1',
                              idMensaje: 'm-fcm',
                            ),
                            servicioChat: servicioChat,
                            intervaloConsultaPeriodica: Duration.zero,
                          ),
                      child: const Text('Con ID'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('abrirSinId')));
        await tester.pump();
        expect(
          find.byKey(const Key('avisoErrorDestinoChatInvalido')),
          findsOneWidget,
        );
        await tester.pumpAndSettle(const Duration(seconds: 5));

        await tester.tap(find.byKey(const Key('abrirConId')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('pantallaConversacionChat')),
          findsOneWidget,
        );
        expect(find.text('Hola desde FCM'), findsOneWidget);
        expect(find.text('Dra. Sofía León'), findsOneWidget);
      },
    );

    testWidgets(
      'popover e historial de notificaciones conservan boton "Abrir mensaje →" y reaccionan a eventos FCM',
      (tester) async {
        final servicioNotif = ServicioNotificacionesSistema(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'listar_notificaciones_propias_v2') {
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_evento': 'ev-chat-1',
                  'tipo_evento': 'nuevo_mensaje',
                  'titulo': 'Nuevo mensaje',
                  'titulo_corto': 'Nuevo mensaje',
                  'cuerpo': 'Tienes un nuevo mensaje en PsicoBloom.',
                  'detalle_completo': 'Tienes un nuevo mensaje en PsicoBloom.',
                  'categoria': 'mensaje',
                  'datos_json': <String, dynamic>{
                    'tipo_evento': 'nuevo_mensaje',
                    'ruta': 'chat',
                    'id_conversacion': 'conv-n1',
                    'id_mensaje': 'm-n1',
                  },
                  'es_critico': false,
                  'leida': false,
                  'creado_en': '2026-12-29T16:30:00Z',
                  'oculta_at': null,
                  'cita_id': null,
                },
              ];
            }
            if (nombre == 'contar_notificaciones_no_leidas_propias') return 1;
            return null;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    ElevatedButton(
                      key: const Key('abrirPopover'),
                      onPressed: () => HojaNotificacionesSistema.mostrarPopover(
                        context,
                        servicio: servicioNotif,
                        alSeleccionarNotificacion: (_) {},
                      ),
                      child: const Text('Popover'),
                    ),
                    ElevatedButton(
                      key: const Key('abrirHistorial'),
                      onPressed: () => HojaHistorialNotificaciones.mostrar(
                        context,
                        servicio: servicioNotif,
                      ),
                      child: const Text('Historial'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('abrirPopover')));
        await tester.pumpAndSettle();
        expect(find.text('Abrir mensaje →'), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('botonCerrarHojaNotificacionesSistema')),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('abrirHistorial')));
        await tester.pumpAndSettle();
        expect(find.text('Historial de notificaciones'), findsOneWidget);
        expect(find.text('Abrir mensaje →'), findsOneWidget);
        expect(find.text('En bandeja'), findsOneWidget);

        // Evento FCM notifica sin excepciones
        ServicioNotificacionesPush.instancia.notificarEventoFcmRecibido(
          const <String, dynamic>{'tipo_evento': 'nuevo_mensaje'},
        );
        await tester.pumpAndSettle();
      },
    );
  });
}
