import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

void main() {
  group('AvisoTemporalBloom - avisos temporales flotantes unificados', () {
    testWidgets(
      'aparece flotante sin mover campos ni botones y desaparece automaticamente con tiempos coherentes',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Scaffold(
              body: Builder(
                builder: (context) => Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const TextField(key: Key('campoPruebaAviso')),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        key: const Key('botonExitoAviso'),
                        onPressed: () => AvisoTemporalBloom.mostrarExito(
                          context,
                          clave: const Key('avisoExitoPrueba'),
                          mensaje: 'Cambios guardados correctamente.',
                        ),
                        child: const Text('Guardar'),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        key: const Key('botonErrorAviso'),
                        onPressed: () => AvisoTemporalBloom.mostrarError(
                          context,
                          clave: const Key('avisoErrorPrueba'),
                          mensaje: 'No se pudo conectar con el servidor. Inténtalo nuevamente.',
                        ),
                        child: const Text('Error'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        final posicionCampoAntes = tester.getTopLeft(
          find.byKey(const Key('campoPruebaAviso')),
        );
        final posicionBotonAntes = tester.getTopLeft(
          find.byKey(const Key('botonExitoAviso')),
        );

        // 1. Aviso de exito: aparece sin mover controles y dura ~2.3s
        await tester.tap(find.byKey(const Key('botonExitoAviso')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('avisoExitoPrueba')), findsOneWidget);
        expect(find.text('Cambios guardados correctamente.'), findsOneWidget);
        expect(
          tester.getTopLeft(find.byKey(const Key('campoPruebaAviso'))),
          equals(posicionCampoAntes),
        );
        expect(
          tester.getTopLeft(find.byKey(const Key('botonExitoAviso'))),
          equals(posicionBotonAntes),
        );

        // Pasados 2.4s el aviso de exito desaparece automaticamente
        await tester.pump(const Duration(milliseconds: 2400));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('avisoExitoPrueba')), findsNothing);

        // 2. Aviso de error: permanece visible mas tiempo que el de exito (5s)
        await tester.tap(find.byKey(const Key('botonErrorAviso')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('avisoErrorPrueba')), findsOneWidget);

        // A los 2.5s aun sigue visible para poder leerlo
        await tester.pump(const Duration(milliseconds: 2500));
        await tester.pump();
        expect(find.byKey(const Key('avisoErrorPrueba')), findsOneWidget);

        // A los 5.2s acumulados desaparece automaticamente
        await tester.pump(const Duration(milliseconds: 2700));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('avisoErrorPrueba')), findsNothing);
      },
    );

    testWidgets(
      'reemplaza avisos repetidos sin acumularlos y permite descartar manualmente',
      (tester) async {
        var contador = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: ElevatedButton(
                    key: const Key('botonDispararAviso'),
                    onPressed: () {
                      contador += 1;
                      AvisoTemporalBloom.mostrarInformacion(
                        context,
                        clave: Key('aviso_$contador'),
                        mensaje: 'Aviso número $contador',
                      );
                    },
                    child: const Text('Mostrar aviso'),
                  ),
                ),
              ),
            ),
          ),
        );

        // Dispara 3 avisos seguidos rapidamente
        await tester.tap(find.byKey(const Key('botonDispararAviso')));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byKey(const Key('botonDispararAviso')));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byKey(const Key('botonDispararAviso')));
        await tester.pumpAndSettle();

        // Solo existe el ultimo aviso; los anteriores no quedaron en cola
        expect(find.text('Aviso número 1'), findsNothing);
        expect(find.text('Aviso número 2'), findsNothing);
        expect(find.text('Aviso número 3'), findsOneWidget);

        // Permite descartarlo deslizando horizontalmente
        await tester.drag(
          find.byKey(const Key('aviso_3')),
          const Offset(360, 0),
        );
        await tester.pumpAndSettle();

        // Tras descartarlo, no reaparece ningun aviso anterior de una cola
        expect(find.byType(SnackBar), findsNothing);
      },
    );

    testWidgets(
      'conserva accion de reintento en errores y no lanza excepciones al salir de una pantalla',
      (tester) async {
        var reintentos = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Builder(
              builder: (contextoInicio) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    key: const Key('botonAbrirDetalle'),
                    onPressed: () {
                      Navigator.of(contextoInicio).push(
                        MaterialPageRoute<void>(
                          builder: (_) => Scaffold(
                            appBar: AppBar(title: const Text('Detalle')),
                            body: Builder(
                              builder: (contextoDetalle) => Column(
                                children: [
                                  ElevatedButton(
                                    key: const Key('botonErrorReintento'),
                                    onPressed: () {
                                      AvisoTemporalBloom.mostrarError(
                                        contextoDetalle,
                                        clave: const Key('avisoConReintento'),
                                        mensaje: 'Error al guardar.',
                                        etiquetaAccion: 'Reintentar',
                                        alPulsarAccion: () {
                                          reintentos += 1;
                                        },
                                      );
                                    },
                                    child: const Text('Provocar error'),
                                  ),
                                  ElevatedButton(
                                    key: const Key('botonSalirConAviso'),
                                    onPressed: () {
                                      AvisoTemporalBloom.mostrarExito(
                                        contextoDetalle,
                                        mensaje: 'Operación completada.',
                                      );
                                      Navigator.of(contextoDetalle).pop();
                                      // Llamada tardia tras pop no debe lanzar error
                                      AvisoTemporalBloom.ocultarActual(
                                        contextoDetalle,
                                      );
                                    },
                                    child: const Text('Salir'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    child: const Text('Abrir'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('botonAbrirDetalle')));
        await tester.pumpAndSettle();

        // Muestra error con accion Reintentar
        await tester.tap(find.byKey(const Key('botonErrorReintento')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('avisoConReintento')), findsOneWidget);
        expect(find.text('Reintentar'), findsOneWidget);

        await tester.tap(find.text('Reintentar'));
        await tester.pumpAndSettle();
        expect(reintentos, equals(1));

        // Muestra aviso y sale de la pantalla inmediatamente sin errores
        await tester.tap(find.byKey(const Key('botonSalirConAviso')));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('botonAbrirDetalle')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
