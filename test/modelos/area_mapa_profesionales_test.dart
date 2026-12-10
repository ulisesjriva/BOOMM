import 'package:flutter_test/flutter_test.dart';

import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/modelos/area_mapa_profesionales.dart';
import 'package:boom/modulos/paciente/modelos/ruta_consultorio.dart';

Profesional _crearProfesional({
  required String id,
  String? idProfesional,
  required String nombre,
  required double latitud,
  required double longitud,
  String direccion = 'Av. Daniel León Borja y Lavalle, Riobamba',
  String especialidad = 'Psicología Clínica',
  bool tieneUbicacion = true,
}) {
  return Profesional(
    id: id,
    idProfesional: idProfesional ?? id,
    nombre: nombre,
    especialidad: especialidad,
    especialidades: <String>[especialidad],
    modalidad: 'Presencial',
    disponibilidadTexto: 'Consulta disponible',
    distanciaTexto: direccion,
    direccionConsultorio: direccion,
    latitud: latitud,
    longitud: longitud,
    tieneUbicacion: tieneUbicacion,
  );
}

void main() {
  group('AgrupadorMapaProfesionales - Nivel 1 y Nivel 2', () {
    test('Agrupa correctamente 1, 5, 20 y 50 profesionales en una misma ubicacion sin limites', () {
      for (final cantidad in <int>[1, 5, 20, 50]) {
        final profesionales = List<Profesional>.generate(
          cantidad,
          (i) => _crearProfesional(
            id: 'prof-${cantidad - i}',
            nombre: 'Profesional ${(cantidad - i).toString().padLeft(2, '0')}',
            latitud: -1.66850,
            longitud: -78.65120,
            direccion:
                'Torre Médica Central, Av. Daniel León Borja, Consultorio ${i + 1}',
          ),
        );

        // Incluso al maximo zoom (19), quienes comparten edificio siguen agrupados.
        final areas = AgrupadorMapaProfesionales.agrupar(
          profesionales: profesionales,
          zoomActual: 19.0,
        );

        expect(areas, hasLength(1));
        final area = areas.first;
        expect(area.cantidadProfesionales, cantidad);
        expect(area.cantidadUbicaciones, 1);
        expect(area.agrupaMultiplesUbicaciones, isFalse);
        expect(area.esIndividual, cantidad == 1);
        expect(area.esAgrupada, cantidad > 1);
        expect(area.profesionales.first.nombre, 'Profesional 01');
        expect(
          area.profesionales.last.nombre,
          'Profesional ${cantidad.toString().padLeft(2, '0')}',
        );
      }
    });

    test('No asume que dos edificios cercanos con direcciones distintas son el mismo edificio', () {
      // Dos edificios a ~35 metros entre si con direcciones distintas.
      final edificioA = _crearProfesional(
        id: 'prof-a',
        nombre: 'Dra. Ana Morales',
        latitud: -1.66850,
        longitud: -78.65120,
        direccion: 'Av. Daniel León Borja y Lavalle',
      );
      final edificioB = _crearProfesional(
        id: 'prof-b',
        nombre: 'Dr. Bruno Paredes',
        latitud: -1.66882,
        longitud: -78.65120,
        direccion: 'Calle Francia y Olmedo',
      );

      final ubicaciones = AgrupadorMapaProfesionales.agruparPorMismaUbicacion(
        <Profesional>[edificioA, edificioB],
      );
      expect(ubicaciones, hasLength(2));

      // Con zoom alejado (14), se agrupan visualmente en un area con 2 ubicaciones.
      final areasAlejadas = AgrupadorMapaProfesionales.agrupar(
        profesionales: <Profesional>[edificioA, edificioB],
        zoomActual: 14.0,
      );
      expect(areasAlejadas, hasLength(1));
      expect(areasAlejadas.first.cantidadProfesionales, 2);
      expect(areasAlejadas.first.cantidadUbicaciones, 2);
      expect(areasAlejadas.first.agrupaMultiplesUbicaciones, isTrue);

      // Al acercar a zoom 17+, se separan en dos marcadores distintos.
      final areasCercanas = AgrupadorMapaProfesionales.agrupar(
        profesionales: <Profesional>[edificioA, edificioB],
        zoomActual: 17.0,
      );
      expect(areasCercanas, hasLength(2));
      expect(areasCercanas.every((a) => a.cantidadUbicaciones == 1), isTrue);
    });

    test('Separa edificios distintos al hacer zoom sin desagrupar el edificio compartido', () {
      final profesionales = <Profesional>[
        for (var i = 1; i <= 5; i++)
          _crearProfesional(
            id: 'ed1-$i',
            nombre: 'Edificio Uno Prof $i',
            latitud: -1.66850,
            longitud: -78.65120,
            direccion: 'Centro Médico Norte, Piso $i',
          ),
        _crearProfesional(
          id: 'ed2-1',
          nombre: 'Edificio Dos Prof 1',
          latitud: -1.66950,
          longitud: -78.65120,
          direccion: 'Calle Primera Constituyente 45',
        ),
      ];

      // Distancia entre edificios ~111 m: a zoom 14 (~497 m radio) estan juntos.
      final alejado = AgrupadorMapaProfesionales.agrupar(
        profesionales: profesionales,
        zoomActual: 14.0,
      );
      expect(alejado, hasLength(1));
      expect(alejado.first.cantidadProfesionales, 6);
      expect(alejado.first.cantidadUbicaciones, 2);

      // A zoom 17 (separacion de ubicaciones), el edificio con 5 sigue agrupado
      // y el segundo edificio queda separado como marcador individual.
      final acercado = AgrupadorMapaProfesionales.agrupar(
        profesionales: profesionales,
        zoomActual: 17.0,
      );
      expect(acercado, hasLength(2));
      final grupoEdificio1 = acercado.firstWhere(
        (a) => a.cantidadProfesionales == 5,
      );
      final grupoEdificio2 = acercado.firstWhere(
        (a) => a.cantidadProfesionales == 1,
      );
      expect(grupoEdificio1.cantidadUbicaciones, 1);
      expect(grupoEdificio2.cantidadUbicaciones, 1);
    });

    test('Ordena areas por cercania al paciente y profesionales dentro de cada area A-Z con tildes', () {
      const paciente = CoordenadaMapa(latitud: -1.67000, longitud: -78.64700);
      final profesionales = <Profesional>[
        // Ubicacion lejana (~2.2 km)
        _crearProfesional(
          id: 'lejos-1',
          nombre: 'Carlos Zapata',
          latitud: -1.65000,
          longitud: -78.64700,
          direccion: 'Av. Lizarzaburu Norte',
        ),
        // Ubicacion cercana (~110 m) con varios nombres desordenados y con tildes
        _crearProfesional(
          id: 'cerca-3',
          nombre: 'Sofía Velasco',
          latitud: -1.67100,
          longitud: -78.64700,
          direccion: 'Calle Guayaquil 120',
        ),
        _crearProfesional(
          id: 'cerca-1',
          nombre: 'Ángel Álvarez',
          latitud: -1.67100,
          longitud: -78.64700,
          direccion: 'Calle Guayaquil 120',
        ),
        _crearProfesional(
          id: 'cerca-2',
          nombre: 'Beatriz Mendoza',
          latitud: -1.67100,
          longitud: -78.64700,
          direccion: 'Calle Guayaquil 120',
        ),
      ];

      final areas = AgrupadorMapaProfesionales.agrupar(
        profesionales: profesionales,
        zoomActual: 16.0,
        ubicacionPaciente: paciente,
      );

      expect(areas, hasLength(2));
      // Primero el area mas cercana al paciente
      expect(areas.first.titulo, 'Calle Guayaquil 120');
      expect(areas.first.distanciaMetrosPaciente, isNotNull);
      expect(
        areas.first.distanciaMetrosPaciente!,
        lessThan(areas.last.distanciaMetrosPaciente!),
      );
      // Dentro del area, orden alfabetico estricto A-Z
      expect(areas.first.profesionales.map((p) => p.nombre).toList(), <String>[
        'Ángel Álvarez',
        'Beatriz Mendoza',
        'Sofía Velasco',
      ]);
    });

    test('Deduplica al mismo profesional dentro de un area sin excluirlo en ubicaciones distintas', () {
      final profesionales = <Profesional>[
        // Duplicado en la misma ubicacion (mismo idProfesional)
        _crearProfesional(
          id: 'u-1',
          idProfesional: 'prof-canon-1',
          nombre: 'Dra. Elena Ruiz',
          latitud: -1.66850,
          longitud: -78.65120,
          direccion: 'Av. Daniel León Borja',
        ),
        _crearProfesional(
          id: 'u-1-dup',
          idProfesional: 'prof-canon-1',
          nombre: 'Dra. Elena Ruiz',
          latitud: -1.66850,
          longitud: -78.65120,
          direccion: 'Av. Daniel León Borja',
        ),
        // Mismo profesional en otra ubicacion diferente (separada)
        _crearProfesional(
          id: 'u-1-sede2',
          idProfesional: 'prof-canon-1',
          nombre: 'Dra. Elena Ruiz',
          latitud: -1.67850,
          longitud: -78.64120,
          direccion: 'Av. Canónigo Ramos',
        ),
      ];

      final areas = AgrupadorMapaProfesionales.agrupar(
        profesionales: profesionales,
        zoomActual: 17.0,
      );

      expect(areas, hasLength(2));
      expect(areas[0].cantidadProfesionales, 1);
      expect(areas[1].cantidadProfesionales, 1);
    });

    test('Ignora profesionales sin coordenadas validas y funciona sin ubicacion del paciente', () {
      final profesionales = <Profesional>[
        _crearProfesional(
          id: 'sin-coords',
          nombre: 'Dr. Virtual Sin Pin',
          latitud: 0.0,
          longitud: 0.0,
          tieneUbicacion: false,
        ),
        _crearProfesional(
          id: 'con-coords',
          nombre: 'Dra. Lucía Torres',
          latitud: -1.67098,
          longitud: -78.64712,
          direccion: 'Parque Maldonado',
        ),
      ];

      final areas = AgrupadorMapaProfesionales.agrupar(
        profesionales: profesionales,
        zoomActual: 15.0,
        ubicacionPaciente: null,
      );

      expect(areas, hasLength(1));
      expect(areas.first.profesionales.single.id, 'con-coords');
      expect(areas.first.distanciaMetrosPaciente, isNull);
    });

    test('Mantiene separadas torres distintas proximas en Nivel 1 y las agrupa por area al alejar', () {
      final profesionales = <Profesional>[
        _crearProfesional(
          id: 'tn-1',
          nombre: 'Dra. Carla Gómez',
          latitud: -1.66850,
          longitud: -78.65120,
          direccion: 'Torre Norte, Av. Daniel León Borja, Consultorio 1',
        ),
        _crearProfesional(
          id: 'tn-2',
          nombre: 'Dr. Diego Luna',
          latitud: -1.66850,
          longitud: -78.65120,
          direccion: 'Torre Norte, Av. Daniel León Borja, Consultorio 2',
        ),
        // ~9 metros de distancia (<= 15 m), pero en otra torre del complejo.
        _crearProfesional(
          id: 'ts-1',
          nombre: 'Lic. Elena Paredes',
          latitud: -1.66858,
          longitud: -78.65120,
          direccion: 'Torre Sur, Av. Daniel León Borja, Consultorio 1',
        ),
      ];

      final ubicaciones = AgrupadorMapaProfesionales.agruparPorMismaUbicacion(
        profesionales,
      );
      expect(ubicaciones, hasLength(2));

      // Al alejar el mapa, ambas torres se agrupan visualmente en 1 area.
      final alejado = AgrupadorMapaProfesionales.agrupar(
        profesionales: profesionales,
        zoomActual: 15.0,
      );
      expect(alejado, hasLength(1));
      expect(alejado.first.cantidadProfesionales, 3);
      expect(alejado.first.cantidadUbicaciones, 2);

      // Al acercar a zoom 17+, las torres se separan pero Torre Norte conserva sus 2 profesionales.
      final acercado = AgrupadorMapaProfesionales.agrupar(
        profesionales: profesionales,
        zoomActual: 17.0,
      );
      expect(acercado, hasLength(2));
      final torreNorte = acercado.firstWhere(
        (a) => a.cantidadProfesionales == 2,
      );
      final torreSur = acercado.firstWhere((a) => a.cantidadProfesionales == 1);
      expect(torreNorte.cantidadUbicaciones, 1);
      expect(torreSur.cantidadUbicaciones, 1);
    });

    test('Ordena por nombre real ignorando prefijos profesionales y mantiene desempate estable', () {
      final profesionales = <Profesional>[
        _crearProfesional(
          id: 'p-zac',
          nombre: 'Dr. Zacarías Pérez',
          latitud: -1.66850,
          longitud: -78.65120,
        ),
        _crearProfesional(
          id: 'p-hom-2',
          nombre: 'Dra. Ana Morales',
          latitud: -1.66850,
          longitud: -78.65120,
        ),
        _crearProfesional(
          id: 'p-bea',
          nombre: 'Lic. Beatriz Castro',
          latitud: -1.66850,
          longitud: -78.65120,
        ),
        _crearProfesional(
          id: 'p-hom-1',
          nombre: 'Dra. Ana Morales',
          latitud: -1.66850,
          longitud: -78.65120,
        ),
        _crearProfesional(
          id: 'p-and',
          nombre: 'Dr. Andrés Vega',
          latitud: -1.66850,
          longitud: -78.65120,
        ),
      ];

      final areas = AgrupadorMapaProfesionales.agrupar(
        profesionales: profesionales,
        zoomActual: 17.0,
      );

      expect(areas, hasLength(1));
      expect(areas.first.profesionales.map((p) => p.id).toList(), <String>[
        'p-hom-1',
        'p-hom-2',
        'p-and',
        'p-bea',
        'p-zac',
      ]);
    });

    test('Limpia guiones vacios, codigos postales y geografia redundante en titulos de area sin alterar direccion del profesional', () {
      const direccionCompleta =
          'Parque Maldonado, -, 060102, Riobamba, Ecuador';
      final profesionales = <Profesional>[
        _crearProfesional(
          id: 'pm-1',
          nombre: 'Dra. Sara Altamirano',
          latitud: -1.67098,
          longitud: -78.64712,
          direccion: direccionCompleta,
        ),
        _crearProfesional(
          id: 'pm-2',
          nombre: 'Dr. Luis Mera',
          latitud: -1.67140,
          longitud: -78.64712,
          direccion: 'Sector San Alfonso, -, 060101, Provincia de Chimborazo, Riobamba, Ecuador',
        ),
      ];

      // Agrupados en un area (zoom 15): titulo limpio y natural.
      final areas = AgrupadorMapaProfesionales.agrupar(
        profesionales: profesionales,
        zoomActual: 15.0,
      );
      expect(areas, hasLength(1));
      expect(areas.first.titulo, 'Área cercana · Parque Maldonado, Riobamba');

      // La direccion completa original de cada profesional permanece intacta.
      final sara = areas.first.profesionales.firstWhere((p) => p.id == 'pm-1');
      expect(sara.direccionConsultorio, direccionCompleta);

      // Separados (zoom 17): titulo limpio por ubicacion.
      final separados = AgrupadorMapaProfesionales.agrupar(
        profesionales: profesionales,
        zoomActual: 17.0,
      );
      expect(separados, hasLength(2));
      expect(
        separados.map((a) => a.titulo),
        containsAll(<String>[
          'Parque Maldonado, Riobamba',
          'Sector San Alfonso, Riobamba',
        ]),
      );

      // Respaldo claro cuando la direccion no permite identificar sector.
      expect(
        AgrupadorMapaProfesionales.formatearTituloUbicacion(
          '-, 060102, Ecuador',
        ),
        'Consultorio en Riobamba',
      );
      expect(
        AgrupadorMapaProfesionales.formatearTituloArea(
          '060102, Riobamba, Ecuador',
        ),
        'Área cercana en Riobamba',
      );
    });
  });
}
