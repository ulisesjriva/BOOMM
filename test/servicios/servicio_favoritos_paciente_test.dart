import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:boom/modulos/paciente/controladores/gestor_favoritos.dart';
import 'package:boom/modulos/paciente/servicios/servicio_favoritos_paciente.dart';

void main() {
  late GestorFavoritos gestor;

  setUp(() {
    gestor = GestorFavoritos.instancia;
    gestor.limpiar();
    gestor.restablecerServicio();
  });

  tearDown(() {
    gestor.limpiar();
    gestor.restablecerServicio();
  });

  group('ServicioFavoritosPaciente - validacion de respuestas RPC', () {
    test('rechaza respuesta vacia o invalida en listarFavoritos y acepta lista vacia', () async {
      dynamic respuestaActual = const <dynamic>[];
      final servicio = ServicioFavoritosPaciente(
        lectorUsuarioActualId: () => 'pac-1',
        ejecutorRpc: (nombre, {parametros}) async => respuestaActual,
      );

      expect(await servicio.listarFavoritos(), isEmpty);

      for (final invalida in <dynamic>[
        null,
        'ok',
        <String, dynamic>{'id_profesional': 'prof-1'},
        <dynamic>['no-es-mapa'],
        <dynamic>[
          <String, dynamic>{'id_profesional': '   '},
        ],
      ]) {
        respuestaActual = invalida;
        await expectLater(
          servicio.listarFavoritos(),
          throwsA(isA<ErrorFavoritosPaciente>()),
        );
      }
    });

    test('rechaza respuestas vacias, incompletas o contradictorias al agregar y quitar', () async {
      dynamic respuestaActual;
      final servicio = ServicioFavoritosPaciente(
        lectorUsuarioActualId: () => 'pac-1',
        ejecutorRpc: (nombre, {parametros}) async => respuestaActual,
      );

      for (final invalida in <dynamic>[
        null,
        '',
        true,
        const <dynamic>[],
        <String, dynamic>{'es_favorito': true},
        <String, dynamic>{'id_profesional': '', 'es_favorito': true},
        <String, dynamic>{'id_profesional': 'prof-1'},
        <String, dynamic>{'id_profesional': 'prof-1', 'es_favorito': false},
      ]) {
        respuestaActual = invalida;
        await expectLater(
          servicio.agregarFavorito('prof-1'),
          throwsA(isA<ErrorFavoritosPaciente>()),
        );
      }

      respuestaActual = <String, dynamic>{
        'id_profesional': 'prof-1',
        'es_favorito': true,
      };
      await expectLater(
        servicio.quitarFavorito('prof-1'),
        throwsA(isA<ErrorFavoritosPaciente>()),
      );

      respuestaActual = <String, dynamic>{
        'id_profesional': 'prof-1',
        'id_usuario': 'usu-prof-1',
        'es_favorito': true,
      };
      final agregado = await servicio.agregarFavorito('prof-1');
      expect(agregado.idProfesional, 'prof-1');
      expect(agregado.idUsuario, 'usu-prof-1');
    });
  });

  group('GestorFavoritos - concurrencia y sesion con Completer', () {
    test('rechaza alternarFavoritoPersistente cuando no hay backend y no muta memoria', () async {
      const servicioSinBackend = ServicioFavoritosPaciente();
      expect(servicioSinBackend.tieneBackendDisponible, isFalse);

      final resultado = await gestor.alternarFavoritoPersistente(
        idProfesional: 'prof-1',
        servicio: servicioSinBackend,
      );

      expect(resultado.fueExitoso, isFalse);
      expect(resultado.ignoradoPorProceso, isFalse);
      expect(resultado.mensajeError, isNotNull);
      expect(gestor.favoritos.value, isEmpty);
    });

    test('un fallo tardio en un profesional no sobrescribe otro guardado exitoso concurrente', () async {
      final completadorProfA = Completer<dynamic>();
      final completadorProfB = Completer<dynamic>();

      final servicio = ServicioFavoritosPaciente(
        lectorUsuarioActualId: () => 'pac-1',
        ejecutorRpc: (nombre, {parametros}) {
          if (nombre == 'listar_favoritos_paciente') {
            return Future<dynamic>.value(const <dynamic>[]);
          }
          final idObjetivo = parametros?['p_id_profesional'];
          if (idObjetivo == 'prof-a') {
            return completadorProfA.future;
          }
          return completadorProfB.future;
        },
      );

      await gestor.cargarFavoritos(servicio: servicio);

      final futuroA = gestor.alternarFavoritoPersistente(
        idProfesional: 'prof-a',
        servicio: servicio,
      );
      final futuroB = gestor.alternarFavoritoPersistente(
        idProfesional: 'prof-b',
        servicio: servicio,
      );

      expect(gestor.enProceso.value, containsAll(<String>['prof-a', 'prof-b']));

      completadorProfB.complete(<String, dynamic>{
        'id_profesional': 'prof-b',
        'es_favorito': true,
      });
      final resultadoB = await futuroB;
      expect(resultadoB.fueExitoso, isTrue);
      expect(gestor.favoritos.value, equals(<String>{'prof-b'}));

      completadorProfA.completeError(
        const ErrorFavoritosPaciente('Fallo simulado en prof-a'),
      );
      final resultadoA = await futuroA;
      expect(resultadoA.fueExitoso, isFalse);
      expect(resultadoA.mensajeError, contains('Fallo simulado'));

      // prof-b debe seguir guardado tras el fallo de prof-a.
      expect(gestor.favoritos.value, equals(<String>{'prof-b'}));
      expect(gestor.enProceso.value, isEmpty);
    });

    test('descarta respuesta antigua y conserva bloqueo actual al reingresar con el mismo UID', () async {
      String? usuarioActual = 'pac-1';
      final completadoresAgregar = <Completer<dynamic>>[];

      final servicio = ServicioFavoritosPaciente(
        lectorUsuarioActualId: () => usuarioActual,
        ejecutorRpc: (nombre, {parametros}) {
          if (nombre == 'listar_favoritos_paciente') {
            return Future<dynamic>.value(const <dynamic>[]);
          }
          final completador = Completer<dynamic>();
          completadoresAgregar.add(completador);
          return completador.future;
        },
      );

      await gestor.cargarFavoritos(servicio: servicio);

      // Sesion 1 del mismo UID inicia guardado lento sobre prof-a.
      final futuroSesion1 = gestor.alternarFavoritoPersistente(
        idProfesional: 'prof-a',
        servicio: servicio,
      );
      expect(gestor.estaProcesando('prof-a'), isTrue);

      // Cierra sesion y vuelve a iniciar con el mismo UID.
      usuarioActual = null;
      gestor.limpiar();
      usuarioActual = 'pac-1';
      await gestor.cargarFavoritos(servicio: servicio);

      // Sesion 2 inicia un nuevo guardado sobre prof-a.
      final futuroSesion2 = gestor.alternarFavoritoPersistente(
        idProfesional: 'prof-a',
        servicio: servicio,
      );
      expect(completadoresAgregar, hasLength(2));
      expect(gestor.estaProcesando('prof-a'), isTrue);

      // La respuesta tardia de sesion 1 no debe mutar estado ni soltar el bloqueo actual.
      completadoresAgregar[0].complete(<String, dynamic>{
        'id_profesional': 'prof-a',
        'es_favorito': true,
      });
      final resultadoSesion1 = await futuroSesion1;
      expect(resultadoSesion1.ignoradoPorProceso, isTrue);
      expect(gestor.favoritos.value, isEmpty);
      expect(gestor.estaProcesando('prof-a'), isTrue);

      // Solo al completar sesion 2 se actualiza el estado y se libera el bloqueo.
      completadoresAgregar[1].complete(<String, dynamic>{
        'id_profesional': 'prof-a',
        'es_favorito': true,
      });
      final resultadoSesion2 = await futuroSesion2;
      expect(resultadoSesion2.fueExitoso, isTrue);
      expect(gestor.favoritos.value, equals(<String>{'prof-a'}));
      expect(gestor.estaProcesando('prof-a'), isFalse);
    });

    test('descarta carga antigua con error o datos si cambio la cuenta durante la espera', () async {
      String? usuarioActual = 'pac-1';
      final completadorCarga1 = Completer<dynamic>();

      final servicio = ServicioFavoritosPaciente(
        lectorUsuarioActualId: () => usuarioActual,
        ejecutorRpc: (nombre, {parametros}) {
          if (usuarioActual == 'pac-1') {
            return completadorCarga1.future;
          }
          return Future<dynamic>.value(<dynamic>[
            <String, dynamic>{'id_profesional': 'prof-pac-2'},
          ]);
        },
      );

      final futuroCarga1 = gestor.cargarFavoritos(servicio: servicio);

      usuarioActual = 'pac-2';
      await gestor.cargarFavoritos(servicio: servicio);
      expect(gestor.favoritos.value, equals(<String>{'prof-pac-2'}));

      completadorCarga1.completeError(
        const ErrorFavoritosPaciente('Error tardio de pac-1'),
      );
      await futuroCarga1;

      expect(gestor.favoritos.value, equals(<String>{'prof-pac-2'}));
      expect(gestor.errorCarga.value, isNull);
    });

    test('una carga lenta no sobrescribe favoritos guardados o quitados despues de iniciarse', () async {
      final completadorCarga = Completer<dynamic>();

      final servicio = ServicioFavoritosPaciente(
        lectorUsuarioActualId: () => 'pac-1',
        ejecutorRpc: (nombre, {parametros}) {
          if (nombre == 'listar_favoritos_paciente') {
            return completadorCarga.future;
          }
          if (nombre == 'agregar_favorito_paciente') {
            return Future<dynamic>.value(<String, dynamic>{
              'id_profesional': parametros?['p_id_profesional'],
              'es_favorito': true,
            });
          }
          return Future<dynamic>.value(<String, dynamic>{
            'id_profesional': parametros?['p_id_profesional'],
            'es_favorito': false,
          });
        },
      );

      final cargaLenta = gestor.cargarFavoritos(servicio: servicio);

      // Mientras listar_favoritos_paciente sigue en curso, el paciente guarda prof-nuevo.
      final guardado = await gestor.alternarFavoritoPersistente(
        idProfesional: 'prof-nuevo',
        servicio: servicio,
      );
      expect(guardado.fueExitoso, isTrue);
      expect(gestor.favoritos.value, equals(<String>{'prof-nuevo'}));

      // La carga antigua termina devolviendo solo prof-viejo; prof-nuevo debe conservarse.
      completadorCarga.complete(<dynamic>[
        <String, dynamic>{'id_profesional': 'prof-viejo'},
      ]);
      await cargaLenta;

      expect(
        gestor.favoritos.value,
        equals(<String>{'prof-viejo', 'prof-nuevo'}),
      );

      // Si inicia otra carga forzada lenta y luego se quita prof-viejo, al terminar no vuelve.
      final completadorSegundaCarga = Completer<dynamic>();
      final servicioSegundaCarga = ServicioFavoritosPaciente(
        lectorUsuarioActualId: () => 'pac-1',
        ejecutorRpc: (nombre, {parametros}) {
          if (nombre == 'listar_favoritos_paciente') {
            return completadorSegundaCarga.future;
          }
          return Future<dynamic>.value(<String, dynamic>{
            'id_profesional': parametros?['p_id_profesional'],
            'es_favorito': false,
          });
        },
      );

      final segundaCargaLenta = gestor.cargarFavoritos(
        servicio: servicioSegundaCarga,
        forzar: true,
      );
      final quitado = await gestor.alternarFavoritoPersistente(
        idProfesional: 'prof-viejo',
        servicio: servicioSegundaCarga,
      );
      expect(quitado.fueExitoso, isTrue);
      expect(gestor.favoritos.value, equals(<String>{'prof-nuevo'}));

      completadorSegundaCarga.complete(<dynamic>[
        <String, dynamic>{'id_profesional': 'prof-viejo'},
        <String, dynamic>{'id_profesional': 'prof-nuevo'},
      ]);
      await segundaCargaLenta;

      expect(gestor.favoritos.value, equals(<String>{'prof-nuevo'}));
    });

    test('una carga forzada mas reciente anula el resultado de una carga lenta anterior', () async {
      final completadoresCarga = <Completer<dynamic>>[];
      final servicio = ServicioFavoritosPaciente(
        lectorUsuarioActualId: () => 'pac-1',
        ejecutorRpc: (nombre, {parametros}) {
          final completador = Completer<dynamic>();
          completadoresCarga.add(completador);
          return completador.future;
        },
      );

      final cargaAntigua = gestor.cargarFavoritos(servicio: servicio);
      final cargaReciente = gestor.cargarFavoritos(
        servicio: servicio,
        forzar: true,
      );
      expect(completadoresCarga, hasLength(2));

      completadoresCarga[1].complete(<dynamic>[
        <String, dynamic>{'id_profesional': 'prof-reciente'},
      ]);
      await cargaReciente;
      expect(gestor.favoritos.value, equals(<String>{'prof-reciente'}));

      completadoresCarga[0].complete(<dynamic>[
        <String, dynamic>{'id_profesional': 'prof-obsoleto'},
      ]);
      await cargaAntigua;
      expect(gestor.favoritos.value, equals(<String>{'prof-reciente'}));
    });
  });
}
