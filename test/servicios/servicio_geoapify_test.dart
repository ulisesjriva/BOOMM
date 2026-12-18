import 'package:flutter_test/flutter_test.dart';
import 'package:boom/nucleo/servicios/servicio_geoapify.dart';

void main() {
  test(
    'Solo admite resultados geograficos validos dentro de la zona de Riobamba',
    () {
      final resultados = ServicioGeoapify.interpretarRespuesta({
        'resultados': [
          {
            'direccion': 'Parque Maldonado, Riobamba',
            'latitud': -1.67098,
            'longitud': -78.64712,
          },
          {'direccion': 'Quito', 'latitud': -0.18, 'longitud': -78.46},
          {'direccion': 'Error', 'latitud': double.nan, 'longitud': -78.64},
          {'direccion': 'Error', 'latitud': -1.67, 'longitud': double.infinity},
          {'direccion': '', 'latitud': -1.67, 'longitud': -78.64},
          {'direccion': 'Error', 'latitud': '-1.67', 'longitud': -78.64},
        ],
      });
      expect(resultados, hasLength(1));
      expect(resultados.single.direccion, contains('Maldonado'));
    },
  );
  test(
    'Una busqueda sin resultados se conserva vacia; no inventa coordenadas',
    () {
      expect(
        ServicioGeoapify.interpretarRespuesta({'resultados': []}),
        isEmpty,
      );
      expect(
        () => ServicioGeoapify.interpretarRespuesta({'error': 'interno'}),
        throwsA(isA<ErrorGeoapify>()),
      );
    },
  );
  test('Distingue sesion caducada, cuota y cuenta inactiva sin filtrar errores tecnicos', () {
    expect(ServicioGeoapify.mensajeError(401), contains('sesión'));
    expect(ServicioGeoapify.mensajeError(403), contains('cuenta'));
    expect(
      ServicioGeoapify.mensajeError(429, 'CUOTA_MAPA'),
      contains('límite gratuito'),
    );
    expect(ServicioGeoapify.mensajeError(503), contains('todavía'));
  });
  test('Valida la direccion antes de hacer una llamada remota', () async {
    await expectLater(
      const ServicioGeoapify().buscarDireccion('a'),
      throwsA(isA<ErrorGeoapify>()),
    );
    await expectLater(
      const ServicioGeoapify().autocompletarDireccion('Av.'),
      throwsA(isA<ErrorGeoapify>()),
    );
  });

  test('Autocompletado admite texto parcial valido, envia modo autocompletar, extrae nombre y direccion, limita a 5 y conserva compatibilidad con buscarDireccion', () async {
    final cuerposEnviados = <Map<String, dynamic>>[];
    final servicio = ServicioGeoapify(
      invocadorFuncion: (cuerpo) async {
        cuerposEnviados.add(Map<String, dynamic>.from(cuerpo));
        return <String, dynamic>{
          'resultados': <Map<String, dynamic>>[
            {
              'nombre': 'Unidad Educativa La Dolorosa',
              'direccion': 'Unidad Educativa La Dolorosa, Primera Constituyente, Riobamba',
              'latitud': -1.6714,
              'longitud': -78.6481,
            },
            {
              'nombre': 'Barrio La Dolorosa',
              'direccion': 'Parroquia Maldonado, Riobamba',
              'latitud': -1.6865,
              'longitud': -78.6442,
            },
            {
              'nombre': 'Lugar 3',
              'direccion': 'Calle 3, Riobamba',
              'latitud': -1.6701,
              'longitud': -78.6491,
            },
            {
              'nombre': 'Lugar 4',
              'direccion': 'Calle 4, Riobamba',
              'latitud': -1.6702,
              'longitud': -78.6492,
            },
            {
              'nombre': 'Fuera de Riobamba (Ambato)',
              'direccion': 'Ambato, Tungurahua',
              'latitud': -1.2490,
              'longitud': -78.6167,
            },
            {
              'nombre': 'Lugar 5',
              'direccion': 'Calle 5, Riobamba',
              'latitud': -1.6703,
              'longitud': -78.6493,
            },
            {
              'nombre': 'Lugar 6 excedente',
              'direccion': 'Calle 6, Riobamba',
              'latitud': -1.6704,
              'longitud': -78.6494,
            },
          ],
        };
      },
    );

    final sugerencias = await servicio.autocompletarDireccion('Dol');
    expect(cuerposEnviados.single, <String, dynamic>{
      'texto': 'Dol',
      'modo': 'autocompletar',
    });
    expect(sugerencias, hasLength(5));
    expect(sugerencias.first.nombreVisible, 'Unidad Educativa La Dolorosa');
    expect(
      sugerencias.first.direccionVisible,
      'Primera Constituyente, Riobamba',
    );
    expect(sugerencias.first.latitud, closeTo(-1.6714, 1e-6));
    expect(sugerencias.first.longitud, closeTo(-78.6481, 1e-6));
    expect(sugerencias[1].nombreVisible, 'Barrio La Dolorosa');
    expect(sugerencias[1].direccionVisible, 'Parroquia Maldonado, Riobamba');
    expect(
      sugerencias[1].etiquetaCompleta,
      'Barrio La Dolorosa, Parroquia Maldonado, Riobamba',
    );
    expect(sugerencias.any((s) => s.nombreVisible.contains('Ambato')), isFalse);

    await servicio.buscarDireccion('Parque Maldonado');
    expect(cuerposEnviados.last, <String, dynamic>{
      'texto': 'Parque Maldonado',
      'modo': 'buscar',
    });
  });

  test(
    'Distingue cero resultados reales del proveedor frente a fallo de conexion',
    () async {
      final servicioVacio = ServicioGeoapify(
        invocadorFuncion: (_) async => const <String, dynamic>{
          'resultados': <dynamic>[],
        },
      );
      expect(
        await servicioVacio.autocompletarDireccion('Inexistente'),
        isEmpty,
      );

      final servicioFalloRed = ServicioGeoapify(
        invocadorFuncion: (_) async => throw Exception('SocketException'),
      );
      await expectLater(
        servicioFalloRed.autocompletarDireccion('Dolorosa'),
        throwsA(
          isA<ErrorGeoapify>().having(
            (e) => e.mensaje,
            'mensaje',
            contains('conexión'),
          ),
        ),
      );
    },
  );
}
