import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boom/modulos/paciente/modelos/cita_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_mis_citas_paciente.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

Map<String, dynamic> _crearFilaCita(String id, int dia, String estado) => {
  'id_cita': id,
  'id_paciente': 'paciente-prueba',
  'id_profesional': 'profesional-prueba',
  'id_disponibilidad': 'horario-$id',
  'nombre_profesional': 'Profesional de prueba',
  'especialidad_profesional': 'Psicología Clínica',
  'modalidad_profesional': 'Virtual',
  'direccion_consultorio': '',
  'fecha': DateTime.utc(2026, 12, dia).toIso8601String().substring(0, 10),
  'hora_inicio': '10:00:00',
  'hora_fin': '11:00:00',
  'estado': estado,
};

Map<String, dynamic> _crearResumen(String id, String estado) => {
  'id_cita': id,
  'estado_adelanto': estado,
  'moneda': 'USD',
  'precio_consulta': '20.00',
  'monto_adelanto': '5.00',
  'saldo_despues_adelanto': '15.00',
};

ServicioCitasPaciente _crearServicioCitas(
  List<Map<String, dynamic>> Function() leerFilas,
) => ServicioCitasPaciente(
  lectorUsuarioActualId: () => 'paciente-prueba',
  proveedorAhoraUtc: () => DateTime.utc(2026, 11, 27, 15),
  ejecutorRpc: (nombre, [parametros]) async {
    if (nombre != 'listar_citas_paciente_propias') {
      throw StateError('RPC de citas inesperada: $nombre');
    }
    return leerFilas();
  },
);

Future<void> _desplazarHasta(
  WidgetTester probador,
  Key clave,
  double paso,
) async {
  await probador.scrollUntilVisible(
    find.byKey(clave),
    paso,
    scrollable: find.byType(Scrollable).first,
  );
  await probador.pumpAndSettle();
}

void main() {
  testWidgets('Ver más y las secciones conservan adelantos y devoluciones', (
    probador,
  ) async {
    final filas = <Map<String, dynamic>>[
      for (var indice = 0; indice < 6; indice++)
        _crearFilaCita('pendiente-$indice', indice + 1, 'pendiente'),
      _crearFilaCita('cancelada', 7, 'cancelada'),
    ];
    final resumenes = <Map<String, dynamic>>[
      for (var indice = 0; indice < 6; indice++)
        _crearResumen('pendiente-$indice', 'pendiente_adelanto'),
      _crearResumen('cancelada', 'cancelado'),
    ];
    final adelantos = ServicioAdelantosCitas(
      lectorUsuarioActualId: () => 'paciente-prueba',
      ejecutorRpc: (nombre, {parametros}) async {
        expect(nombre, 'listar_adelantos_citas_visibles');
        return resumenes;
      },
    );
    await probador.pumpWidget(
      MaterialApp(
        home: PantallaMisCitasPaciente(
          servicioCitas: _crearServicioCitas(() => filas),
          servicioAdelantos: adelantos,
          seccionInicial: SeccionMisCitas.pendientes,
        ),
      ),
    );
    await probador.pumpAndSettle();

    expect(find.byKey(const Key('pestanaCitasProximas')), findsOneWidget);
    expect(find.byKey(const Key('pestanaCitasPendientes')), findsOneWidget);
    expect(find.byKey(const Key('pestanaCitasHistorial')), findsOneWidget);
    // En la tarjeta compacta de Pendientes: aparece Ver mas -> y Realizar pago, sin enlaces inline
    expect(
      find.byKey(const Key('botonVerMasDetalleCita_pendiente-0')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('botonRealizarPagoTarjeta_pendiente-0')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('botonVerHistorialCita_pendiente-0')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('tarjetaCitaPaciente_pendiente-5')),
      findsNothing,
    );

    // En el detalle completo de pendiente-0: muestra resumen de adelanto, Historial y Cancelar cita
    await probador.tap(
      find.byKey(const Key('botonVerMasDetalleCita_pendiente-0')),
    );
    await probador.pumpAndSettle();
    expect(
      find.byKey(const Key('resumenAdelantoPaciente_pendiente-0')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('botonVerHistorialCita_pendiente-0')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('botonCancelarCita_pendiente-0')),
      findsOneWidget,
    );
    await probador.pageBack();
    await probador.pumpAndSettle();

    await _desplazarHasta(probador, const Key('botonVerMasCitas'), 300);
    await probador.tap(find.byKey(const Key('botonVerMasCitas')));
    await probador.pumpAndSettle();
    await _desplazarHasta(
      probador,
      const Key('botonVerMasDetalleCita_pendiente-5'),
      300,
    );
    await probador.tap(
      find.byKey(const Key('botonVerMasDetalleCita_pendiente-5')),
    );
    await probador.pumpAndSettle();
    expect(
      find.byKey(const Key('resumenAdelantoPaciente_pendiente-5')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('botonVerHistorialCita_pendiente-5')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('botonCancelarCita_pendiente-5')),
      findsOneWidget,
    );
    await probador.pageBack();
    await probador.pumpAndSettle();

    await _desplazarHasta(probador, const Key('pestanaCitasHistorial'), -300);
    await probador.tap(find.byKey(const Key('pestanaCitasHistorial')));
    await probador.pumpAndSettle();
    expect(
      find.byKey(const Key('tarjetaCitaPaciente_cancelada')),
      findsOneWidget,
    );
    await probador.tap(
      find.byKey(const Key('botonVerMasDetalleCita_cancelada')),
    );
    await probador.pumpAndSettle();
    expect(
      find.byKey(const Key('resumenAdelantoPaciente_cancelada')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('botonVerHistorialCita_cancelada')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('botonCancelarCita_cancelada')), findsNothing);
  });

  testWidgets('Cancelar actualiza los adelantos y mueve la cita al historial', (
    probador,
  ) async {
    var cancelada = false;
    var cancelaciones = 0;
    final adelantos = ServicioAdelantosCitas(
      lectorUsuarioActualId: () => 'paciente-prueba',
      ejecutorRpc: (nombre, {parametros}) async {
        if (nombre == 'listar_adelantos_citas_visibles') {
          return [
            _crearResumen(
              'cita',
              cancelada ? 'cancelado' : 'pendiente_adelanto',
            ),
          ];
        }
        if (nombre == 'cancelar_cita_con_tratamiento_adelanto') {
          expect(parametros?['p_version_previa'], 'version-prueba');
          expect(parametros?['p_pago_reportado'], false);
          cancelaciones++;
          cancelada = true;
        } else if (nombre != 'obtener_gestion_cancelacion') {
          throw StateError('RPC de gestión inesperada: $nombre');
        }
        return <String, dynamic>{
          'id_cita': 'cita',
          'rol': 'paciente',
          'estado_cita': cancelada ? 'cancelada' : 'pendiente',
          'puede_cancelar': !cancelada,
          'version_previa': 'version-prueba',
          'monto_adelanto': '5.00',
          'moneda': 'USD',
          'corresponde_devolucion': true,
          'estado_pago': 'no_reportado',
          'estado_devolucion': 'no_aplica',
          'cancelada_en': cancelada ? '2026-11-27T15:00:00Z' : null,
          'motivo': cancelada ? 'No podré asistir a la cita' : null,
          'puede_revisar_pago': false,
          'puede_registrar_devolucion': false,
        };
      },
    );
    await probador.pumpWidget(
      MaterialApp(
        home: PantallaMisCitasPaciente(
          servicioCitas: _crearServicioCitas(
            () => [
              _crearFilaCita('cita', 1, cancelada ? 'cancelada' : 'pendiente'),
            ],
          ),
          servicioAdelantos: adelantos,
          seccionInicial: SeccionMisCitas.pendientes,
        ),
      ),
    );
    await probador.pumpAndSettle();
    await probador.tap(find.byKey(const Key('botonVerMasDetalleCita_cita')));
    await probador.pumpAndSettle();
    await probador.tap(find.byKey(const Key('botonCancelarCita_cita')));
    await probador.pumpAndSettle();
    expect(find.byKey(const Key('seccionHistorialGestionCita')), findsNothing);
    expect(
      find.byKey(const Key('botonVerHistorialDesdeCancelar')),
      findsNothing,
    );
    expect(find.text('Ver historial de la reserva'), findsNothing);
    await probador.scrollUntilVisible(
      find.text('Revisar y cancelar cita'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await probador.enterText(
      find.byType(TextField).first,
      'No podré asistir a la cita',
    );
    await probador.tap(find.text('Revisar y cancelar cita'));
    await probador.pumpAndSettle();
    expect(cancelaciones, 0);
    await probador.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Cancelar cita'),
      ),
    );
    await probador.pumpAndSettle();
    expect(cancelaciones, 1);
    expect(find.text('Sin devolución pendiente'), findsOneWidget);

    await probador.pageBack();
    await probador.pumpAndSettle();
    await probador.pageBack();
    await probador.pumpAndSettle();
    expect(find.text('No tienes solicitudes pendientes'), findsOneWidget);
    await probador.tap(find.byKey(const Key('pestanaCitasHistorial')));
    await probador.pumpAndSettle();
    expect(find.byKey(const Key('tarjetaCitaPaciente_cita')), findsOneWidget);
    await probador.tap(find.byKey(const Key('botonVerMasDetalleCita_cita')));
    await probador.pumpAndSettle();
    expect(
      find.textContaining('Cita cancelada · consultar devolución'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('botonVerHistorialCita_cita')), findsOneWidget);
    expect(find.byKey(const Key('botonCancelarCita_cita')), findsNothing);
  });

  testWidgets(
    'Un fallo de adelantos se muestra sin perder las secciones de citas',
    (probador) async {
      final adelantos = ServicioAdelantosCitas(
        lectorUsuarioActualId: () => 'paciente-prueba',
        ejecutorRpc: (nombre, {parametros}) async {
          throw const ErrorAdelantoCita('Fallo de conexión de prueba');
        },
      );
      await probador.pumpWidget(
        MaterialApp(
          home: PantallaMisCitasPaciente(
            servicioCitas: _crearServicioCitas(
              () => [_crearFilaCita('cita', 1, 'pendiente')],
            ),
            servicioAdelantos: adelantos,
            seccionInicial: SeccionMisCitas.pendientes,
          ),
        ),
      );
      await probador.pumpAndSettle();
      expect(find.byKey(const Key('pestanaCitasPendientes')), findsOneWidget);
      expect(find.byKey(const Key('tarjetaCitaPaciente_cita')), findsOneWidget);
      expect(
        find.byKey(const Key('avisoErrorAdelantoPaciente_cita')),
        findsOneWidget,
      );
      expect(
        find.text('No se pudo comprobar el estado de adelanto de esta cita.'),
        findsOneWidget,
      );
      expect(probador.takeException(), isNull);
    },
  );

  testWidgets(
    'Ver historial consulta sin cancelar y Cancelar cita se oculta en vencidas, en curso o canceladas',
    (probador) async {
      var llamadasEscritura = 0;
      var rechazarCancelacion = true;
      final adelantos = ServicioAdelantosCitas(
        lectorUsuarioActualId: () => 'paciente-prueba',
        ejecutorRpc: (nombre, {parametros}) async {
          if (nombre == 'listar_adelantos_citas_visibles') {
            return <Map<String, dynamic>>[];
          }
          if (nombre == 'cancelar_cita_con_tratamiento_adelanto' ||
              nombre == 'cancelar_cita_con_adelanto') {
            llamadasEscritura++;
            if (rechazarCancelacion) {
              throw const ErrorAdelantoCita('No se pudo cancelar en servidor');
            }
          } else if (nombre != 'obtener_gestion_cancelacion') {
            throw StateError('RPC inesperada: $nombre');
          }
          return <String, dynamic>{
            'id_cita': parametros?['p_id_cita'] ?? 'conf-futura',
            'rol': 'paciente',
            'estado_cita': 'confirmada',
            'puede_cancelar': true,
            'version_previa': 'v1',
            'monto_adelanto': '0.00',
            'moneda': 'USD',
            'corresponde_devolucion': false,
            'estado_pago': 'no_reportado',
            'estado_devolucion': 'no_aplica',
            'puede_revisar_pago': false,
            'puede_registrar_devolucion': false,
          };
        },
      );

      final filas = <Map<String, dynamic>>[
        _crearFilaCita('conf-futura', 3, 'confirmada'),
        {
          ..._crearFilaCita('conf-en-curso', 27, 'confirmada'),
          'fecha': '2026-11-27',
          'hora_inicio': '09:30:00',
          'hora_fin': '10:30:00',
        },
        {
          ..._crearFilaCita('pend-vencida', 26, 'pendiente'),
          'fecha': '2026-11-26',
          'hora_inicio': '10:00:00',
          'hora_fin': '11:00:00',
        },
        _crearFilaCita('cita-cancelada', 4, 'cancelada'),
      ];

      await probador.pumpWidget(
        MaterialApp(
          home: PantallaMisCitasPaciente(
            servicioCitas: _crearServicioCitas(() => filas),
            servicioAdelantos: adelantos,
            seccionInicial: SeccionMisCitas.proximas,
          ),
        ),
      );
      await probador.pumpAndSettle();

      // En Próximas (dentro del detalle): la futura muestra Historial y Cancelar cita; la en curso solo Historial.
      await probador.tap(
        find.byKey(const Key('botonVerMasDetalleCita_conf-futura')),
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('botonVerHistorialCita_conf-futura')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('botonCancelarCita_conf-futura')),
        findsOneWidget,
      );
      await probador.pageBack();
      await probador.pumpAndSettle();

      await _desplazarHasta(
        probador,
        const Key('botonVerMasDetalleCita_conf-en-curso'),
        200,
      );
      await probador.tap(
        find.byKey(const Key('botonVerMasDetalleCita_conf-en-curso')),
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('botonVerHistorialCita_conf-en-curso')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('botonCancelarCita_conf-en-curso')),
        findsNothing,
      );

      // Abrir Historial desde Detalle de la cita: ventana flotante solo lectura, sin "Cerrar", sin tarjetas redundantes y con cierre mediante ×.
      await probador.tap(
        find.byKey(const Key('botonVerHistorialCita_conf-en-curso')),
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('hojaHistorialReservaPaciente_conf-en-curso')),
        findsOneWidget,
      );
      expect(find.text('Historial de la reserva'), findsOneWidget);
      expect(find.text('Cerrar'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(
            const Key('hojaHistorialReservaPaciente_conf-en-curso'),
          ),
          matching: find.text('Resumen de la reserva'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(
            const Key('hojaHistorialReservaPaciente_conf-en-curso'),
          ),
          matching: find.textContaining('Adelanto: \$0.00'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(
            const Key('capsulaCitaHistorialReserva_conf-en-curso'),
          ),
          matching: find.byIcon(Icons.calendar_today_outlined),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(
            const Key('capsulaCitaHistorialReserva_conf-en-curso'),
          ),
          matching: find.byIcon(Icons.access_time_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(
            const Key('capsulaCitaHistorialReserva_conf-en-curso'),
          ),
          matching: find.text('Cita con Profesional de prueba'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('seccionHistorialGestionCita')),
        findsOneWidget,
      );
      expect(find.text('Revisar y cancelar cita'), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(llamadasEscritura, 0);

      // Se cierra tocando la × superior derecha y permanece en Detalle de la cita.
      await probador.tap(
        find.byKey(const Key('botonCerrarHistorialReservaPaciente')),
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('hojaHistorialReservaPaciente_conf-en-curso')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('pantallaDetalleCitaPaciente_conf-en-curso')),
        findsOneWidget,
      );

      await probador.pageBack();
      await probador.pumpAndSettle();

      // Si falla la cancelación, conserva la cita y muestra error real.
      await _desplazarHasta(
        probador,
        const Key('botonVerMasDetalleCita_conf-futura'),
        -200,
      );
      await probador.tap(
        find.byKey(const Key('botonVerMasDetalleCita_conf-futura')),
      );
      await probador.pumpAndSettle();
      await probador.tap(
        find.byKey(const Key('botonCancelarCita_conf-futura')),
      );
      await probador.pumpAndSettle();
      expect(find.text('Cancelar cita'), findsOneWidget);
      await probador.enterText(
        find.byType(TextField).first,
        'Motivo válido de cancelación',
      );
      await probador.scrollUntilVisible(
        find.text('Revisar y cancelar cita'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await probador.pumpAndSettle();
      await probador.tap(find.text('Revisar y cancelar cita'));
      await probador.pumpAndSettle();
      await probador.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Cancelar cita'),
        ),
      );
      await probador.pumpAndSettle();
      expect(find.text('No se pudo cancelar en servidor'), findsWidgets);
      expect(llamadasEscritura, 1);

      await probador.pageBack();
      await probador.pumpAndSettle();
      await probador.pageBack();
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('tarjetaCitaPaciente_conf-futura')),
        findsOneWidget,
      );

      // En Historial: vencidas y canceladas muestran Historial y ocultan Cancelar cita en el detalle.
      await _desplazarHasta(probador, const Key('pestanaCitasHistorial'), -300);
      await probador.tap(find.byKey(const Key('pestanaCitasHistorial')));
      await probador.pumpAndSettle();
      await _desplazarHasta(
        probador,
        const Key('botonVerMasDetalleCita_pend-vencida'),
        200,
      );
      await probador.tap(
        find.byKey(const Key('botonVerMasDetalleCita_pend-vencida')),
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('botonVerHistorialCita_pend-vencida')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('botonCancelarCita_pend-vencida')),
        findsNothing,
      );
      await probador.pageBack();
      await probador.pumpAndSettle();

      await _desplazarHasta(
        probador,
        const Key('botonVerMasDetalleCita_cita-cancelada'),
        -200,
      );
      await probador.tap(
        find.byKey(const Key('botonVerMasDetalleCita_cita-cancelada')),
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('botonVerHistorialCita_cita-cancelada')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('botonCancelarCita_cita-cancelada')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Desde Adelanto respeta las mismas reglas de cancelacion para cita en curso, finalizada y futura cancelable',
    (probador) async {
      final adelantos = ServicioAdelantosCitas(
        lectorUsuarioActualId: () => 'paciente-prueba',
        generadorUrlTemporal: (bucket, rutaObjeto) async => null,
        ejecutorRpc: (nombre, {parametros}) async {
          final idCita = parametros?['p_id_cita'] as String? ?? '';
          if (nombre == 'listar_adelantos_citas_visibles') {
            return <Map<String, dynamic>>[
              _crearResumen('conf-futura-adelanto', 'verificado'),
              _crearResumen('conf-en-curso-adelanto', 'verificado'),
              _crearResumen('conf-finalizada-adelanto', 'verificado'),
            ];
          }
          if (nombre == 'obtener_detalle_adelanto_cita') {
            return <String, dynamic>{
              'id_cita': idCita,
              'estado_adelanto': 'verificado',
              'moneda': 'USD',
              'precio_consulta': '20.00',
              'monto_adelanto': '5.00',
              'saldo_despues_adelanto': '15.00',
              'condiciones_aceptadas': 'Plazo de 24h antes de la cita.',
              'banco_beneficiario': 'Banco Pichincha',
              'titular_beneficiario': 'Profesional de prueba',
            };
          }
          if (nombre == 'obtener_gestion_cancelacion') {
            final esFutura = idCita == 'conf-futura-adelanto';
            final esFinalizada = idCita == 'conf-finalizada-adelanto';
            return <String, dynamic>{
              'id_cita': idCita,
              'rol': 'paciente',
              'estado_cita': esFinalizada ? 'finalizada' : 'confirmada',
              'puede_cancelar': esFutura,
              'version_previa': esFutura ? 'v-futura' : null,
              'monto_adelanto': '5.00',
              'moneda': 'USD',
              'corresponde_devolucion': esFutura,
              'estado_pago': 'recibido',
              'estado_devolucion': esFutura
                  ? 'pendiente_devolucion'
                  : 'no_aplica',
              'puede_revisar_pago': false,
              'puede_registrar_devolucion': false,
            };
          }
          throw StateError('RPC inesperada: $nombre');
        },
      );

      final filas = <Map<String, dynamic>>[
        _crearFilaCita('conf-futura-adelanto', 3, 'confirmada'),
        {
          ..._crearFilaCita('conf-en-curso-adelanto', 27, 'confirmada'),
          'fecha': '2026-11-27',
          'hora_inicio': '09:30:00',
          'hora_fin': '10:30:00',
        },
        {
          ..._crearFilaCita('conf-finalizada-adelanto', 27, 'confirmada'),
          'fecha': '2026-11-27',
          'hora_inicio': '08:00:00',
          'hora_fin': '09:00:00',
        },
      ];

      await probador.pumpWidget(
        MaterialApp(
          home: PantallaMisCitasPaciente(
            servicioCitas: _crearServicioCitas(() => filas),
            servicioAdelantos: adelantos,
            seccionInicial: SeccionMisCitas.proximas,
          ),
        ),
      );
      await probador.pumpAndSettle();

      // 1. Cita en curso (con adelanto verificado): en Adelanto del paciente no duplica Ver historial ni Cancelar cita.
      await _desplazarHasta(
        probador,
        const Key('botonVerMasDetalleCita_conf-en-curso-adelanto'),
        200,
      );
      await probador.tap(
        find.byKey(const Key('botonVerMasDetalleCita_conf-en-curso-adelanto')),
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('botonVerHistorialCita_conf-en-curso-adelanto')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('botonCancelarCita_conf-en-curso-adelanto')),
        findsNothing,
      );
      await probador.tap(
        find.byKey(
          const Key('botonVerAdelantoPaciente_conf-en-curso-adelanto'),
        ),
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('tarjetaResumenAdelantoDetalle')),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const Key('botonVerHistorialAdelanto_conf-en-curso-adelanto'),
        ),
        findsNothing,
      );
      expect(
        find.byKey(
          const Key('botonCancelarCitaAdelanto_conf-en-curso-adelanto'),
        ),
        findsNothing,
      );
      await probador.pageBack();
      await probador.pumpAndSettle();
      await probador.pageBack();
      await probador.pumpAndSettle();

      // 2. Cita futura cancelable: en Detalle muestra Historial y Cancelar cita; en Adelanto del paciente oculta enlaces inline duplicados.
      await _desplazarHasta(
        probador,
        const Key('botonVerMasDetalleCita_conf-futura-adelanto'),
        -200,
      );
      await probador.tap(
        find.byKey(const Key('botonVerMasDetalleCita_conf-futura-adelanto')),
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('botonVerHistorialCita_conf-futura-adelanto')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('botonCancelarCita_conf-futura-adelanto')),
        findsOneWidget,
      );
      await probador.tap(
        find.byKey(const Key('botonVerAdelantoPaciente_conf-futura-adelanto')),
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('tarjetaResumenAdelantoDetalle')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('botonVerHistorialAdelanto_conf-futura-adelanto')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('botonCancelarCitaAdelanto_conf-futura-adelanto')),
        findsNothing,
      );
      expect(find.text('Ver historial'), findsNothing);
      expect(find.text('Cancelar cita'), findsNothing);
      await probador.pageBack();
      await probador.pumpAndSettle();
      await probador.pageBack();
      await probador.pumpAndSettle();

      // 3. Cita finalizada (en Historial, con adelanto verificado): tampoco muestra enlaces inline en Adelanto.
      await _desplazarHasta(probador, const Key('pestanaCitasHistorial'), -300);
      await probador.tap(find.byKey(const Key('pestanaCitasHistorial')));
      await probador.pumpAndSettle();
      await probador.tap(
        find.byKey(
          const Key('botonVerMasDetalleCita_conf-finalizada-adelanto'),
        ),
      );
      await probador.pumpAndSettle();
      await probador.tap(
        find.byKey(
          const Key('botonVerAdelantoPaciente_conf-finalizada-adelanto'),
        ),
      );
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('tarjetaResumenAdelantoDetalle')),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const Key('botonVerHistorialAdelanto_conf-finalizada-adelanto'),
        ),
        findsNothing,
      );
      expect(
        find.byKey(
          const Key('botonCancelarCitaAdelanto_conf-finalizada-adelanto'),
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Historial en Detalle de la cita abre ventana flotante desplazable con capsula lavanda, hitos reales coloreados y cierre con X sin boton Cerrar',
    (probador) async {
      // Viewport movil Android estandar del proyecto (1080x2400 @ 2.0)
      probador.view.physicalSize = const Size(1080, 2400);
      probador.view.devicePixelRatio = 2.0;
      addTearDown(() {
        probador.view.resetPhysicalSize();
        probador.view.resetDevicePixelRatio();
      });

      final adelantos = ServicioAdelantosCitas(
        lectorUsuarioActualId: () => 'paciente-prueba',
        ejecutorRpc: (nombre, {parametros}) async {
          if (nombre == 'listar_adelantos_citas_visibles') {
            return <Map<String, dynamic>>[];
          }
          if (nombre == 'obtener_gestion_cancelacion') {
            return <String, dynamic>{
              'id_cita': 'cita-hist-flotante',
              'rol': 'paciente',
              'estado_cita': 'cancelada',
              'puede_cancelar': false,
              'monto_adelanto': '0.00',
              'moneda': 'USD',
              'corresponde_devolucion': false,
              'estado_pago': 'recibido',
              'estado_devolucion': 'registrada',
              'actor': 'paciente',
              'cancelada_en': '2026-11-25T16:30:00Z',
              'motivo': 'Reprogramación personal solicitada con tiempo',
              'pago_revisado_en': '2026-11-24T14:00:00Z',
              'motivo_revision': 'Transferencia confirmada',
              'devolucion_registrada_en': '2026-11-26T18:15:00Z',
              'referencia_devolucion': 'DEV-9012',
              'puede_revisar_pago': false,
              'puede_registrar_devolucion': false,
            };
          }
          throw StateError('RPC inesperada: $nombre');
        },
      );

      final fila = <String, dynamic>{
        'id_cita': 'cita-hist-flotante',
        'id_paciente': 'paciente-prueba',
        'id_profesional': 'profesional-prueba',
        'id_disponibilidad': 'horario-hist-1',
        'nombre_profesional': 'Carlos Perez',
        'especialidad_profesional': 'Psicología Clínica',
        'modalidad_profesional': 'Virtual',
        'direccion_consultorio': '',
        'fecha': '2027-01-05',
        'hora_inicio': '09:00:00',
        'hora_fin': '09:45:00',
        'estado': 'cancelada',
        'fecha_solicitud': '2026-11-23T15:00:00Z',
      };

      await probador.pumpWidget(
        MaterialApp(
          theme: TemaPsicobloom.obtenerTema(),
          home: PantallaMisCitasPaciente(
            servicioCitas: _crearServicioCitas(() => [fila]),
            servicioAdelantos: adelantos,
            seccionInicial: SeccionMisCitas.historial,
          ),
        ),
      );
      await probador.pumpAndSettle();

      await probador.tap(
        find.byKey(const Key('botonVerMasDetalleCita_cita-hist-flotante')),
      );
      await probador.pumpAndSettle();

      await probador.tap(
        find.byKey(const Key('botonVerHistorialCita_cita-hist-flotante')),
      );
      await probador.pumpAndSettle();

      // Modal flotante abierto encima de Detalle de la cita
      final hoja = find.byKey(
        const Key('hojaHistorialReservaPaciente_cita-hist-flotante'),
      );
      expect(hoja, findsOneWidget);
      expect(
        find.byKey(const Key('barraSuperiorHistorialReservaPaciente')),
        findsOneWidget,
      );
      expect(find.text('Historial de la reserva'), findsOneWidget);
      expect(find.text('Cerrar'), findsNothing);
      expect(find.text('Resumen de la reserva'), findsNothing);
      expect(find.textContaining('Adelanto: \$0.00'), findsNothing);

      // Capsula lavanda con calendario, reloj, fecha/hora real y profesional sin overflow
      final capsula = find.byKey(
        const Key('capsulaCitaHistorialReserva_cita-hist-flotante'),
      );
      expect(capsula, findsOneWidget);
      expect(
        find.descendant(
          of: capsula,
          matching: find.byIcon(Icons.calendar_today_outlined),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: capsula,
          matching: find.byIcon(Icons.access_time_rounded),
        ),
        findsOneWidget,
      );
      expect(find.text('Martes 05 ene'), findsOneWidget);
      expect(find.text('09:00 - 09:45 (45 min)'), findsOneWidget);
      expect(find.text('Cita con Carlos Perez'), findsOneWidget);

      // Linea de tiempo desplazable con verde para pasos previos y lavanda/morado para el estado actual
      const paleta = PaletaPsicobloom.clasica;
      final circuloCompletado = probador.widget<Container>(
        find.byKey(const Key('iconoPasoHistorialReserva_0')),
      );
      final circuloActual = probador.widget<Container>(
        find.byKey(const Key('iconoPasoHistorialReserva_4')),
      );
      expect(
        (circuloCompletado.decoration! as BoxDecoration).color,
        equals(paleta.colorFondoExito),
      );
      expect(
        (circuloActual.decoration! as BoxDecoration).color,
        equals(paleta.colorLavanda),
      );

      await probador.drag(
        find.byKey(const Key('scrollHistorialReservaPaciente')),
        const Offset(0, -180),
      );
      await probador.pumpAndSettle();
      expect(
        find.textContaining('Referencia de devolución: DEV-9012'),
        findsOneWidget,
      );
      expect(probador.takeException(), isNull);

      // Cierra con la X discreta
      await probador.tap(
        find.byKey(const Key('botonCerrarHistorialReservaPaciente')),
      );
      await probador.pumpAndSettle();
      expect(hoja, findsNothing);
      expect(
        find.byKey(const Key('pantallaDetalleCitaPaciente_cita-hist-flotante')),
        findsOneWidget,
      );

      // Tambien en pantalla muy angosta (320px logicos) la hoja flotante y su capsula Wrap no generan overflow
      probador.view.physicalSize = const Size(640, 1280);
      await probador.pumpAndSettle();
      await probador.ensureVisible(
        find.byKey(const Key('botonVerHistorialCita_cita-hist-flotante')),
      );
      await probador.pumpAndSettle();
      await probador.tap(
        find.byKey(const Key('botonVerHistorialCita_cita-hist-flotante')),
      );
      await probador.pumpAndSettle();
      expect(hoja, findsOneWidget);
      expect(probador.takeException(), isNull);
    },
  );
}
