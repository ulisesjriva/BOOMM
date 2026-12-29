import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:boom/modelos/gestion_cancelacion_cita.dart';
import 'package:boom/nucleo/componentes/hoja_detalle_adelanto_cita.dart';
import 'package:boom/nucleo/componentes/pantalla_gestion_cancelacion_cita.dart';
import 'package:boom/nucleo/servicios/servicio_cancelaciones_citas.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';

Map<String, dynamic> datos({
  bool cancelada = false,
  String pago = 'recibido',
  String devolucion = 'pendiente_devolucion',
  bool criterio = true,
  String rol = 'paciente',
}) => {
  'id_cita': 'cita-prueba',
  'rol': rol,
  'estado_cita': cancelada ? 'cancelada' : 'confirmada',
  'puede_cancelar': !cancelada,
  'version_previa': 'version-congelada',
  'monto_adelanto': '5.00',
  'moneda': 'USD',
  'corresponde_devolucion': criterio,
  'estado_pago': pago,
  'estado_devolucion': devolucion,
  'cancelada_en': cancelada ? '2026-11-27T15:00:00Z' : null,
  'actor': cancelada ? 'paciente' : null,
  'motivo': cancelada ? 'Motivo original' : null,
  'puede_revisar_pago':
      cancelada && rol == 'profesional' && pago == 'pendiente_verificacion',
  'puede_registrar_devolucion':
      cancelada && rol == 'profesional' && devolucion == 'pendiente_devolucion',
};

void main() {
  test('Rechaza importes inválidos sin convertirlos en cero', () {
    for (final importe in [null, -1, 'NaN', '5.001']) {
      expect(
        () => GestionCancelacionCita.desdeMapa({
          ...datos(),
          'monto_adelanto': importe,
        }),
        throwsFormatException,
      );
    }
  });

  test('Un pago reportado no se presenta como dinero recibido', () {
    final gestion = GestionCancelacionCita.desdeMapa(
      datos(
        cancelada: true,
        pago: 'pendiente_verificacion',
        devolucion: 'pendiente_verificacion',
      ),
    );
    expect(gestion.textoConsecuencia, contains('pendiente de verificación'));
    expect(gestion.puedeRegistrarDevolucion, isFalse);
    expect(gestion.textoMonto, contains('5.00'));
  });

  test('Devolución registrada no se presenta como verificación bancaria', () {
    final gestion = GestionCancelacionCita.desdeMapa(
      datos(cancelada: true, devolucion: 'registrada'),
    );
    expect(
      gestion.etiquetaDevolucion,
      'Devolución registrada por el profesional',
    );
    expect(gestion.puedeCancelar, isFalse);
  });

  test('Exige sesión antes de invocar cualquier RPC', () async {
    var llamadas = 0;
    final servicio = ServicioCancelacionesCitas(
      lectorUsuarioActualId: () => null,
      ejecutorRpc: (nombre, {parametros}) async {
        llamadas++;
        return datos();
      },
    );
    await expectLater(
      servicio.obtener('cita-prueba'),
      throwsA(isA<ErrorAdelantoCita>()),
    );
    expect(llamadas, 0);
  });

  test('La confirmación envía la versión y no permite importes elegidos por el cliente', () async {
    Map<String, dynamic>? enviados;
    final servicio = ServicioCancelacionesCitas(
      lectorUsuarioActualId: () => 'paciente',
      ejecutorRpc: (nombre, {parametros}) async {
        expect(nombre, 'cancelar_cita_con_tratamiento_adelanto');
        enviados = parametros;
        return datos(
          cancelada: true,
          pago: 'pendiente_verificacion',
          devolucion: 'pendiente_verificacion',
        );
      },
    );
    final respuesta = await servicio.cancelar(
      GestionCancelacionCita.desdeMapa(datos()),
      '  Cambio de disponibilidad personal  ',
      pagoReportado: true,
    );
    expect(enviados, {
      'p_id_cita': 'cita-prueba',
      'p_motivo': 'Cambio de disponibilidad personal',
      'p_version_previa': 'version-congelada',
      'p_pago_reportado': true,
    });
    expect(respuesta.estadoCita, 'cancelada');
  });

  test('Motivos de 4 y 501 caracteres se rechazan antes de invocar la RPC', () {
    var llamadas = 0;
    final servicio = ServicioCancelacionesCitas(
      lectorUsuarioActualId: () => 'paciente',
      ejecutorRpc: (nombre, {parametros}) async {
        llamadas++;
        return datos();
      },
    );
    for (final motivo in ['abcd', List.filled(501, 'x').join()]) {
      expect(
        () => servicio.cancelar(
          GestionCancelacionCita.desdeMapa(datos()),
          motivo,
        ),
        throwsA(isA<ErrorAdelantoCita>()),
      );
    }
    expect(llamadas, 0);
  });

  test(
    'Verificar ingreso en una cancelación no llama a la RPC que confirma citas',
    () async {
      final servicio = ServicioCancelacionesCitas(
        lectorUsuarioActualId: () => 'profesional',
        ejecutorRpc: (nombre, {parametros}) async {
          expect(nombre, 'revisar_pago_cita_cancelada');
          expect(parametros!['p_recibido'], true);
          return datos(cancelada: true, rol: 'profesional');
        },
      );
      final resultado = await servicio.revisarPago(
        'cita-prueba',
        true,
        'Ingreso comprobado en la cuenta',
      );
      expect(resultado.estadoCita, 'cancelada');
    },
  );

  test('Referencia demasiado larga no inicia un registro de devolución', () {
    final servicio = ServicioCancelacionesCitas(
      lectorUsuarioActualId: () => 'profesional',
    );
    expect(
      () => servicio.registrarDevolucion(
        'cita-prueba',
        'ruta.png',
        List.filled(151, 'a').join(),
      ),
      throwsA(isA<ErrorAdelantoCita>()),
    );
  });

  testWidgets(
    'El paciente ve la revisión pendiente sin controles profesionales',
    (tester) async {
      final servicio = ServicioCancelacionesCitas(
        lectorUsuarioActualId: () => 'paciente',
        ejecutorRpc: (nombre, {parametros}) async => datos(
          cancelada: true,
          pago: 'pendiente_verificacion',
          devolucion: 'pendiente_verificacion',
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: PantallaGestionCancelacionCita(
            idCita: 'cita-prueba',
            servicio: servicio,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ingreso pendiente de verificación'), findsOneWidget);
      expect(find.text('Ingreso recibido'), findsNothing);
      expect(find.text('Adjuntar y registrar devolución'), findsNothing);
      expect(find.text('Revisar y cancelar cita'), findsNothing);
    },
  );

  testWidgets('Cancelar requiere una confirmación que muestra el monto', (
    tester,
  ) async {
    var cancelaciones = 0;
    final servicio = ServicioCancelacionesCitas(
      lectorUsuarioActualId: () => 'paciente',
      ejecutorRpc: (nombre, {parametros}) async {
        if (nombre == 'cancelar_cita_con_tratamiento_adelanto') {
          cancelaciones++;
          return datos(cancelada: true);
        }
        return datos();
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: PantallaGestionCancelacionCita(
          idCita: 'cita-prueba',
          servicio: servicio,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).first,
      'Cambio de horario personal',
    );
    await tester.ensureVisible(find.text('Revisar y cancelar cita'));
    await tester.tap(find.text('Revisar y cancelar cita'));
    await tester.pumpAndSettle();
    expect(find.text('Confirmar cancelación'), findsOneWidget);
    expect(find.textContaining('5.00'), findsWidgets);
    expect(cancelaciones, 0);
    await tester.tap(find.text('Volver'));
    await tester.pumpAndSettle();
    expect(cancelaciones, 0);
  });

  testWidgets(
    'Muestra resumen de la reserva e historial cronológico claro cuando ya no admite cancelación y sin botón manual de recarga',
    (tester) async {
      final servicio = ServicioCancelacionesCitas(
        lectorUsuarioActualId: () => 'profesional',
        ejecutorRpc: (nombre, {parametros}) async => {
          'id_cita': 'cita-expirada-1',
          'rol': 'profesional',
          'estado_cita': 'pendiente',
          'puede_cancelar': false,
          'version_previa': 'v1',
          'monto_adelanto': '0.00',
          'moneda': 'USD',
          'corresponde_devolucion': false,
          'estado_pago': 'no_reportado',
          'estado_devolucion': 'no_aplica',
          'cancelada_en': null,
          'actor': null,
          'motivo': null,
          'puede_revisar_pago': false,
          'puede_registrar_devolucion': false,
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          home: PantallaGestionCancelacionCita(
            idCita: 'cita-expirada-1',
            servicio: servicio,
            resumenCita: ResumenCitaParaHistorial(
              nombrePersona: 'John Chimbolema',
              rolPersona: 'Paciente',
              fechaLegible: 'Sábado 28 nov 2026',
              rangoHorario: '10:00 - 11:00 (60 min)',
              modalidad: 'Presencial',
              fechaSolicitudUtc: DateTime.utc(2026, 11, 27, 15, 0),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('tarjetaResumenGestionCancelacion')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('seccionHistorialGestionCita')),
        findsOneWidget,
      );
      expect(find.text('Historial de la reserva'), findsWidgets);
      expect(find.text('Paciente: John Chimbolema'), findsOneWidget);
      expect(find.text('Solicitud expirada sin confirmación'), findsOneWidget);
      expect(find.byIcon(Icons.refresh), findsNothing);
    },
  );

  test('Mensajes económicos distinguen pago no reportado por rol/estado, pago pendiente de verificación e ingreso verificado', () {
    // Paciente con adelanto no reportado y cancelación aún disponible
    final pacientePuedeCancelar = GestionCancelacionCita.desdeMapa(
      datos(
        cancelada: false,
        pago: 'no_reportado',
        devolucion: 'no_aplica',
        criterio: true,
        rol: 'paciente',
      ),
    );
    expect(
      pacientePuedeCancelar.textoConsecuencia,
      contains('Si ya transferiste'),
    );
    expect(
      pacientePuedeCancelar.textoConsecuencia,
      isNot(contains('Corresponde devolver')),
    );
    expect(
      pacientePuedeCancelar.textoConsecuencia,
      isNot(contains('adelanto recibido')),
    );

    // Paciente con adelanto no reportado cuando ya no puede cancelar (p. ej. rechazada)
    final pacienteSinCancelar = GestionCancelacionCita.desdeMapa({
      ...datos(
        cancelada: false,
        pago: 'no_reportado',
        devolucion: 'no_aplica',
        criterio: true,
        rol: 'paciente',
      ),
      'estado_cita': 'rechazada',
      'puede_cancelar': false,
    });
    expect(
      pacienteSinCancelar.textoConsecuencia,
      isNot(contains('Si ya transferiste')),
    );
    expect(
      pacienteSinCancelar.textoConsecuencia,
      isNot(contains('Corresponde devolver')),
    );

    // Profesional con adelanto no reportado (puede cancelar y ya cerrada)
    final profesionalPuedeCancelar = GestionCancelacionCita.desdeMapa(
      datos(
        cancelada: false,
        pago: 'no_reportado',
        devolucion: 'no_aplica',
        criterio: true,
        rol: 'profesional',
      ),
    );
    expect(
      profesionalPuedeCancelar.textoConsecuencia,
      isNot(contains('Si ya transferiste')),
    );
    expect(
      profesionalPuedeCancelar.textoConsecuencia,
      contains('no ha reportado ningún pago'),
    );
    expect(
      profesionalPuedeCancelar.textoConsecuencia,
      isNot(contains('Corresponde devolver')),
    );

    // Pago reportado pendiente de verificación
    final pagoEnRevision = GestionCancelacionCita.desdeMapa(
      datos(
        cancelada: false,
        pago: 'pendiente_verificacion',
        devolucion: 'pendiente_verificacion',
        criterio: true,
        rol: 'paciente',
      ),
    );
    expect(
      pagoEnRevision.textoConsecuencia,
      contains('pendiente de verificación'),
    );
    expect(
      pagoEnRevision.textoConsecuencia,
      contains('aún no figura como ingreso recibido'),
    );
    expect(
      pagoEnRevision.textoConsecuencia,
      contains('Cancelar no confirma el pago'),
    );

    // Ingreso verificado con devolución pendiente y con devolución registrada
    final recibidoPendiente = GestionCancelacionCita.desdeMapa(
      datos(
        cancelada: true,
        pago: 'recibido',
        devolucion: 'pendiente_devolucion',
        criterio: true,
      ),
    );
    expect(
      recibidoPendiente.textoConsecuencia,
      contains('devolución completa del adelanto recibido: \$5.00'),
    );

    final recibidoRegistrada = GestionCancelacionCita.desdeMapa(
      datos(
        cancelada: true,
        pago: 'recibido',
        devolucion: 'registrada',
        criterio: true,
      ),
    );
    expect(
      recibidoRegistrada.textoConsecuencia,
      contains('registró la devolución del adelanto verificado (\$5.00)'),
    );
  });

  testWidgets(
    'Historial de solicitud rechazada con fecha futura muestra título y detalle de rechazo y no duplica Ecuador en la fecha',
    (tester) async {
      final servicio = ServicioCancelacionesCitas(
        lectorUsuarioActualId: () => 'paciente',
        ejecutorRpc: (nombre, {parametros}) async => {
          'id_cita': 'cita-rechazada-futura',
          'rol': 'paciente',
          'estado_cita': 'rechazada',
          'puede_cancelar': false,
          'version_previa': '',
          'monto_adelanto': '5.00',
          'moneda': 'USD',
          'corresponde_devolucion': true,
          'estado_pago': 'no_reportado',
          'estado_devolucion': 'no_aplica',
          'cancelada_en': null,
          'actor': null,
          'motivo': null,
          'puede_revisar_pago': false,
          'puede_registrar_devolucion': false,
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          home: PantallaGestionCancelacionCita(
            idCita: 'cita-rechazada-futura',
            servicio: servicio,
            resumenCita: ResumenCitaParaHistorial(
              nombrePersona: 'Dra. Elena Viteri',
              rolPersona: 'Profesional',
              fechaLegible: 'Miércoles 16 dic 2026',
              rangoHorario: '10:00 - 11:00 (60 min)',
              modalidad: 'Presencial',
              fechaSolicitudUtc: DateTime.utc(2026, 12, 10, 15, 30),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Chip y bloque cronológico muestran Solicitud rechazada, nunca Etapa de cancelación cerrada
      expect(find.text('Solicitud rechazada'), findsNWidgets(2));
      expect(
        find.text(
          'El profesional rechazó la solicitud. El registro se conserva en tu historial.',
        ),
        findsOneWidget,
      );
      expect(find.text('Etapa de cancelación cerrada'), findsNothing);
      expect(find.textContaining('comenzó o concluyó'), findsNothing);
      expect(find.textContaining('Si ya transferiste'), findsNothing);

      // Fecha del historial contiene "Ecuador" una sola vez
      const textoFechaEsperado = 'Creada el 10/12/2026 10:30 (Ecuador).';
      expect(find.text(textoFechaEsperado), findsOneWidget);
      expect(RegExp('Ecuador').allMatches(textoFechaEsperado).length, 1);
    },
  );

  testWidgets(
    'La casilla de pago ya transferido se muestra al paciente y se oculta al profesional con adelanto sin pago reportado',
    (tester) async {
      // 1. Paciente: casilla visible y operativa (envuelta en Material)
      final servicioPaciente = ServicioCancelacionesCitas(
        lectorUsuarioActualId: () => 'paciente',
        ejecutorRpc: (nombre, {parametros}) async => datos(
          cancelada: false,
          pago: 'no_reportado',
          devolucion: 'no_aplica',
          criterio: true,
          rol: 'paciente',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: PantallaGestionCancelacionCita(
            key: const ValueKey('casilla-paciente'),
            idCita: 'cita-casilla-pac',
            servicio: servicioPaciente,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final casillaFinder = find.byType(CheckboxListTile);
      expect(casillaFinder, findsOneWidget);
      expect(
        find.text(
          'Ya realicé la transferencia aunque aún no adjunté comprobante',
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(casillaFinder);
      await tester.tap(casillaFinder);
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxListTile>(casillaFinder).value, isTrue);

      // 2. Profesional: casilla oculta aunque exista adelanto sin pago reportado
      final servicioProfesional = ServicioCancelacionesCitas(
        lectorUsuarioActualId: () => 'profesional',
        ejecutorRpc: (nombre, {parametros}) async => datos(
          cancelada: false,
          pago: 'no_reportado',
          devolucion: 'no_aplica',
          criterio: true,
          rol: 'profesional',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: PantallaGestionCancelacionCita(
            key: const ValueKey('casilla-profesional'),
            idCita: 'cita-casilla-prof',
            servicio: servicioProfesional,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CheckboxListTile), findsNothing);
      expect(
        find.text(
          'Ya realicé la transferencia aunque aún no adjunté comprobante',
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'ModoGestionReserva.historial muestra solo lectura sin formulario ni mutaciones',
    (tester) async {
      var escrituras = 0;
      final servicio = ServicioCancelacionesCitas(
        lectorUsuarioActualId: () => 'paciente',
        ejecutorRpc: (nombre, {parametros}) async {
          if (nombre != 'obtener_gestion_cancelacion') {
            escrituras++;
          }
          return datos(
            cancelada: false,
            pago: 'recibido',
            devolucion: 'no_aplica',
            criterio: true,
            rol: 'paciente',
          );
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          home: PantallaGestionCancelacionCita(
            idCita: 'cita-modo-historial',
            servicio: servicio,
            modo: ModoGestionReserva.historial,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Historial de la reserva'), findsWidgets);
      await tester.scrollUntilVisible(
        find.byKey(const Key('seccionHistorialGestionCita')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(
        find.byKey(const Key('seccionHistorialGestionCita')),
        findsOneWidget,
      );
      expect(find.text('Revisar y cancelar cita'), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(CheckboxListTile), findsNothing);
      expect(escrituras, 0);
    },
  );

  testWidgets(
    'ModoGestionReserva.cancelar oculta Ver historial de la reserva para paciente y lo conserva para profesional',
    (tester) async {
      var escrituras = 0;
      var rolActual = 'paciente';
      final servicio = ServicioCancelacionesCitas(
        lectorUsuarioActualId: () => rolActual,
        ejecutorRpc: (nombre, {parametros}) async {
          if (nombre != 'obtener_gestion_cancelacion') {
            escrituras++;
          }
          return datos(
            cancelada: false,
            pago: 'no_reportado',
            devolucion: 'no_aplica',
            criterio: true,
            rol: rolActual,
          );
        },
      );

      // 1. Para paciente: oculta cronologia inline y oculta "Ver historial de la reserva"
      await tester.pumpWidget(
        MaterialApp(
          home: PantallaGestionCancelacionCita(
            key: const Key('cancelar_paciente'),
            idCita: 'cita-modo-cancelar',
            servicio: servicio,
            modo: ModoGestionReserva.cancelar,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Cancelar cita'), findsOneWidget);
      expect(find.text('Resumen de la reserva'), findsOneWidget);
      expect(find.text('Revisar y cancelar cita'), findsOneWidget);
      expect(
        find.byKey(const Key('seccionHistorialGestionCita')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('botonVerHistorialDesdeCancelar')),
        findsNothing,
      );
      expect(find.text('Ver historial de la reserva'), findsNothing);
      expect(escrituras, 0);

      // 2. Para profesional: conserva "Ver historial de la reserva" intacto
      rolActual = 'profesional';
      await tester.pumpWidget(
        MaterialApp(
          home: PantallaGestionCancelacionCita(
            key: const Key('cancelar_profesional'),
            idCita: 'cita-modo-cancelar',
            servicio: servicio,
            modo: ModoGestionReserva.cancelar,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('botonVerHistorialDesdeCancelar')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(
        find.byKey(const Key('botonVerHistorialDesdeCancelar')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('botonVerHistorialDesdeCancelar')),
        findsOneWidget,
      );
      expect(escrituras, 0);

      await tester.tap(find.byKey(const Key('botonVerHistorialDesdeCancelar')));
      await tester.pumpAndSettle();

      expect(find.text('Historial de la reserva'), findsWidgets);
      await tester.scrollUntilVisible(
        find.byKey(const Key('seccionHistorialGestionCita')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(
        find.byKey(const Key('seccionHistorialGestionCita')),
        findsOneWidget,
      );
      expect(escrituras, 0);
    },
  );

  testWidgets(
    'HojaDetalleAdelantoCita oculta Ver historial y Cancelar cita inline al paciente y los conserva para profesional segun datos autorizados',
    (tester) async {
      var estadoAdelantoActual = 'pendiente_adelanto';
      var puedeCancelarReserva = true;
      var estadoCitaReserva = 'confirmada';
      var fallarGestionReserva = false;
      var rolActual = 'paciente';
      final servicio = ServicioAdelantosCitas(
        lectorUsuarioActualId: () => rolActual,
        generadorUrlTemporal: (bucket, rutaObjeto) async => null,
        ejecutorRpc: (nombre, {parametros}) async {
          if (nombre == 'obtener_detalle_adelanto_cita') {
            return <String, dynamic>{
              'id_cita': 'cita-detalle-1',
              'estado_adelanto': estadoAdelantoActual,
              'moneda': 'USD',
              'precio_consulta': '30.00',
              'monto_adelanto': '10.00',
              'saldo_despues_adelanto': '20.00',
              'condiciones_aceptadas': 'Plazo de 24h antes de la cita.',
              'banco_beneficiario': 'Banco Pichincha',
              'titular_beneficiario': 'Dra. Elena Viteri',
            };
          }
          if (nombre == 'obtener_gestion_cancelacion') {
            if (fallarGestionReserva) {
              throw const ErrorAdelantoCita('Sin datos autorizados de reserva');
            }
            return <String, dynamic>{
              ...datos(
                cancelada: estadoAdelantoActual == 'cancelado',
                pago: estadoAdelantoActual == 'verificado'
                    ? 'recibido'
                    : 'no_reportado',
                devolucion: 'no_aplica',
                criterio: true,
                rol: rolActual,
              ),
              'id_cita': 'cita-detalle-1',
              'estado_cita': estadoCitaReserva,
              'puede_cancelar': puedeCancelarReserva,
            };
          }
          throw StateError('RPC inesperada: $nombre');
        },
      );

      // 1. Vista del paciente (esProfesional: false): conserva Estado del adelanto y oculta Ver historial / Cancelar cita inline.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HojaDetalleAdelantoCita(
              key: const ValueKey('adelanto-paciente'),
              idCita: 'cita-detalle-1',
              esProfesional: false,
              servicio: servicio,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('tarjetaResumenAdelantoDetalle')),
        findsOneWidget,
      );
      expect(find.text('Estado del adelanto'), findsOneWidget);
      expect(
        find.byKey(const Key('botonVerHistorialAdelanto_cita-detalle-1')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('botonCancelarCitaAdelanto_cita-detalle-1')),
        findsNothing,
      );
      expect(find.text('Ver historial'), findsNothing);
      expect(find.text('Cancelar cita'), findsNothing);

      // 2. Vista del profesional (esProfesional: true): conserva Ver historial y Cancelar cita segun datos autorizados.
      rolActual = 'profesional';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HojaDetalleAdelantoCita(
              key: const ValueKey('adelanto-pendiente'),
              idCita: 'cita-detalle-1',
              esProfesional: true,
              servicio: servicio,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Cancelación e historial'), findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(const Key('botonVerHistorialAdelanto_cita-detalle-1')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(
        find.byKey(const Key('botonVerHistorialAdelanto_cita-detalle-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('botonCancelarCitaAdelanto_cita-detalle-1')),
        findsOneWidget,
      );

      // Si faltan datos autorizados de la reserva, no se habilita Cancelar cita
      // aunque el estado del adelanto sea pendiente_adelanto o verificado.
      fallarGestionReserva = true;
      estadoAdelantoActual = 'verificado';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HojaDetalleAdelantoCita(
              key: const ValueKey('adelanto-sin-datos-reserva'),
              idCita: 'cita-detalle-1',
              esProfesional: true,
              servicio: servicio,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('botonVerHistorialAdelanto_cita-detalle-1')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(
        find.byKey(const Key('botonVerHistorialAdelanto_cita-detalle-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('botonCancelarCitaAdelanto_cita-detalle-1')),
        findsNothing,
      );

      fallarGestionReserva = false;
      puedeCancelarReserva = false;
      for (final caso in <(String, String)>[
        ('cancelado', 'cancelada'),
        ('vencido_sin_pago', 'pendiente'),
      ]) {
        estadoAdelantoActual = caso.$1;
        estadoCitaReserva = caso.$2;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: HojaDetalleAdelantoCita(
                key: ValueKey('adelanto-${caso.$1}'),
                idCita: 'cita-detalle-1',
                esProfesional: true,
                servicio: servicio,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const Key('botonVerHistorialAdelanto_cita-detalle-1')),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        expect(
          find.byKey(const Key('botonVerHistorialAdelanto_cita-detalle-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonCancelarCitaAdelanto_cita-detalle-1')),
          findsNothing,
        );
      }
    },
  );

  testWidgets(
    'HojaDetalleAdelantoCita conserva el acceso del profesional a revision de pagos y devoluciones',
    (tester) async {
      final servicio = ServicioAdelantosCitas(
        lectorUsuarioActualId: () => 'profesional',
        generadorUrlTemporal: (bucket, rutaObjeto) async => null,
        ejecutorRpc: (nombre, {parametros}) async {
          if (nombre == 'obtener_detalle_adelanto_cita') {
            return <String, dynamic>{
              'id_cita': 'cita-prof-dev',
              'estado_adelanto': 'cancelado',
              'moneda': 'USD',
              'precio_consulta': '30.00',
              'monto_adelanto': '10.00',
              'saldo_despues_adelanto': '20.00',
              'condiciones_aceptadas': 'Plazo de 24h antes de la cita.',
              'banco_beneficiario': 'Banco Pichincha',
              'titular_beneficiario': 'Dra. Elena Viteri',
            };
          }
          if (nombre == 'obtener_gestion_cancelacion') {
            return <String, dynamic>{
              ...datos(
                cancelada: true,
                pago: 'pendiente_verificacion',
                devolucion: 'pendiente_verificacion',
                criterio: true,
                rol: 'profesional',
              ),
              'id_cita': 'cita-prof-dev',
              'puede_revisar_pago': true,
              'puede_registrar_devolucion': false,
            };
          }
          throw StateError('RPC inesperada: $nombre');
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HojaDetalleAdelantoCita(
              idCita: 'cita-prof-dev',
              esProfesional: true,
              servicio: servicio,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('botonVerHistorialAdelanto_cita-prof-dev')),
        200,
        scrollable: find.byType(Scrollable).first, // modificado
      );
      expect(find.text('Historial y devolución'), findsOneWidget);
      expect(
        find.byKey(const Key('botonCancelarCitaAdelanto_cita-prof-dev')),
        findsNothing,
      );

      await tester.tap(
        find.byKey(const Key('botonVerHistorialAdelanto_cita-prof-dev')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cancelación y devolución'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Ingreso recibido'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Ingreso recibido'), findsOneWidget);
    },
  );
}
