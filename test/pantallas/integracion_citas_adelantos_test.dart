import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boom/modulos/paciente/modelos/cita_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_mis_citas_paciente.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';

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
    expect(
      find.byKey(const Key('tarjetaCitaPaciente_pendiente-5')),
      findsNothing,
    );

    await _desplazarHasta(probador, const Key('botonVerMasCitas'), 300);
    await probador.tap(find.byKey(const Key('botonVerMasCitas')));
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

    await _desplazarHasta(probador, const Key('pestanaCitasHistorial'), -300);
    await probador.tap(find.byKey(const Key('pestanaCitasHistorial')));
    await probador.pumpAndSettle();
    expect(
      find.byKey(const Key('tarjetaCitaPaciente_cancelada')),
      findsOneWidget,
    );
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
    await _desplazarHasta(probador, const Key('botonCancelarCita_cita'), 300);
    await probador.tap(find.byKey(const Key('botonCancelarCita_cita')));
    await probador.pumpAndSettle();
    expect(find.byKey(const Key('seccionHistorialGestionCita')), findsNothing);
    await probador.scrollUntilVisible(
      find.byKey(const Key('botonVerHistorialDesdeCancelar')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(
      find.byKey(const Key('botonVerHistorialDesdeCancelar')),
      findsOneWidget,
    );
    await probador.scrollUntilVisible(
      find.text('Revisar y cancelar cita'),
      -200,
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
    expect(find.text('No tienes solicitudes pendientes'), findsOneWidget);
    await probador.tap(find.byKey(const Key('pestanaCitasHistorial')));
    await probador.pumpAndSettle();
    expect(find.byKey(const Key('tarjetaCitaPaciente_cita')), findsOneWidget);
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

      // En Próximas: la futura muestra Ver historial y Cancelar cita; la en curso solo Ver historial.
      expect(
        find.byKey(const Key('botonVerHistorialCita_conf-futura')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('botonCancelarCita_conf-futura')),
        findsOneWidget,
      );
      await _desplazarHasta(
        probador,
        const Key('botonVerHistorialCita_conf-en-curso'),
        200,
      );
      expect(
        find.byKey(const Key('botonVerHistorialCita_conf-en-curso')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('botonCancelarCita_conf-en-curso')),
        findsNothing,
      );

      // Abrir Ver historial desde la cita en curso: solo lectura, sin formulario ni mutaciones.
      await probador.tap(
        find.byKey(const Key('botonVerHistorialCita_conf-en-curso')),
      );
      await probador.pumpAndSettle();
      expect(find.text('Historial de la reserva'), findsWidgets);
      await probador.scrollUntilVisible(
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
      expect(llamadasEscritura, 0);

      await probador.pageBack();
      await probador.pumpAndSettle();

      // Si falla la cancelación, conserva la cita y muestra error real.
      await _desplazarHasta(
        probador,
        const Key('botonCancelarCita_conf-futura'),
        -200,
      );
      await probador.tap(
        find.byKey(const Key('botonCancelarCita_conf-futura')),
      );
      await probador.pumpAndSettle();
      expect(find.text('Cancelar cita'), findsOneWidget);
      await probador.enterText(
        find.byType(TextField).first,
        'Motivo válido de cancelación',
      );
      await _desplazarHastaTexto(probador, 'Revisar y cancelar cita');
      await probador.tap(find.text('Revisar y cancelar cita'));
      await probador.pumpAndSettle();
      await probador.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Cancelar cita'),
        ),
      );
      await probador.pumpAndSettle();
      expect(find.text('No se pudo cancelar en servidor'), findsOneWidget);
      expect(llamadasEscritura, 1);

      await probador.pageBack();
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('tarjetaCitaPaciente_conf-futura')),
        findsOneWidget,
      );

      // En Historial: vencidas y canceladas muestran Ver historial y ocultan Cancelar cita.
      await _desplazarHasta(probador, const Key('pestanaCitasHistorial'), -300);
      await probador.tap(find.byKey(const Key('pestanaCitasHistorial')));
      await probador.pumpAndSettle();
      expect(
        find.byKey(const Key('botonVerHistorialCita_pend-vencida')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('botonCancelarCita_pend-vencida')),
        findsNothing,
      );
      await _desplazarHasta(
        probador,
        const Key('botonVerHistorialCita_cita-cancelada'),
        200,
      );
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

      // 1. Cita en curso (con adelanto verificado): desde Adelanto oculta Cancelar cita.
      await _desplazarHasta(
        probador,
        const Key('botonVerAdelantoPaciente_conf-en-curso-adelanto'),
        200,
      );
      await probador.tap(
        find.byKey(
          const Key('botonVerAdelantoPaciente_conf-en-curso-adelanto'),
        ),
      );
      await probador.pumpAndSettle();
      await probador.scrollUntilVisible(
        find.byKey(
          const Key('botonVerHistorialAdelanto_conf-en-curso-adelanto'),
        ),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(
        find.byKey(
          const Key('botonVerHistorialAdelanto_conf-en-curso-adelanto'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const Key('botonCancelarCitaAdelanto_conf-en-curso-adelanto'),
        ),
        findsNothing,
      );
      await probador.pageBack();
      await probador.pumpAndSettle();

      // 2. Cita futura cancelable: desde Adelanto muestra Ver historial y Cancelar cita.
      await _desplazarHasta(
        probador,
        const Key('botonVerAdelantoPaciente_conf-futura-adelanto'),
        -200,
      );
      await probador.tap(
        find.byKey(const Key('botonVerAdelantoPaciente_conf-futura-adelanto')),
      );
      await probador.pumpAndSettle();
      await probador.scrollUntilVisible(
        find.byKey(const Key('botonVerHistorialAdelanto_conf-futura-adelanto')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(
        find.byKey(const Key('botonVerHistorialAdelanto_conf-futura-adelanto')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('botonCancelarCitaAdelanto_conf-futura-adelanto')),
        findsOneWidget,
      );
      await probador.tap(
        find.byKey(const Key('botonCancelarCitaAdelanto_conf-futura-adelanto')),
      );
      await probador.pumpAndSettle();
      expect(find.text('Cancelar cita'), findsOneWidget);
      expect(find.text('Profesional: Profesional de prueba'), findsOneWidget);
      await probador.pageBack();
      await probador.pumpAndSettle();
      await probador.pageBack();
      await probador.pumpAndSettle();

      // 3. Cita finalizada (en Historial, con adelanto verificado): desde Adelanto oculta Cancelar cita.
      await _desplazarHasta(probador, const Key('pestanaCitasHistorial'), -300);
      await probador.tap(find.byKey(const Key('pestanaCitasHistorial')));
      await probador.pumpAndSettle();
      await _desplazarHasta(
        probador,
        const Key('botonVerAdelantoPaciente_conf-finalizada-adelanto'),
        200,
      );
      await probador.tap(
        find.byKey(
          const Key('botonVerAdelantoPaciente_conf-finalizada-adelanto'),
        ),
      );
      await probador.pumpAndSettle();
      await probador.scrollUntilVisible(
        find.byKey(
          const Key('botonVerHistorialAdelanto_conf-finalizada-adelanto'),
        ),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(
        find.byKey(
          const Key('botonVerHistorialAdelanto_conf-finalizada-adelanto'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const Key('botonCancelarCitaAdelanto_conf-finalizada-adelanto'),
        ),
        findsNothing,
      );
    },
  );
}

Future<void> _desplazarHastaTexto(WidgetTester probador, String texto) async {
  await probador.scrollUntilVisible(
    find.text(texto),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await probador.pumpAndSettle();
}
