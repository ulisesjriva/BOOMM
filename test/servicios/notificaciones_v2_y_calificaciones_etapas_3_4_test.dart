import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boom/modulos/paciente/componentes/navegacion_lateral_paciente.dart';
import 'package:boom/modulos/paciente/controladores/controlador_calificaciones_paciente.dart';
import 'package:boom/modulos/paciente/modelos/cita_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_calificaciones_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_inicio_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_mis_citas_paciente.dart';
import 'package:boom/nucleo/componentes/hoja_historial_notificaciones.dart';
import 'package:boom/nucleo/componentes/hoja_notificaciones_sistema.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_push.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

Map<String, dynamic> _crearNotifV2({
  required String id,
  required String tipoEvento,
  required String categoria,
  required String tituloCorto,
  String? cuerpo,
  String? detalleCompleto,
  bool leida = false,
  String? ocultaAt,
  String? citaId,
  Map<String, dynamic>? datosJson,
  String creadoEn = '2026-12-29T15:00:00Z',
}) {
  return <String, dynamic>{
    'id_evento': id,
    'tipo_evento': tipoEvento,
    'titulo': tituloCorto,
    'titulo_corto': tituloCorto,
    'cuerpo': cuerpo ?? 'Resumen de $id',
    'detalle_completo':
        detalleCompleto ?? 'Detalle completo ampliado de $id en PsicoBloom.',
    'categoria': categoria,
    'datos_json': datosJson ?? <String, dynamic>{},
    'es_critico': false,
    'leida': leida,
    'creado_en': creadoEn,
    'oculta_at': ocultaAt,
    'cita_id': citaId,
  };
}

Map<String, dynamic> _crearCitaMapa({
  required String id,
  required String idProfesional,
  required String nombreProfesional,
  required String fecha,
  required String horaInicio,
  required String horaFin,
  required String estado,
}) {
  return <String, dynamic>{
    'id_cita': id,
    'id_paciente': 'pac-1',
    'id_profesional': idProfesional,
    'id_disponibilidad': 'disp-$id',
    'nombre_profesional': nombreProfesional,
    'especialidad_profesional': 'Psicología Clínica',
    'modalidad_profesional': 'Virtual',
    'direccion_consultorio': '',
    'fecha': fecha,
    'hora_inicio': horaInicio,
    'hora_fin': horaFin,
    'estado': estado,
  };
}

void main() {
  setUp(() {
    NavegacionLateralPaciente.contadorNoLeidas.value = 0;
  });

  group('Etapa 3 - Servicio y modelo de notificaciones v2', () {
    test('listar_notificaciones_propias_v2 respeta parametros exactos y null-safety', () async {
      Map<String, dynamic>? parametrosCapturados;
      String? rpcCapturada;

      final servicio = ServicioNotificacionesSistema(
        ejecutorRpc: (nombre, {parametros}) async {
          rpcCapturada = nombre;
          parametrosCapturados = parametros;
          return <Map<String, dynamic>>[
            <String, dynamic>{
              'id_evento': 'ev-null-1',
              'tipo_evento': 'evento_raro',
              'titulo': 'Aviso general',
              'cuerpo': 'Contenido base',
              'datos_json': null,
              'es_critico': null,
              'leida': null,
              'creado_en': null,
              'oculta_at': null,
              'categoria': null,
              'titulo_corto': null,
              'detalle_completo': null,
              'cita_id': null,
            },
            _crearNotifV2(
              id: 'ev-oculta-2',
              tipoEvento: 'adelanto_verificado',
              categoria: 'adelanto',
              tituloCorto: 'Adelanto verificado',
              ocultaAt: '2026-12-29T18:00:00Z',
              citaId: 'cita-42',
              datosJson: <String, dynamic>{
                'ruta': 'detalle_cita_paciente',
                'estado_adelanto': 'verificado',
              },
            ),
          ];
        },
      );

      final lista = await servicio.listarNotificacionesV2(
        limite: 150, // debe acotarse a 100
        incluirOcultas: true,
        offset: -5, // debe acotarse a 0
      );

      expect(rpcCapturada, 'listar_notificaciones_propias_v2');
      expect(
        parametrosCapturados,
        equals(<String, dynamic>{
          'p_limite': 100,
          'p_incluir_ocultas': true,
          'p_offset': 0,
        }),
      );
      expect(lista, hasLength(2));
      expect(lista[0].estaOculta, isFalse);
      expect(lista[0].categoria, 'general');
      expect(lista[0].tituloCorto, 'Aviso general');
      expect(lista[0].detalleCompleto, 'Contenido base');
      expect(lista[0].citaId, isNull);
      expect(lista[0].esCritico, isFalse);
      expect(lista[0].leida, isFalse);

      expect(lista[1].estaOculta, isTrue);
      expect(lista[1].citaId, 'cita-42');
      expect(lista[1].destino.idCita, 'cita-42');
      expect(lista[1].destino.estadoAdelanto, 'verificado');
      expect(lista[1].destino.esEventoAdelanto, isTrue);
    });

    test(
      'contarNoLeidas y ocultarNotificacion/vaciar usan exactamente las RPC v2',
      () async {
        final llamadas = <Map<String, dynamic>>[];
        final servicio = ServicioNotificacionesSistema(
          ejecutorRpc: (nombre, {parametros}) async {
            llamadas.add(<String, dynamic>{'fn': nombre, 'params': parametros});
            if (nombre == 'contar_notificaciones_no_leidas_propias') {
              return '42'; // bigint serializado como String
            }
            if (nombre == 'ocultar_notificaciones_propias') {
              return parametros?['p_todas'] == true ? 12 : 1;
            }
            return null;
          },
        );

        final conteo = await servicio.contarNoLeidas();
        final ocultadaUna = await servicio.ocultarNotificacion('ev-1');
        final vaciadas = await servicio.vaciarNotificacionesVisibles();

        expect(conteo, 42);
        expect(ocultadaUna, 1);
        expect(vaciadas, 12);
        expect(llamadas, [
          {'fn': 'contar_notificaciones_no_leidas_propias', 'params': null},
          {
            'fn': 'ocultar_notificaciones_propias',
            'params': {'p_id_evento': 'ev-1', 'p_todas': false},
          },
          {
            'fn': 'ocultar_notificaciones_propias',
            'params': {'p_id_evento': null, 'p_todas': true},
          },
        ]);
      },
    );

    test('resuelve secciones para los 6 eventos de adelanto y formatea fecha en America/Guayaquil', () {
      for (final entrada in <String, SeccionMisCitas>{
        'adelanto_pendiente': SeccionMisCitas.pendientes,
        'adelanto_comprobante_en_revision': SeccionMisCitas.pendientes,
        'adelanto_observado': SeccionMisCitas.pendientes,
        'adelanto_incidencia': SeccionMisCitas.pendientes,
        'adelanto_verificado': SeccionMisCitas.proximas,
        'adelanto_vencido': SeccionMisCitas.historial,
      }.entries) {
        final destino = DestinoNotificacionPush.desdeMapa(<String, dynamic>{
          'tipo_evento': entrada.key,
          'id_cita': 'cita-ad-1',
        });
        expect(destino.esEventoAdelanto, isTrue);
        expect(destino.ruta, 'detalle_cita_paciente');
        expect(
          NavegacionLateralPaciente.resolverSeccionDestinoPaciente(destino),
          equals(entrada.value),
          reason: 'Evento ${entrada.key}',
        );
      }

      // 2026-12-29T15:30:00Z => 10:30 en Ecuador (UTC-5)
      final textoEcuador = formatearFechaHoraNotificacionEcuador(
        DateTime.utc(2026, 12, 29, 15, 30),
        incluirAnio: true,
      );
      expect(textoEcuador, '29/12/2026 · 10:30');
    });
  });

  group('Etapa 3 - UI Bandeja, Filtros, Ocultacion directa, Historial y FCM', () {
    testWidgets(
      'bandeja muestra contador real 9+, filtros Todas/Leidas/No leidas, texto completo sin desplegable y ocultacion directa sin dialogo ni aviso verde',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final filasVisibles = <Map<String, dynamic>>[
          _crearNotifV2(
            id: 'ev-calif',
            tipoEvento: 'cita_finalizada_calificar',
            categoria: 'calificar',
            tituloCorto: '¡Ya puedes calificar tu sesión!',
            cuerpo: 'Sara confirmó que tu cita se completó.',
            citaId: 'cita-calif-1',
            leida: false,
          ),
          _crearNotifV2(
            id: 'ev-conf',
            tipoEvento: 'cita_confirmada',
            categoria: 'confirmada',
            tituloCorto: 'Cita aceptada',
            cuerpo: 'Sara P. aceptó tu solicitud.',
            detalleCompleto: 'Detalle extendido: tu cita fue confirmada para el 05 ene a las 09:00.',
            leida: false,
          ),
          _crearNotifV2(
            id: 'ev-adel',
            tipoEvento: 'adelanto_verificado',
            categoria: 'adelanto',
            tituloCorto: 'Adelanto verificado',
            cuerpo: 'Tu adelanto de \$5.00 USD fue aprobado.',
            leida: true,
          ),
          _crearNotifV2(
            id: 'ev-canc',
            tipoEvento: 'cita_cancelada',
            categoria: 'cancelada',
            tituloCorto: 'Cita cancelada',
            cuerpo: 'Carlos P. canceló la cita.',
            leida: true,
          ),
          _crearNotifV2(
            id: 'ev-rec',
            tipoEvento: 'recordatorio_cita_24h',
            categoria: 'recordatorio',
            tituloCorto: 'Recordatorio',
            cuerpo: 'Tu cita es mañana.',
            leida: true,
          ),
          _crearNotifV2(
            id: 'ev-sop',
            tipoEvento: 'respuesta_soporte',
            categoria: 'soporte',
            tituloCorto: 'Soporte',
            cuerpo: 'Respondieron tu consulta.',
            leida: true,
          ),
          _crearNotifV2(
            id: 'ev-desc',
            tipoEvento: 'evento_futuro',
            categoria: 'categoria_desconocida_xyz',
            tituloCorto: 'Aviso nuevo',
            cuerpo: 'Mensaje genérico.',
            leida: true,
          ),
        ];

        final llamadasOcultar = <Map<String, dynamic>>[];
        final llamadasLeida = <String>[];
        var fallarOcultacion = false;
        var conteoServidor = 42;
        NotificacionSistema? seleccionada;

        final servicio = ServicioNotificacionesSistema(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'listar_notificaciones_propias_v2') {
              return List<Map<String, dynamic>>.from(filasVisibles);
            }
            if (nombre == 'contar_notificaciones_no_leidas_propias') {
              return conteoServidor;
            }
            if (nombre == 'marcar_notificacion_leida_propia') {
              final id = parametros?['p_id_evento'] as String? ?? '';
              llamadasLeida.add(id);
              for (final f in filasVisibles) {
                if (f['id_evento'] == id) f['leida'] = true;
              }
              if (conteoServidor > 0) conteoServidor--;
              return null;
            }
            if (nombre == 'ocultar_notificaciones_propias') {
              llamadasOcultar.add(Map<String, dynamic>.from(parametros!));
              if (fallarOcultacion) {
                throw Exception('Fallo de red');
              }
              if (parametros['p_todas'] == true) {
                final total = filasVisibles.length;
                filasVisibles.clear();
                conteoServidor = 0;
                return total;
              } else {
                final id = parametros['p_id_evento'] as String?;
                filasVisibles.removeWhere((f) => f['id_evento'] == id);
                if (conteoServidor > 0) conteoServidor--;
                return 1;
              }
            }
            return null;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioPaciente(
              nombrePaciente: 'Ana',
              servicioNotificaciones: servicio,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // El badge de la campana usa el conteo real del servidor (42 -> 9+)
        expect(find.text('9+'), findsOneWidget);

        // Abre la bandeja como popover flotante superior derecho (no bottom sheet)
        await tester.tap(find.byKey(const Key('botonNotificacionesPaciente')));
        await tester.pumpAndSettle();

        expect(find.byType(BottomSheet), findsNothing);
        expect(
          find.byKey(const Key('popoverNotificacionesSuperiorDerecho')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('picoSuperiorPopoverNotificaciones')),
          findsOneWidget,
        );

        // Verifica filtros con conteos de visibles y fallback de categoria desconocida sin error
        expect(find.text('Todas (7)'), findsOneWidget);
        expect(find.text('Leídas (5)'), findsOneWidget);
        expect(find.text('No leídas (2)'), findsOneWidget);
        final hojaNotif = find.byKey(const Key('hojaNotificacionesSistema'));
        final rectPopover = tester.getRect(hojaNotif);
        // En pantalla logica de 540x1200 queda anclado arriba a la derecha (max 380 px)
        expect(rectPopover.top, lessThan(140));
        expect(rectPopover.width, lessThanOrEqualTo(380.5));
        expect(rectPopover.left, greaterThan(120));
        expect(rectPopover.right, closeTo(530, 6));
        expect(
          find.descendant(
            of: find.byKey(const Key('itemNotificacionSistema_ev-calif')),
            matching: find.byIcon(Icons.star_rounded),
          ),
          findsNWidgets(2),
        );
        expect(
          find.descendant(
            of: hojaNotif,
            matching: find.byIcon(Icons.calendar_today_outlined),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: hojaNotif,
            matching: find.byIcon(Icons.credit_card_rounded),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: hojaNotif,
            matching: find.byIcon(Icons.event_busy_rounded),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonCalificarDesdeNotificacion_ev-calif')),
          findsOneWidget,
        );

        // Verifica que ya no existe el desplegable y el detalle completo es visible
        expect(find.text('Mostrar notificación completa'), findsNothing);
        expect(find.text('Ocultar detalle'), findsNothing);
        expect(
          find.textContaining('Detalle extendido: tu cita fue confirmada'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonAbrirCitaNotificacion_ev-conf')),
          findsOneWidget,
        );

        // Desplaza hasta la ultima tarjeta (categoria desconocida) para validar icono fallback y sin accion fija
        final listaNotif = find.descendant(
          of: hojaNotif,
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('itemNotificacionSistema_ev-desc')),
          200,
          scrollable: listaNotif.first,
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const Key('itemNotificacionSistema_ev-desc')),
            matching: find.byIcon(Icons.notifications_outlined),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonAbrirCitaNotificacion_ev-desc')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('botonAbrirMensajeNotificacion_ev-desc')),
          findsNothing,
        );

        // Filtra por No leidas
        await tester.tap(find.byKey(const Key('filtroNotificacionesNoLeidas')));
        await tester.pumpAndSettle();
        expect(find.text('¡Ya puedes calificar tu sesión!'), findsOneWidget);
        expect(find.text('Cita aceptada'), findsOneWidget);
        expect(find.text('Adelanto verificado'), findsNothing);

        // Cambia a Leidas y vuelve a Todas
        await tester.tap(find.byKey(const Key('filtroNotificacionesLeidas')));
        await tester.pumpAndSettle();
        expect(find.text('Adelanto verificado'), findsOneWidget);
        expect(find.text('Cita aceptada'), findsNothing);

        // Vuelve a Todas y prueba error al ocultar -> mantiene tarjeta visible
        await tester.tap(find.byKey(const Key('filtroNotificacionesTodas')));
        await tester.pumpAndSettle();
        expect(llamadasLeida, isEmpty);
        fallarOcultacion = true;
        await tester.tap(
          find.byKey(const Key('botonOcultarNotificacion_ev-conf')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Cita aceptada'), findsOneWidget);
        expect(
          find.byKey(const Key('avisoErrorOcultarNotificacion')),
          findsOneWidget,
        );

        // Ocultacion exitosa directa sin dialogo ni aviso verde
        fallarOcultacion = false;
        await tester.tap(
          find.byKey(const Key('botonOcultarNotificacion_ev-conf')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.text('Cita aceptada'), findsNothing);
        expect(
          llamadasOcultar.last,
          equals(<String, dynamic>{'p_id_evento': 'ev-conf', 'p_todas': false}),
        );

        // Boton Vaciar todo oculta todas las visibles y deja la campana sin contador
        await tester.tap(
          find.byKey(const Key('botonVaciarTodasNotificaciones')),
        );
        await tester.pumpAndSettle();
        expect(
          llamadasOcultar.last,
          equals(<String, dynamic>{'p_id_evento': null, 'p_todas': true}),
        );
        expect(find.text('No tienes notificaciones nuevas'), findsOneWidget);
        expect(seleccionada, isNull);
        await tester.tap(
          find.byKey(const Key('botonCerrarHojaNotificacionesSistema')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('badgeNotificacionesPaciente')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'botones fijos diferencian cita, mensaje, calificar e informativa y marcan como leida al pulsar',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final filas = <Map<String, dynamic>>[
          _crearNotifV2(
            id: 'ev-cita',
            tipoEvento: 'cita_confirmada',
            categoria: 'confirmada',
            tituloCorto: 'Cita confirmada',
            cuerpo: 'Tu cita está confirmada.',
            detalleCompleto: 'Tu cita del 05 ene fue confirmada a las 09:00.',
            citaId: 'cita-1',
            leida: false,
          ),
          _crearNotifV2(
            id: 'ev-msg',
            tipoEvento: 'nuevo_mensaje_chat',
            categoria: 'mensaje',
            tituloCorto: 'Nuevo mensaje',
            cuerpo: 'Sara te envió un mensaje.',
            detalleCompleto: 'Sara te envió un mensaje en tu conversación.',
            datosJson: const <String, dynamic>{'ruta': 'chat_paciente'},
            leida: false,
          ),
          _crearNotifV2(
            id: 'ev-cal',
            tipoEvento: 'cita_finalizada_calificar',
            categoria: 'calificar',
            tituloCorto: 'Califica tu atención',
            citaId: 'cita-2',
            leida: false,
          ),
          _crearNotifV2(
            id: 'ev-gen',
            tipoEvento: 'aviso_general',
            categoria: 'general',
            tituloCorto: 'Aviso informativo',
            cuerpo: 'Mantenimiento programado.',
            detalleCompleto: 'Mantenimiento programado sin acción requerida.',
            leida: true,
          ),
        ];

        final llamadasLeida = <String>[];
        NotificacionSistema? seleccionada;

        final servicio = ServicioNotificacionesSistema(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'listar_notificaciones_propias_v2') {
              return List<Map<String, dynamic>>.from(filas);
            }
            if (nombre == 'contar_notificaciones_no_leidas_propias') {
              return filas.where((f) => f['leida'] != true).length;
            }
            if (nombre == 'marcar_notificacion_leida_propia') {
              final id = parametros?['p_id_evento'] as String? ?? '';
              llamadasLeida.add(id);
              for (final f in filas) {
                if (f['id_evento'] == id) f['leida'] = true;
              }
              return null;
            }
            return 0;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  key: const Key('abrirBandejaPrueba'),
                  onPressed: () => HojaNotificacionesSistema.mostrarPopover(
                    context,
                    servicio: servicio,
                    alSeleccionarNotificacion: (item) => seleccionada = item,
                  ),
                  child: const Text('Abrir'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('abrirBandejaPrueba')));
        await tester.pumpAndSettle();

        expect(find.text('Mostrar notificación completa'), findsNothing);
        expect(find.text('Ocultar detalle'), findsNothing);
        expect(
          find.text('Tu cita del 05 ene fue confirmada a las 09:00.'),
          findsOneWidget,
        );
        expect(
          find.text('Sara te envió un mensaje en tu conversación.'),
          findsOneWidget,
        );
        expect(find.text('Abrir cita →'), findsOneWidget);
        expect(find.text('Abrir mensaje →'), findsOneWidget);
        expect(
          find.byKey(const Key('botonCalificarDesdeNotificacion_ev-cal')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonAbrirCitaNotificacion_ev-gen')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('botonAbrirMensajeNotificacion_ev-gen')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('botonCalificarDesdeNotificacion_ev-gen')),
          findsNothing,
        );

        // Tocar "Abrir cita →" marca como leida y navega
        await tester.tap(
          find.byKey(const Key('botonAbrirCitaNotificacion_ev-cita')),
        );
        await tester.pumpAndSettle();
        expect(llamadasLeida, contains('ev-cita'));
        expect(seleccionada?.idEvento, 'ev-cita');

        // Reabrir y tocar "Abrir mensaje →" marca como leida y navega
        seleccionada = null;
        await tester.tap(find.byKey(const Key('abrirBandejaPrueba')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('botonAbrirMensajeNotificacion_ev-msg')),
        );
        await tester.pumpAndSettle();
        expect(llamadasLeida, contains('ev-msg'));
        expect(seleccionada?.idEvento, 'ev-msg');

        // Reabrir y verificar que tocar fuera cierra el popover
        await tester.tap(find.byKey(const Key('abrirBandejaPrueba')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('hojaNotificacionesSistema')),
          findsOneWidget,
        );
        await tester.tapAt(const Offset(12, 1150));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('hojaNotificacionesSistema')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'historial es pantalla completa con buscador, chips por categoria, agrupacion HOY/AYER/fecha, etiquetas de bandeja, acciones y paginacion',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final offsetsSolicitados = <int>[];
        NotificacionSistema? seleccionadaDesdeHistorial;

        // Referencia: 29/12/2026 13:00 en Ecuador (18:00 UTC)
        final referenciaUtc = DateTime.utc(2026, 12, 29, 18, 0);

        final loteInicial = <Map<String, dynamic>>[
          _crearNotifV2(
            id: 'hist-hoy-adel',
            tipoEvento: 'adelanto_verificado',
            categoria: 'adelanto',
            tituloCorto: 'Adelanto aprobado hoy',
            detalleCompleto: 'Tu comprobante de transferencia fue revisado.',
            ocultaAt: '2026-12-29T17:00:00Z',
            creadoEn: '2026-12-29T16:30:00Z', // HOY en Ecuador (11:30)
            citaId: 'cita-h1',
            leida: true,
          ),
          _crearNotifV2(
            id: 'hist-ayer-calif',
            tipoEvento: 'cita_finalizada_calificar',
            categoria: 'calificar',
            tituloCorto: '¡Califica tu sesión con María!',
            detalleCompleto: 'Cuéntanos cómo fue tu atención psicológica.',
            ocultaAt: null,
            creadoEn: '2026-12-28T20:15:00Z', // AYER en Ecuador (15:15)
            citaId: 'cita-h2',
            leida: false,
          ),
          _crearNotifV2(
            id: 'hist-27-canc',
            tipoEvento: 'cita_cancelada',
            categoria: 'cancelada',
            tituloCorto: 'Cita cancelada por motivo personal',
            detalleCompleto: 'La cita del viernes fue cancelada.',
            ocultaAt: '2026-12-27T19:00:00Z',
            creadoEn: '2026-12-27T18:00:00Z', // 27 DIC 2026 en Ecuador (13:00)
            citaId: 'cita-h3',
            leida: true,
          ),
          _crearNotifV2(
            id: 'hist-27-msg',
            tipoEvento: 'nuevo_mensaje_chat',
            categoria: 'mensaje',
            tituloCorto: 'Mensaje de Carlos',
            detalleCompleto: 'Hola Ana, te comparto la guía.',
            datosJson: const <String, dynamic>{'ruta': 'chat_paciente'},
            ocultaAt: null,
            creadoEn: '2026-12-27T17:00:00Z',
            leida: true,
          ),
          for (var i = 4; i < 30; i++)
            _crearNotifV2(
              id: 'hist-$i',
              tipoEvento: 'cita_confirmada',
              categoria: 'confirmada',
              tituloCorto: 'Cita confirmada $i',
              ocultaAt: null,
              creadoEn: '2026-12-26T15:00:00Z',
              citaId: 'cita-x-$i',
              leida: true,
            ),
        ];

        final servicio = ServicioNotificacionesSistema(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'listar_notificaciones_propias_v2') {
              expect(parametros?['p_incluir_ocultas'], isTrue);
              final offset = parametros?['p_offset'] as int? ?? 0;
              offsetsSolicitados.add(offset);
              if (offset == 0) {
                return loteInicial;
              }
              return <Map<String, dynamic>>[
                _crearNotifV2(
                  id: 'hist-30',
                  tipoEvento: 'cita_cancelada',
                  categoria: 'cancelada',
                  tituloCorto: 'Aviso antiguo 30',
                  ocultaAt: '2026-12-20T12:00:00Z',
                  creadoEn: '2026-12-20T15:00:00Z',
                  citaId: 'cita-ant-30',
                  leida: true,
                ),
              ];
            }
            return 0;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  key: const Key('abrirHistPrueba'),
                  onPressed: () => HojaHistorialNotificaciones.mostrar(
                    context,
                    servicio: servicio,
                    relojAhora: () => referenciaUtc,
                    alSeleccionarNotificacion: (item) =>
                        seleccionadaDesdeHistorial = item,
                  ),
                  child: const Text('Abrir'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('abrirHistPrueba')));
        await tester.pumpAndSettle();

        // Es pantalla completa con AppBar limpio, buscador y chips por categoria
        expect(find.byType(BottomSheet), findsNothing);
        expect(
          find.byKey(const Key('hojaHistorialNotificaciones')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonRegresarHistorialNotificaciones')),
          findsOneWidget,
        );
        expect(find.text('Historial de notificaciones'), findsOneWidget);
        expect(find.text('Buscar notificación...'), findsOneWidget);
        expect(
          find.byKey(const Key('chipCategoriaHistorial_todas')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('chipCategoriaHistorial_citas')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('chipCategoriaHistorial_adelantos')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('chipCategoriaHistorial_canceladas')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('chipCategoriaHistorial_calificar')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('chipCategoriaHistorial_mensajes')),
          findsOneWidget,
        );

        // Encabezados de fecha en hora de Ecuador: HOY, AYER y 27 DIC 2026
        expect(find.text('HOY'), findsOneWidget);
        expect(find.text('AYER'), findsOneWidget);
        expect(find.text('27 DIC 2026'), findsOneWidget);

        // Etiquetas exactas de estado y acciones directas
        expect(
          find.descendant(
            of: find.byKey(const Key('estadoBandejaHistorial_hist-hoy-adel')),
            matching: find.text('Eliminada de bandeja'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('estadoBandejaHistorial_hist-ayer-calif')),
            matching: find.text('En bandeja'),
          ),
          findsOneWidget,
        );
        expect(find.text('Ir a la cita →'), findsWidgets);
        expect(find.text('★ Calificar →'), findsOneWidget);
        expect(find.text('Abrir mensaje →'), findsOneWidget);

        // Buscador en tiempo real insensible a mayusculas y tildes ("sesion" -> "sesión")
        await tester.enterText(
          find.byKey(const Key('campoBuscarHistorialNotificaciones')),
          'SESION',
        );
        await tester.pumpAndSettle();
        expect(find.text('¡Califica tu sesión con María!'), findsOneWidget);
        expect(find.text('Adelanto aprobado hoy'), findsNothing);

        // Limpia busqueda y filtra por chip "Adelantos"
        await tester.tap(
          find.byKey(const Key('botonLimpiarBusquedaHistorialNotificaciones')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('chipCategoriaHistorial_adelantos')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Adelanto aprobado hoy'), findsOneWidget);
        expect(find.text('¡Califica tu sesión con María!'), findsNothing);

        // Vuelve a Todas, desplaza hasta el final y carga pagina siguiente (offset: 30)
        await tester.tap(find.byKey(const Key('chipCategoriaHistorial_todas')));
        await tester.pumpAndSettle();

        final scrollLista = find.descendant(
          of: find.byKey(const Key('listaHistorialNotificaciones')),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('botonCargarMasHistorialNotificaciones')),
          350,
          scrollable: scrollLista,
        );
        await tester.tap(
          find.byKey(const Key('botonCargarMasHistorialNotificaciones')),
        );
        await tester.pumpAndSettle();

        expect(offsetsSolicitados, equals(<int>[0, 30]));
        await tester.scrollUntilVisible(
          find.byKey(const Key('accionHistorialNotificacion_hist-30')),
          200,
          scrollable: scrollLista,
        );
        await tester.pumpAndSettle();
        expect(find.text('Aviso antiguo 30'), findsOneWidget);

        // Tocar "Ir a la cita →" cierra la pantalla y dispara la navegacion
        await tester.tap(
          find.byKey(const Key('accionHistorialNotificacion_hist-30')),
        );
        await tester.pumpAndSettle();
        expect(seleccionadaDesdeHistorial?.idEvento, 'hist-30');
        expect(
          find.byKey(const Key('hojaHistorialNotificaciones')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'evento FCM refresca el contador de la campana y al tocar evento de adelanto abre detalle de la cita',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        var conteo = 0;
        final servicioNotif = ServicioNotificacionesSistema(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'contar_notificaciones_no_leidas_propias') {
              return conteo;
            }
            if (nombre == 'listar_notificaciones_propias_v2') {
              return <Map<String, dynamic>>[
                _crearNotifV2(
                  id: 'ev-adel-1',
                  tipoEvento: 'adelanto_verificado',
                  categoria: 'adelanto',
                  tituloCorto: 'Adelanto verificado',
                  cuerpo: 'Tu adelanto fue aprobado.',
                  citaId: 'cita-adel-99',
                  datosJson: <String, dynamic>{
                    'ruta': 'detalle_cita_paciente',
                    'id_cita': 'cita-adel-99',
                    'estado_adelanto': 'verificado',
                    'tipo_evento': 'adelanto_verificado',
                  },
                ),
              ];
            }
            return null;
          },
        );

        final servicioCitas = ServicioCitasPaciente(
          lectorUsuarioActualId: () => 'usr-pac-1',
          proveedorAhoraUtc: () => DateTime.utc(2026, 12, 29, 15, 0),
          ejecutorRpc: (nombre, [parametros]) async {
            if (nombre == 'listar_citas_paciente_propias') {
              return <Map<String, dynamic>>[
                _crearCitaMapa(
                  id: 'cita-adel-99',
                  idProfesional: 'prof-1',
                  nombreProfesional: 'Dra. Elena Viteri',
                  fecha: '2027-01-05',
                  horaInicio: '09:00:00',
                  horaFin: '09:45:00',
                  estado: 'confirmada',
                ),
              ];
            }
            return const <dynamic>[];
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioPaciente(
              nombrePaciente: 'Ana',
              servicioNotificaciones: servicioNotif,
              servicioCitas: servicioCitas,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('badgeNotificacionesPaciente')),
          findsNothing,
        );

        // Llega evento FCM -> actualiza contador automaticamente
        conteo = 3;
        ServicioNotificacionesPush.instancia.notificarEventoFcmRecibido();
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const Key('badgeNotificacionesPaciente')),
            matching: find.text('3'),
          ),
          findsOneWidget,
        );

        // Navega desde adelanto_verificado directamente al detalle de la cita
        await tester.tap(find.byKey(const Key('botonNotificacionesPaciente')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('itemNotificacionSistema_ev-adel-1')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('pantallaDetalleCitaPaciente_cita-adel-99')),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.download_rounded), findsNothing);
      },
    );
  });

  group('Etapa 4 - Por calificar, registro de estrellas y regresion', () {
    test('excluye citas vencidas en pendiente o confirmada aunque su id venga listado', () {
      final controlador = ControladorCalificacionesPaciente(
        servicio: ServicioCalificacionesPaciente(
          lectorUsuarioActualId: () => 'usr-pac-1',
          ejecutorRpc: (nombre, [parametros]) async => <Map<String, dynamic>>[
            <String, dynamic>{
              'id_profesional': 'prof-1',
              'id_ultima_cita': null,
              'estrellas': null,
              'actualizado_en': null,
              'citas_calificables': <String>[
                'cita-fin',
                'cita-pend-vencida',
                'cita-conf-pasada',
              ],
            },
          ],
        ),
      );

      final citaFinalizada = CitaPaciente.desdeMapa(
        _crearCitaMapa(
          id: 'cita-fin',
          idProfesional: 'prof-1',
          nombreProfesional: 'Dra. Ana',
          fecha: '2026-11-10',
          horaInicio: '09:00:00',
          horaFin: '10:00:00',
          estado: 'finalizada',
        ),
      );
      final citaPendVencida = CitaPaciente.desdeMapa(
        _crearCitaMapa(
          id: 'cita-pend-vencida',
          idProfesional: 'prof-1',
          nombreProfesional: 'Dra. Ana',
          fecha: '2026-11-10',
          horaInicio: '09:00:00',
          horaFin: '10:00:00',
          estado: 'pendiente',
        ),
      );
      final citaConfPasada = CitaPaciente.desdeMapa(
        _crearCitaMapa(
          id: 'cita-conf-pasada',
          idProfesional: 'prof-1',
          nombreProfesional: 'Dra. Ana',
          fecha: '2026-11-10',
          horaInicio: '09:00:00',
          horaFin: '10:00:00',
          estado: 'confirmada',
        ),
      );

      return controlador.cargarCalificacionesPropias().then((_) {
        expect(controlador.esCitaCalificable(citaFinalizada), isTrue);
        expect(controlador.esCitaCalificable(citaPendVencida), isFalse);
        expect(controlador.esCitaCalificable(citaConfPasada), isFalse);
        expect(
          controlador.contarCitasCalificables([
            citaFinalizada,
            citaPendVencida,
            citaConfPasada,
          ]),
          1,
        );
        controlador.dispose();
      });
    });

    testWidgets(
      'contador en Por calificar, ventana con foto/nombre sin comentario, actualizada:false exitoso y refresco de campana',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        var calificables = <String>['cita-fin-1'];
        var conteoNotif = 1;
        var llamadasCalificar = 0;

        final servicioNotif = ServicioNotificacionesSistema(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'contar_notificaciones_no_leidas_propias') {
              return conteoNotif;
            }
            if (nombre == 'listar_notificaciones_propias_v2') {
              return const <Map<String, dynamic>>[];
            }
            return null;
          },
        );

        final servicioCitas = ServicioCitasPaciente(
          lectorUsuarioActualId: () => 'usr-pac-1',
          proveedorAhoraUtc: () => DateTime.utc(2026, 12, 29, 15, 0),
          ejecutorRpc: (nombre, [parametros]) async {
            if (nombre == 'listar_citas_paciente_propias') {
              return <Map<String, dynamic>>[
                _crearCitaMapa(
                  id: 'cita-fin-1',
                  idProfesional: 'prof-1',
                  nombreProfesional: 'Dra. Sara Paredes',
                  fecha: '2026-12-20',
                  horaInicio: '09:00:00',
                  horaFin: '09:45:00',
                  estado: 'finalizada',
                ),
                _crearCitaMapa(
                  id: 'cita-venc-1',
                  idProfesional: 'prof-1',
                  nombreProfesional: 'Dr. Carlos Perez',
                  fecha: '2026-12-19',
                  horaInicio: '09:00:00',
                  horaFin: '09:45:00',
                  estado: 'pendiente',
                ),
              ];
            }
            return const <dynamic>[];
          },
        );

        final completerCalificar = Completer<Map<String, dynamic>>();
        final servicioCalif = ServicioCalificacionesPaciente(
          lectorUsuarioActualId: () => 'usr-pac-1',
          ejecutorRpc: (nombre, [parametros]) async {
            if (nombre == 'listar_calificaciones_paciente_propias') {
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_profesional': 'prof-1',
                  'id_ultima_cita': null,
                  'estrellas': null,
                  'actualizado_en': null,
                  'citas_calificables': calificables,
                },
              ];
            }
            if (nombre == 'calificar_cita_profesional') {
              llamadasCalificar++;
              return completerCalificar.future;
            }
            return const <dynamic>[];
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaMisCitasPaciente(
              servicioCitas: servicioCitas,
              servicioCalificaciones: servicioCalif,
              servicioNotificaciones: servicioNotif,
              servicioAdelantos: ServicioAdelantosCitas(
                lectorUsuarioActualId: () => 'usr-pac-1',
                ejecutorRpc: (nombre, {parametros}) async =>
                    const <Map<String, dynamic>>[],
              ),
              seccionInicial: SeccionMisCitas.historial,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Regresion Etapa 2.5: flecha de descarga intacta en Mis citas
        expect(
          find.byKey(const Key('botonDescargarCitasPaciente')),
          findsOneWidget,
        );
        expect(find.text('1'), findsOneWidget); // campana

        // Abre Filtrar historial y verifica contador real "Por calificar (1)"
        await tester.tap(
          find.byKey(const Key('botonAbrirFiltrosHistorialPaciente')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Por calificar (1)'), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('botonCerrarHojaFiltrosHistorial')),
        );
        await tester.pumpAndSettle();

        // Solo la cita finalizada muestra "Calificar"; la vencida en pendiente NO
        expect(
          find.byKey(const Key('botonCalificarAtencion_cita-fin-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonCalificarAtencion_cita-venc-1')),
          findsNothing,
        );

        // Abre dialogo: muestra avatar + nombre del profesional, sin TextField
        await tester.tap(
          find.byKey(const Key('botonCalificarAtencion_cita-fin-1')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('avatarProfesionalCalificar_cita-fin-1')),
          findsOneWidget,
        );
        expect(find.byType(TextField), findsNothing);
        expect(find.text('¿Cómo fue tu atención?'), findsOneWidget);

        // Selecciona 5 estrellas y envia (simula doble toque mientras esta en progreso)
        await tester.tap(find.byKey(const Key('estrellaCalificacion_5')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('botonEnviarCalificacion')));
        await tester.pump();
        final botonDuranteEnvio = tester.widget<ElevatedButton>(
          find.byKey(const Key('botonEnviarCalificacion')),
        );
        expect(botonDuranteEnvio.onPressed, isNull);
        expect(llamadasCalificar, 1);

        // Servidor responde actualizada: false (no es un error) y archiva aviso
        calificables = <String>[];
        conteoNotif = 0;
        completerCalificar.complete(<String, dynamic>{
          'id_calificacion': 'cal-1',
          'id_profesional': 'prof-1',
          'id_cita': 'cita-fin-1',
          'estrellas': 5,
          'actualizada': false,
        });
        await tester.pumpAndSettle();

        // Dialogo cerrado, aviso discreto mostrado, boton retirado y campana en 0
        expect(find.byKey(const Key('dialogoCalificarAtencion')), findsNothing);
        expect(
          find.byKey(const Key('avisoCalificacionGuardadaPaciente')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonCalificarAtencion_cita-fin-1')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('badgeNotificacionesPaciente')),
          findsNothing,
        );
      },
    );
  });
}
