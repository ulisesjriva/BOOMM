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
  bool estaDisponible = true,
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
    estaDisponible: estaDisponible,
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

    test(
      'LimitesZonaMapa filtra coordenadas dentro de la zona y amplia limites',
      () {
        const zona = LimitesZonaMapa(
          latitudSur: -1.6750,
          latitudNorte: -1.6650,
          longitudOeste: -78.6550,
          longitudEste: -78.6450,
        );

        expect(zona.esValida, isTrue);
        expect(zona.contiene(-1.6700, -78.6500), isTrue);
        expect(zona.contiene(-1.6600, -78.6500), isFalse);

        final ampliada = zona.ampliar();
        expect(ampliada.latitudSur, lessThan(zona.latitudSur));
        expect(ampliada.latitudNorte, greaterThan(zona.latitudNorte));
        expect(ampliada.longitudOeste, lessThan(zona.longitudOeste));
        expect(ampliada.longitudEste, greaterThan(zona.longitudEste));
        expect(ampliada.contiene(-1.6600, -78.6500), isTrue);
      },
    );

    test(
      'LimitesZonaMapa filtra coordenadas dentro de la zona y amplia limites',
      () {
        const zona = LimitesZonaMapa(
          latitudSur: -1.6750,
          latitudNorte: -1.6650,
          longitudOeste: -78.6550,
          longitudEste: -78.6450,
        );

        expect(zona.esValida, isTrue);
        expect(zona.contiene(-1.6700, -78.6500), isTrue);
        expect(zona.contiene(-1.6600, -78.6500), isFalse);

        final ampliada = zona.ampliar();
        expect(ampliada.latitudSur, lessThan(zona.latitudSur));
        expect(ampliada.latitudNorte, greaterThan(zona.latitudNorte));
        expect(ampliada.longitudOeste, lessThan(zona.longitudOeste));
        expect(ampliada.longitudEste, greaterThan(zona.longitudEste));
        expect(ampliada.contiene(-1.6600, -78.6500), isTrue);
      },
    );

    test('buscarMasCercanos ordena por distancia ascendente, desempata por nombre, limita a 5, excluye no elegibles y formatea distancia', () {
      const referencia = CoordenadaMapa(latitud: -1.67000, longitud: -78.64700);
      final profesionales = <Profesional>[
        // Excluidos: no disponible, coordenadas invalidas y fuera de Riobamba.
        _crearProfesional(
          id: 'inactivo',
          nombre: 'Dr. Aarón Inactivo',
          latitud: -1.67005,
          longitud: -78.64705,
          estaDisponible: false,
        ),
        _crearProfesional(
          id: 'cero',
          nombre: 'Dra. Cero Coords',
          latitud: 0.0,
          longitud: 0.0,
        ),
        _crearProfesional(
          id: 'sin-ubicacion',
          nombre: 'Dr. Sin Ubicación',
          latitud: -1.67005,
          longitud: -78.64705,
          tieneUbicacion: false,
        ),
        _crearProfesional(
          id: 'quito',
          nombre: 'Dra. Quito Excluida',
          latitud: -0.18065,
          longitud: -78.46784,
        ),
        // Empate exacto de distancia con distinta orden alfabetica (sin prefijos ni tildes).
        _crearProfesional(
          id: 'cercano-empate-b',
          nombre: 'Dr. Carlos Zapata',
          latitud: -1.67200,
          longitud: -78.64700,
        ),
        _crearProfesional(
          id: 'cercano-empate-a',
          nombre: 'Dra. Beatriz Álava',
          latitud: -1.67200,
          longitud: -78.64700,
        ),
        _crearProfesional(
          id: 'cercano-1',
          nombre: 'Dra. Primero Uno',
          latitud: -1.67100,
          longitud: -78.64700,
        ),
        _crearProfesional(
          id: 'cercano-4',
          nombre: 'Dr. Cuarto Cuatro',
          latitud: -1.67500,
          longitud: -78.64700,
        ),
        _crearProfesional(
          id: 'cercano-5',
          nombre: 'Dra. Quinto Cinco',
          latitud: -1.68000,
          longitud: -78.64700,
        ),
        _crearProfesional(
          id: 'lejano-6',
          nombre: 'Dr. Sexto Excedente',
          latitud: -1.69000,
          longitud: -78.64700,
        ),
      ];

      final cercanos = AgrupadorMapaProfesionales.buscarMasCercanos(
        profesionales: profesionales,
        puntoReferencia: referencia,
        limite: 5,
      );

      expect(cercanos, hasLength(5));
      expect(cercanos.map((c) => c.profesional.id).toList(), <String>[
        'cercano-1',
        'cercano-empate-a',
        'cercano-empate-b',
        'cercano-4',
        'cercano-5',
      ]);
      for (var i = 1; i < cercanos.length; i++) {
        expect(
          cercanos[i].distanciaMetros,
          greaterThanOrEqualTo(cercanos[i - 1].distanciaMetros),
        );
      }
      expect(
        cercanos.first.textoDistanciaLugarBuscado,
        matches(RegExp(r'^A unos \d+\.\d km del lugar elegido\.$')),
      );
    });

    test('buscarMasCercanos devuelve exactamente los disponibles si son menos de 5 o vacio si no hay elegibles', () {
      const referencia = CoordenadaMapa(latitud: -1.67000, longitud: -78.64700);
      final tresDisponibles = <Profesional>[
        _crearProfesional(
          id: 'disp-1',
          nombre: 'Dra. Uno',
          latitud: -1.68000,
          longitud: -78.64700,
        ),
        _crearProfesional(
          id: 'disp-2',
          nombre: 'Dr. Dos',
          latitud: -1.67500,
          longitud: -78.64700,
        ),
        _crearProfesional(
          id: 'disp-3',
          nombre: 'Dra. Tres',
          latitud: -1.69000,
          longitud: -78.64700,
        ),
      ];

      final resultadoTres = AgrupadorMapaProfesionales.buscarMasCercanos(
        profesionales: tresDisponibles,
        puntoReferencia: referencia,
        limite: 5,
      );
      expect(resultadoTres, hasLength(3));
      expect(resultadoTres.map((c) => c.profesional.id).toList(), <String>[
        'disp-2',
        'disp-1',
        'disp-3',
      ]);

      final sinElegibles = AgrupadorMapaProfesionales.buscarMasCercanos(
        profesionales: <Profesional>[
          _crearProfesional(
            id: 'no-disp',
            nombre: 'Dr. No Disponible',
            latitud: -1.67500,
            longitud: -78.64700,
            estaDisponible: false,
          ),
          _crearProfesional(
            id: 'quito',
            nombre: 'Dra. Quito',
            latitud: -0.18065,
            longitud: -78.46784,
          ),
        ],
        puntoReferencia: referencia,
        limite: 5,
      );
      expect(sinElegibles, isEmpty);
    });

    test('buscarPorRadioProgresivo encuentra resultados en 1 km sin ampliar y conserva los 30 profesionales de una ubicacion compartida', () {
      const referencia = CoordenadaMapa(latitud: -1.67000, longitud: -78.64700);
      final dentroDeUnKm = List<Profesional>.generate(
        30,
        (i) => _crearProfesional(
          id: 'ed-${i + 1}',
          nombre: 'Dra. Sofía ${i + 1}',
          latitud: -1.67400, // ~445 m
          longitud: -78.64700,
        ),
      );
      final fueraDeUnKm = _crearProfesional(
        id: 'fuera-1km',
        nombre: 'Dr. Dos Kilometros',
        latitud: -1.68800, // ~2.0 km
        longitud: -78.64700,
      );

      final resultado = AgrupadorMapaProfesionales.buscarPorRadioProgresivo(
        profesionales: <Profesional>[...dentroDeUnKm, fueraDeUnKm],
        puntoReferencia: referencia,
      );

      expect(resultado.radioEfectivoKm, 1);
      expect(resultado.fueAmpliada, isFalse);
      expect(resultado.esAlternativaExterior, isFalse);
      expect(resultado.resultados, hasLength(30));
      expect(
        resultado.resultados.any((r) => r.profesional.id == 'fuera-1km'),
        isFalse,
      );
    });

    test('buscarPorRadioProgresivo amplia sucesivamente a 3, 5 y 10 km, se detiene en el primer radio con resultados y respeta el limite exacto', () {
      const referencia = CoordenadaMapa(latitud: -1.67000, longitud: -78.64700);
      // 1 grado lat ~ 111.195 km.
      // Justo fuera de 1 km (~1002 m) y justo dentro de 3 km / 5 km / 10 km.
      final prof1500m = _crearProfesional(
        id: 'p-1500m',
        nombre: 'Dra. Uno Punto Cinco',
        latitud: -1.68350, // ~1.50 km
        longitud: -78.64700,
      );
      final prof4000m = _crearProfesional(
        id: 'p-4000m',
        nombre: 'Dr. Cuatro Km',
        latitud: -1.70600, // ~4.00 km
        longitud: -78.64700,
      );
      final prof8000m = _crearProfesional(
        id: 'p-8000m',
        nombre: 'Dra. Ocho Km',
        latitud: -1.74200, // ~8.00 km
        longitud: -78.64700,
      );
      final prof12000m = _crearProfesional(
        id: 'p-12000m',
        nombre: 'Dr. Doce Km',
        latitud: -1.77800, // ~12.0 km
        longitud: -78.64700,
      );

      // Detiene en 3 km sin incluir 4 km.
      final en3Km = AgrupadorMapaProfesionales.buscarPorRadioProgresivo(
        profesionales: <Profesional>[prof1500m, prof4000m, prof8000m],
        puntoReferencia: referencia,
      );
      expect(en3Km.radioEfectivoKm, 3);
      expect(en3Km.fueAmpliada, isTrue);
      expect(en3Km.esAlternativaExterior, isFalse);
      expect(en3Km.profesionales.map((p) => p.id).toList(), <String>[
        'p-1500m',
      ]);

      // Detiene en 5 km sin incluir 8 km.
      final en5Km = AgrupadorMapaProfesionales.buscarPorRadioProgresivo(
        profesionales: <Profesional>[prof4000m, prof8000m],
        puntoReferencia: referencia,
      );
      expect(en5Km.radioEfectivoKm, 5);
      expect(en5Km.fueAmpliada, isTrue);
      expect(en5Km.profesionales.map((p) => p.id).toList(), <String>[
        'p-4000m',
      ]);

      // Detiene en 10 km sin incluir 12 km.
      final en10Km = AgrupadorMapaProfesionales.buscarPorRadioProgresivo(
        profesionales: <Profesional>[prof8000m, prof12000m],
        puntoReferencia: referencia,
      );
      expect(en10Km.radioEfectivoKm, 10);
      expect(en10Km.fueAmpliada, isTrue);
      expect(en10Km.profesionales.map((p) => p.id).toList(), <String>[
        'p-8000m',
      ]);

      // Alternativa exterior cuando todos estan fuera de 10 km.
      final exterior = AgrupadorMapaProfesionales.buscarPorRadioProgresivo(
        profesionales: <Profesional>[prof12000m],
        puntoReferencia: referencia,
      );
      expect(exterior.radioEfectivoKm, isNull);
      expect(exterior.fueAmpliada, isFalse);
      expect(exterior.esAlternativaExterior, isTrue);
      expect(exterior.profesionales.map((p) => p.id).toList(), <String>[
        'p-12000m',
      ]);

      // Punto en el limite exacto (<= 1000 m) frente a otro ligeramente fuera (> 1000 m).
      const deltaLat999m = -1.67000 - (999.0 / 111194.9);
      const deltaLat1005m = -1.67000 - (1005.0 / 111194.9);
      final enBorde = _crearProfesional(
        id: 'borde-999',
        nombre: 'Dra. Borde',
        latitud: deltaLat999m,
        longitud: -78.64700,
        direccion: 'Sector Borde 999, Riobamba',
      );
      final fueraBorde = _crearProfesional(
        id: 'fuera-1005',
        nombre: 'Dr. Fuera Borde',
        latitud: deltaLat1005m,
        longitud: -78.64700,
        direccion: 'Sector Fuera 1005, Riobamba',
      );
      final limiteExacto = AgrupadorMapaProfesionales.buscarPorRadioProgresivo(
        profesionales: <Profesional>[enBorde, fueraBorde],
        puntoReferencia: referencia,
      );
      expect(limiteExacto.radioEfectivoKm, 1);
      expect(limiteExacto.profesionales.map((p) => p.id).toList(), <String>[
        'borde-999',
      ]);

      // Directorio sin elegibles devuelve vacio sin alternativa exterior.
      final vacio = AgrupadorMapaProfesionales.buscarPorRadioProgresivo(
        profesionales: const <Profesional>[],
        puntoReferencia: referencia,
      );
      expect(vacio.tieneResultados, isFalse);
      expect(vacio.radioEfectivoKm, isNull);
      expect(vacio.esAlternativaExterior, isFalse);
    });

    test('buscarPorRadioProgresivo en alternativa exterior conserva todos los 30 profesionales de una ubicacion compartida sin recortar a 5', () {
      // Referencia en zona norte de Riobamba (-1.54000, -78.64700);
      // todos los consultorios estan a mas de 10 km hacia el sur.
      const referencia = CoordenadaMapa(latitud: -1.54000, longitud: -78.64700);
      final individualCercano = _crearProfesional(
        id: 'ext-ind-1',
        nombre: 'Dr. Exterior Individual',
        latitud: -1.65500, // ~12.8 km
        longitud: -78.64700,
        direccion: 'Sector Individual Norte, Riobamba',
      );
      final edificioTreinta = List<Profesional>.generate(
        30,
        (i) => _crearProfesional(
          id: 'ext-30-${i + 1}',
          nombre: 'Dra. Exterior ${(i + 1).toString().padLeft(2, '0')}',
          latitud: -1.66850, // ~14.3 km
          longitud: -78.65120,
          direccion:
              'Edificio Médico Exterior, Av. Principal, Consultorio ${i + 1}',
        ),
      );
      final lejanoExcluido = _crearProfesional(
        id: 'ext-lejano',
        nombre: 'Dr. Muy Lejano',
        latitud: -1.72000, // ~20.0 km
        longitud: -78.64700,
        direccion: 'Sector Muy Lejano, Riobamba',
      );

      final resultado = AgrupadorMapaProfesionales.buscarPorRadioProgresivo(
        profesionales: <Profesional>[
          individualCercano,
          ...edificioTreinta,
          lejanoExcluido,
        ],
        puntoReferencia: referencia,
      );

      expect(resultado.radioEfectivoKm, isNull);
      expect(resultado.esAlternativaExterior, isTrue);
      expect(resultado.ubicaciones, hasLength(2));
      expect(
        resultado.ubicaciones.first.ubicacion.profesionales.single.id,
        'ext-ind-1',
      );
      expect(resultado.ubicaciones.last.cantidadProfesionales, 30);
      expect(resultado.resultados, hasLength(31));
      expect(
        resultado.resultados.any((r) => r.profesional.id == 'ext-lejano'),
        isFalse,
      );

      final areasAlZoomAlto = AgrupadorMapaProfesionales.agrupar(
        profesionales: resultado.profesionales,
        zoomActual: 17.5,
      );
      expect(areasAlZoomAlto, hasLength(2));
      final areaTreinta = areasAlZoomAlto.firstWhere(
        (a) => a.cantidadProfesionales == 30,
      );
      expect(areaTreinta.cantidadUbicaciones, 1);
      expect(areaTreinta.profesionales, hasLength(30));
    });

    test('ordenarProfesionalesGrupoMapa ordena por promedio sin redondear, distancia, nombre y deja sin resenas al final', () {
      const referencia = CoordenadaMapa(latitud: -1.67000, longitud: -78.64700);
      const lista = <Profesional>[
        Profesional(
          id: 'sin-b',
          nombre: 'Zacarías Sin Reseñas',
          especialidad: 'Psicología Clínica',
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: '',
          direccionConsultorio: 'Av. Principal, Riobamba',
          latitud: -1.67100,
          longitud: -78.64700,
          calificacion: null,
          cantidadCalificaciones: 0,
        ),
        Profesional(
          id: 'sin-a',
          nombre: 'Ana Sin Reseñas',
          especialidad: 'Psicología Clínica',
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: '',
          direccionConsultorio: 'Av. Principal, Riobamba',
          latitud: -1.67100,
          longitud: -78.64700,
          calificacion: null,
          cantidadCalificaciones: 0,
        ),
        Profesional(
          id: 'sin-cerca',
          nombre: 'Bruno Más Cercano Sin Reseñas',
          especialidad: 'Psicología Clínica',
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: '',
          direccionConsultorio: 'Av. Principal, Riobamba',
          latitud: -1.67020,
          longitud: -78.64700,
          calificacion: null,
          cantidadCalificaciones: 0,
        ),
        Profesional(
          id: 'cal-481',
          nombre: 'Elena 4.81',
          especialidad: 'Psicología Clínica',
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: '',
          direccionConsultorio: 'Av. Principal, Riobamba',
          latitud: -1.67010,
          longitud: -78.64700,
          calificacion: 4.81,
          cantidadCalificaciones: 8,
        ),
        Profesional(
          id: 'cal-486',
          nombre: 'Carlos 4.86',
          especialidad: 'Psicología Clínica',
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: '',
          direccionConsultorio: 'Av. Principal, Riobamba',
          latitud: -1.67300,
          longitud: -78.64700,
          calificacion: 4.86,
          cantidadCalificaciones: 4,
        ),
        Profesional(
          id: 'empate-lejos',
          nombre: 'Alberto Empate Lejos',
          especialidad: 'Psicología Clínica',
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: '',
          direccionConsultorio: 'Av. Principal, Riobamba',
          latitud: -1.67500,
          longitud: -78.64700,
          calificacion: 4.5,
          cantidadCalificaciones: 2,
        ),
        Profesional(
          id: 'empate-cerca-b',
          nombre: 'Sofía Empate Cerca',
          especialidad: 'Psicología Clínica',
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: '',
          direccionConsultorio: 'Av. Principal, Riobamba',
          latitud: -1.67100,
          longitud: -78.64700,
          calificacion: 4.5,
          cantidadCalificaciones: 2,
        ),
        Profesional(
          id: 'empate-cerca-a',
          nombre: 'Beatriz Empate Cerca',
          especialidad: 'Psicología Clínica',
          modalidad: 'Presencial',
          disponibilidadTexto: 'Disponible',
          distanciaTexto: '',
          direccionConsultorio: 'Av. Principal, Riobamba',
          latitud: -1.67100,
          longitud: -78.64700,
          calificacion: 4.5,
          cantidadCalificaciones: 2,
        ),
      ];

      final ordenados =
          AgrupadorMapaProfesionales.ordenarProfesionalesGrupoMapa(
            lista,
            puntoReferencia: referencia,
          );

      expect(ordenados.map((p) => p.id).toList(), <String>[
        'cal-486', // 4.86 > 4.81 sin redondear
        'cal-481',
        'empate-cerca-a', // 4.5 empate -> menor distancia -> Beatriz antes que Sofía
        'empate-cerca-b',
        'empate-lejos', // 4.5 empate -> más lejos
        'sin-cerca', // sin reseñas -> más cercano primero
        'sin-a', // sin reseñas misma distancia -> Ana antes que Zacarías
        'sin-b',
      ]);
    });

    test('formatearDistanciaTarjetaMapa muestra metros, kilometros y Distancia no disponible sin referencia', () {
      const profesional = Profesional(
        id: 'dist-1',
        nombre: 'Dra. Distancia',
        especialidad: 'Psicología Clínica',
        modalidad: 'Presencial',
        disponibilidadTexto: 'Disponible',
        distanciaTexto: '',
        direccionConsultorio: 'Av. Principal, Riobamba',
        latitud: -1.67000,
        longitud: -78.64700,
      );

      expect(
        AgrupadorMapaProfesionales.formatearDistanciaTarjetaMapa(
          profesional: profesional,
          puntoReferencia: null,
        ),
        'Distancia no disponible',
      );

      final cerca = AgrupadorMapaProfesionales.formatearDistanciaTarjetaMapa(
        profesional: profesional,
        puntoReferencia: const CoordenadaMapa(
          latitud: -1.67200,
          longitud: -78.64700,
        ),
      );
      expect(cerca, matches(RegExp(r'^A \d+ m$')));

      final lejos = AgrupadorMapaProfesionales.formatearDistanciaTarjetaMapa(
        profesional: profesional,
        puntoReferencia: const CoordenadaMapa(
          latitud: -1.68500,
          longitud: -78.64700,
        ),
      );
      expect(lejos, matches(RegExp(r'^A \d+,\d km$')));
    });
  });
}
