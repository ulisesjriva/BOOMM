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
      find.byKey(const Key('gestionCancelacion_pendiente-0')),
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
      find.byKey(const Key('gestionCancelacion_pendiente-5')),
      findsOneWidget,
    );

    await _desplazarHasta(probador, const Key('pestanaCitasHistorial'), -300);
    await probador.tap(find.byKey(const Key('pestanaCitasHistorial')));
    await probador.pumpAndSettle();
    // La cita cancelada esta programada el 7 dic 2026 (dos semanas despues de 23-29 nov).
    await probador.tap(find.byKey(const Key('botonSemanaSiguienteHistorial')));
    await probador.pumpAndSettle();
    await probador.tap(find.byKey(const Key('botonSemanaSiguienteHistorial')));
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
      find.byKey(const Key('gestionCancelacion_cancelada')),
      findsOneWidget,
    );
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
    await _desplazarHasta(probador, const Key('gestionCancelacion_cita'), 300);
    await probador.tap(find.byKey(const Key('gestionCancelacion_cita')));
    await probador.pumpAndSettle();
    await probador.enterText(
      find.byType(TextField).first,
      'No podré asistir a la cita',
    );
    await _desplazarHastaTexto(probador, 'Revisar y cancelar cita');
    await probador.tap(find.text('Revisar y cancelar cita'));
    await probador.pumpAndSettle();
    expect(cancelaciones, 0);
    await probador.tap(find.text('Cancelar cita'));
    await probador.pumpAndSettle();
    expect(cancelaciones, 1);
    expect(find.text('Sin devolución pendiente'), findsOneWidget);

    await probador.pageBack();
    await probador.pumpAndSettle();
    expect(find.text('No tienes solicitudes pendientes'), findsOneWidget);
    await probador.tap(find.byKey(const Key('pestanaCitasHistorial')));
    await probador.pumpAndSettle();
    // La cita cancelada esta programada el 1 dic 2026 (semana siguiente a 23-29 nov).
    await probador.tap(find.byKey(const Key('botonSemanaSiguienteHistorial')));
    await probador.pumpAndSettle();
    expect(find.byKey(const Key('tarjetaCitaPaciente_cita')), findsOneWidget);
    expect(
      find.textContaining('Cita cancelada · consultar devolución'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('gestionCancelacion_cita')), findsOneWidget);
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
}

Future<void> _desplazarHastaTexto(WidgetTester probador, String texto) async {
  await probador.scrollUntilVisible(
    find.text(texto),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await probador.pumpAndSettle();
}
