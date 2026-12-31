import 'dart:math' as math;

import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/modelos/ruta_consultorio.dart';

/// Limites geograficos rectangulares del area visible en el mapa.
class LimitesZonaMapa {
  final double latitudSur;
  final double latitudNorte;
  final double longitudOeste;
  final double longitudEste;

  const LimitesZonaMapa({
    required this.latitudSur,
    required this.latitudNorte,
    required this.longitudOeste,
    required this.longitudEste,
  });

  bool get esValida =>
      latitudSur.isFinite &&
      latitudNorte.isFinite &&
      longitudOeste.isFinite &&
      longitudEste.isFinite &&
      latitudNorte >= latitudSur &&
      longitudEste >= longitudOeste;

  bool contiene(double latitud, double longitud) {
    if (!esValida || !latitud.isFinite || !longitud.isFinite) return false;
    return latitud >= latitudSur &&
        latitud <= latitudNorte &&
        longitud >= longitudOeste &&
        longitud <= longitudEste;
  }

  /// Amplia el rectangulo manteniendo el mismo centro para abarcar mas ubicaciones.
  LimitesZonaMapa ampliar({double factorMargen = 0.6}) {
    final deltaLat = math.max(
      (latitudNorte - latitudSur).abs() * factorMargen,
      0.008,
    );
    final deltaLng = math.max(
      (longitudEste - longitudOeste).abs() * factorMargen,
      0.008,
    );
    return LimitesZonaMapa(
      latitudSur: (latitudSur - deltaLat).clamp(-85.0, 85.0).toDouble(),
      latitudNorte: (latitudNorte + deltaLat).clamp(-85.0, 85.0).toDouble(),
      longitudOeste: (longitudOeste - deltaLng).clamp(-180.0, 180.0).toDouble(),
      longitudEste: (longitudEste + deltaLng).clamp(-180.0, 180.0).toDouble(),
    );
  }

  CoordenadaMapa get centro => CoordenadaMapa(
    latitud: (latitudSur + latitudNorte) / 2,
    longitud: (longitudOeste + longitudEste) / 2,
  );
}

/// Profesional elegible del directorio ordenado por distancia aproximada en
/// linea recta respecto al punto de busqueda indicado por el paciente.
class ProfesionalCercanoMapa {
  final Profesional profesional;
  final double distanciaMetros;

  const ProfesionalCercanoMapa({
    required this.profesional,
    required this.distanciaMetros,
  });

  double get distanciaKilometros => distanciaMetros / 1000.0;

  String get textoDistanciaLugarBuscado {
    if (!distanciaMetros.isFinite || distanciaMetros < 0) {
      return 'Distancia aproximada no disponible';
    }
    return 'A unos ${distanciaKilometros.toStringAsFixed(1)} km del lugar elegido.';
  }
}

/// Ubicacion fisica de Nivel 1 incluida en una busqueda por radio, junto con
/// su distancia aproximada en linea recta al punto de referencia buscado.
class UbicacionCercanaMapa {
  final UbicacionProfesionalesMapa ubicacion;
  final double distanciaMetros;

  const UbicacionCercanaMapa({
    required this.ubicacion,
    required this.distanciaMetros,
  });

  double get distanciaKilometros => distanciaMetros / 1000.0;

  int get cantidadProfesionales => ubicacion.cantidadProfesionales;

  String get textoDistanciaLugarBuscado {
    if (!distanciaMetros.isFinite || distanciaMetros < 0) {
      return 'Distancia aproximada no disponible';
    }
    return 'A unos ${distanciaKilometros.toStringAsFixed(1)} km del lugar elegido.';
  }
}

/// Resultado de una busqueda por radio progresivo sobre el directorio local.
class ResultadoBusquedaRadioMapa {
  final CoordenadaMapa puntoReferencia;
  final int? radioEfectivoKm;
  final bool fueAmpliada;
  final bool esAlternativaExterior;
  final List<ProfesionalCercanoMapa> resultados;
  final List<UbicacionCercanaMapa> ubicaciones;

  const ResultadoBusquedaRadioMapa({
    required this.puntoReferencia,
    required this.radioEfectivoKm,
    required this.fueAmpliada,
    required this.esAlternativaExterior,
    required this.resultados,
    this.ubicaciones = const <UbicacionCercanaMapa>[],
  });

  bool get tieneResultados => resultados.isNotEmpty;

  List<Profesional> get profesionales =>
      resultados.map((r) => r.profesional).toList(growable: false);

  double? get radioEfectivoMetros =>
      radioEfectivoKm == null ? null : radioEfectivoKm! * 1000.0;
}

/// Agrupacion estructural (Nivel 1): profesionales que comparten una misma
/// ubicacion fisica identificable (mismas coordenadas o mismo edificio).
class UbicacionProfesionalesMapa {
  final String id;
  final String titulo;
  final String direccionNormalizada;
  final double latitud;
  final double longitud;
  final List<Profesional> profesionales;

  const UbicacionProfesionalesMapa({
    required this.id,
    required this.titulo,
    required this.direccionNormalizada,
    required this.latitud,
    required this.longitud,
    required this.profesionales,
  });

  int get cantidadProfesionales => profesionales.length;
}

/// Agrupacion visible en el mapa (Nivel 2): puede representar un profesional
/// individual, varios profesionales en una misma ubicacion/edificio o un area
/// geografica que reune varias ubicaciones proximas segun el nivel de zoom.
class AreaMapaProfesionales {
  final String id;
  final String titulo;
  final double latitud;
  final double longitud;
  final List<UbicacionProfesionalesMapa> ubicaciones;
  final List<Profesional> profesionales;
  final double? distanciaMetrosPaciente;

  const AreaMapaProfesionales({
    required this.id,
    required this.titulo,
    required this.latitud,
    required this.longitud,
    required this.ubicaciones,
    required this.profesionales,
    this.distanciaMetrosPaciente,
  });

  int get cantidadProfesionales => profesionales.length;
  int get cantidadUbicaciones => ubicaciones.length;
  bool get esIndividual => profesionales.length == 1;
  bool get esAgrupada => profesionales.length > 1;
  bool get agrupaMultiplesUbicaciones => ubicaciones.length > 1;

  /// Texto breve de distancia aproximada respecto al paciente, si existe.
  String? get distanciaAproximadaTexto {
    final metros = distanciaMetrosPaciente;
    if (metros == null || !metros.isFinite || metros < 0) return null;
    if (metros < 1000) {
      return 'A ${metros.round()} m aprox.';
    }
    return 'A ${(metros / 1000).toStringAsFixed(1)} km aprox.';
  }

  /// Etiqueta concisa que distingue cantidad de profesionales y ubicaciones.
  String get resumenConteo {
    final textoProf = cantidadProfesionales == 1
        ? '1 profesional'
        : '$cantidadProfesionales profesionales';
    if (agrupaMultiplesUbicaciones) {
      return '$textoProf en $cantidadUbicaciones ubicaciones';
    }
    if (esAgrupada) {
      return '$textoProf en esta ubicación';
    }
    return textoProf;
  }

  bool contieneProfesional(String? idProfesional) {
    if (idProfesional == null || idProfesional.trim().isEmpty) return false;
    final buscado = idProfesional.trim();
    return profesionales.any(
      (p) => p.id == buscado || p.idProfesionalEfectivo == buscado,
    );
  }
}

/// Motor puro en Dart para agrupar profesionales del mapa en dos niveles:
/// 1) Nivel 1 (misma ubicacion/edificio): invariante al zoom.
/// 2) Nivel 2 (area geografica cercana): sensible al nivel de zoom.
class AgrupadorMapaProfesionales {
  const AgrupadorMapaProfesionales._();

  /// A partir de este zoom solo se conserva la agrupacion de Nivel 1
  /// (misma ubicacion/edificio) y se separan edificios distintos.
  static const double zoomSeparacionUbicaciones = 17.0;

  /// Distancia maxima en metros para unir dos registros con la misma direccion
  /// base normalizada (p. ej. ligera variacion del pin sobre el mismo edificio).
  static const double toleranciaMismoEdificioMetros = 15.0;

  /// Radio visual aproximado en pixeles para agrupar ubicaciones proximas
  /// cuando el mapa esta alejado.
  static const double _radioAgrupacionPixeles = 52.0;

  static const double _radioTierraMetros = 6371000.0;

  /// Radios progresivos centralizados en kilometros para la busqueda local.
  static const List<int> radiosProgresivosKm = <int>[1, 3, 5, 10];

  static const double latitudMinimaRiobamba = -1.90;
  static const double latitudMaximaRiobamba = -1.45;
  static const double longitudMinimaRiobamba = -78.85;
  static const double longitudMaximaRiobamba = -78.45;

  /// Comprueba que las coordenadas se encuentren dentro del alcance actual de
  /// Riobamba usado por el mapa y el buscador de direcciones.
  static bool estaDentroDeRiobamba(double latitud, double longitud) {
    if (!latitud.isFinite || !longitud.isFinite) return false;
    return latitud >= latitudMinimaRiobamba &&
        latitud <= latitudMaximaRiobamba &&
        longitud >= longitudMinimaRiobamba &&
        longitud <= longitudMaximaRiobamba;
  }

  static List<ProfesionalCercanoMapa> _ordenarElegiblesPorDistancia({
    required Iterable<Profesional> profesionales,
    required CoordenadaMapa puntoReferencia,
  }) {
    if (!puntoReferencia.esValida) {
      return const <ProfesionalCercanoMapa>[];
    }
    final vistos = <String>{};
    final candidatos = <ProfesionalCercanoMapa>[];
    for (final profesional in profesionales) {
      if (!profesional.estaDisponible ||
          !profesional.tieneCoordenadasValidas ||
          !estaDentroDeRiobamba(profesional.latitud, profesional.longitud)) {
        continue;
      }
      final clave = _claveCanonProfesional(profesional);
      if (!vistos.add(clave)) continue;
      final metros = calcularDistanciaMetros(
        puntoReferencia.latitud,
        puntoReferencia.longitud,
        profesional.latitud,
        profesional.longitud,
      );
      if (!metros.isFinite || metros < 0) continue;
      candidatos.add(
        ProfesionalCercanoMapa(
          profesional: profesional,
          distanciaMetros: metros,
        ),
      );
    }
    candidatos.sort((a, b) {
      final compDistancia = a.distanciaMetros.compareTo(b.distanciaMetros);
      if (compDistancia != 0) return compDistancia;
      return compararProfesionalesPorNombre(a.profesional, b.profesional);
    });
    return candidatos;
  }

  /// Devuelve hasta [limite] profesionales elegibles (disponibles, con
  /// coordenadas validas y dentro de Riobamba) ordenados por distancia
  /// geografica ascendente en linea recta y desempatados por nombre.
  static List<ProfesionalCercanoMapa> buscarMasCercanos({
    required Iterable<Profesional> profesionales,
    required CoordenadaMapa puntoReferencia,
    int limite = 5,
  }) {
    if (!puntoReferencia.esValida || limite <= 0) {
      return const <ProfesionalCercanoMapa>[];
    }
    final ordenados = _ordenarElegiblesPorDistancia(
      profesionales: profesionales,
      puntoReferencia: puntoReferencia,
    );
    return List<ProfesionalCercanoMapa>.unmodifiable(ordenados.take(limite));
  }

  /// Construye un [AreaMapaProfesionales] para una sola ubicacion de Nivel 1.
  static AreaMapaProfesionales crearAreaDesdeUbicacion({
    required UbicacionProfesionalesMapa ubicacion,
    CoordenadaMapa? ubicacionPaciente,
  }) {
    final ubicacionPacienteValida =
        ubicacionPaciente != null && ubicacionPaciente.esValida
        ? ubicacionPaciente
        : null;
    return _construirArea(
      ubicacionesGrupo: <UbicacionProfesionalesMapa>[ubicacion],
      ubicacionPaciente: ubicacionPacienteValida,
    );
  }

  /// Busca ubicaciones elegibles ya cargadas evaluando sucesivamente
  /// [radiosKm] (por defecto 1, 3, 5 y 10 km). Se detiene en el primer radio
  /// con coincidencias conservando todos los profesionales elegibles de cada
  /// ubicacion incluida. Si ninguno tiene resultados, selecciona las opciones
  /// mas cercanas sin recortar las ubicaciones compartidas incluidas.
  static ResultadoBusquedaRadioMapa buscarPorRadioProgresivo({
    required Iterable<Profesional> profesionales,
    required CoordenadaMapa puntoReferencia,
    List<int> radiosKm = radiosProgresivosKm,
    int limiteAlternativaExterior = 5,
  }) {
    final vacio = ResultadoBusquedaRadioMapa(
      puntoReferencia: puntoReferencia,
      radioEfectivoKm: null,
      fueAmpliada: false,
      esAlternativaExterior: false,
      resultados: const <ProfesionalCercanoMapa>[],
      ubicaciones: const <UbicacionCercanaMapa>[],
    );
    if (!puntoReferencia.esValida) {
      return vacio;
    }
    final elegibles = _ordenarElegiblesPorDistancia(
      profesionales: profesionales,
      puntoReferencia: puntoReferencia,
    );
    if (elegibles.isEmpty) {
      return vacio;
    }

    final ubicacionesFisicas = agruparPorMismaUbicacion(
      elegibles.map((e) => e.profesional).toList(growable: false),
    );
    final ubicacionesCercanas =
        <UbicacionCercanaMapa>[
          for (final ubicacion in ubicacionesFisicas)
            UbicacionCercanaMapa(
              ubicacion: ubicacion,
              distanciaMetros: calcularDistanciaMetros(
                puntoReferencia.latitud,
                puntoReferencia.longitud,
                ubicacion.latitud,
                ubicacion.longitud,
              ),
            ),
        ]..sort((a, b) {
          final compDist = a.distanciaMetros.compareTo(b.distanciaMetros);
          if (compDist != 0) return compDist;
          final compTitulo = compararAlfabeticamente(
            a.ubicacion.titulo,
            b.ubicacion.titulo,
          );
          if (compTitulo != 0) return compTitulo;
          return a.ubicacion.id.compareTo(b.ubicacion.id);
        });

    final porClaveProfesional = <String, ProfesionalCercanoMapa>{
      for (final cercano in elegibles)
        _claveCanonProfesional(cercano.profesional): cercano,
    };
    final ubicacionPorClaveProfesional = <String, String>{};
    for (final ubicacion in ubicacionesFisicas) {
      for (final prof in ubicacion.profesionales) {
        ubicacionPorClaveProfesional[_claveCanonProfesional(prof)] =
            ubicacion.id;
      }
    }

    List<ProfesionalCercanoMapa> expandirUbicaciones(
      List<UbicacionCercanaMapa> seleccionadas,
    ) {
      final vistos = <String>{};
      final resultado = <ProfesionalCercanoMapa>[];
      for (final item in seleccionadas) {
        for (final prof in item.ubicacion.profesionales) {
          final clave = _claveCanonProfesional(prof);
          if (!vistos.add(clave)) continue;
          final cercano = porClaveProfesional[clave];
          if (cercano != null) {
            resultado.add(cercano);
          }
        }
      }
      resultado.sort((a, b) {
        final compDist = a.distanciaMetros.compareTo(b.distanciaMetros);
        if (compDist != 0) return compDist;
        return compararProfesionalesPorNombre(a.profesional, b.profesional);
      });
      return List<ProfesionalCercanoMapa>.unmodifiable(resultado);
    }

    final radiosOrdenados =
        radiosKm.where((r) => r > 0).toSet().toList(growable: false)..sort();
    if (radiosOrdenados.isNotEmpty) {
      final radioInicial = radiosOrdenados.first;
      for (final radioKm in radiosOrdenados) {
        final limiteMetros = radioKm * 1000.0;
        final enRadioUbicaciones = ubicacionesCercanas
            .where((u) => u.distanciaMetros <= limiteMetros)
            .toList(growable: false);
        if (enRadioUbicaciones.isNotEmpty) {
          return ResultadoBusquedaRadioMapa(
            puntoReferencia: puntoReferencia,
            radioEfectivoKm: radioKm,
            fueAmpliada: radioKm > radioInicial,
            esAlternativaExterior: false,
            resultados: expandirUbicaciones(enRadioUbicaciones),
            ubicaciones: List<UbicacionCercanaMapa>.unmodifiable(
              enRadioUbicaciones,
            ),
          );
        }
      }
    }

    final idsUbicacionesIncluidas = <String>{};
    if (limiteAlternativaExterior > 0) {
      for (final cercano in elegibles.take(limiteAlternativaExterior)) {
        final idUbicacion =
            ubicacionPorClaveProfesional[_claveCanonProfesional(
              cercano.profesional,
            )];
        if (idUbicacion != null) {
          idsUbicacionesIncluidas.add(idUbicacion);
        }
      }
    }
    final ubicacionesExteriores = ubicacionesCercanas
        .where((u) => idsUbicacionesIncluidas.contains(u.ubicacion.id))
        .toList(growable: false);

    return ResultadoBusquedaRadioMapa(
      puntoReferencia: puntoReferencia,
      radioEfectivoKm: null,
      fueAmpliada: false,
      esAlternativaExterior: ubicacionesExteriores.isNotEmpty,
      resultados: expandirUbicaciones(ubicacionesExteriores),
      ubicaciones: List<UbicacionCercanaMapa>.unmodifiable(
        ubicacionesExteriores,
      ),
    );
  }

  /// Agrupa profesionales con coordenadas validas en Nivel 1 (ubicaciones) y
  /// Nivel 2 (areas segun [zoomActual]), ordenando las areas por cercania al
  /// paciente (si existe) y a los profesionales alfabeticamente (A-Z).
  static List<AreaMapaProfesionales> agrupar({
    required List<Profesional> profesionales,
    required double zoomActual,
    CoordenadaMapa? ubicacionPaciente,
  }) {
    final ubicaciones = agruparPorMismaUbicacion(profesionales);
    if (ubicaciones.isEmpty) {
      return const <AreaMapaProfesionales>[];
    }

    final tieneUbicacionPaciente =
        ubicacionPaciente != null && ubicacionPaciente.esValida;

    // Orden determinista previo de ubicaciones para evitar dependencias del orden de entrada.
    final ubicacionesOrdenadas =
        List<UbicacionProfesionalesMapa>.from(ubicaciones)..sort((a, b) {
          if (tieneUbicacionPaciente) {
            final distA = calcularDistanciaMetros(
              ubicacionPaciente.latitud,
              ubicacionPaciente.longitud,
              a.latitud,
              a.longitud,
            );
            final distB = calcularDistanciaMetros(
              ubicacionPaciente.latitud,
              ubicacionPaciente.longitud,
              b.latitud,
              b.longitud,
            );
            final compDist = distA.compareTo(distB);
            if (compDist != 0) return compDist;
          }
          final compTitulo = compararAlfabeticamente(a.titulo, b.titulo);
          if (compTitulo != 0) return compTitulo;
          return a.id.compareTo(b.id);
        });

    final latitudReferencia =
        ubicacionesOrdenadas.fold<double>(0.0, (acc, u) => acc + u.latitud) /
        ubicacionesOrdenadas.length;

    final radioMetros = calcularRadioAgrupacionMetros(
      zoom: zoomActual,
      latitudReferencia: latitudReferencia,
    );

    final gruposUbicaciones = <List<UbicacionProfesionalesMapa>>[];
    if (radioMetros <= 0.0) {
      for (final ubicacion in ubicacionesOrdenadas) {
        gruposUbicaciones.add(<UbicacionProfesionalesMapa>[ubicacion]);
      }
    } else {
      final asignadas = List<bool>.filled(ubicacionesOrdenadas.length, false);
      for (var i = 0; i < ubicacionesOrdenadas.length; i++) {
        if (asignadas[i]) continue;
        asignadas[i] = true;
        final semilla = ubicacionesOrdenadas[i];
        final grupo = <UbicacionProfesionalesMapa>[semilla];

        for (var j = i + 1; j < ubicacionesOrdenadas.length; j++) {
          if (asignadas[j]) continue;
          final candidata = ubicacionesOrdenadas[j];
          final distancia = calcularDistanciaMetros(
            semilla.latitud,
            semilla.longitud,
            candidata.latitud,
            candidata.longitud,
          );
          if (distancia <= radioMetros) {
            asignadas[j] = true;
            grupo.add(candidata);
          }
        }
        gruposUbicaciones.add(grupo);
      }
    }

    final areas = <AreaMapaProfesionales>[];
    for (final grupo in gruposUbicaciones) {
      areas.add(
        _construirArea(
          ubicacionesGrupo: grupo,
          ubicacionPaciente: tieneUbicacionPaciente ? ubicacionPaciente : null,
        ),
      );
    }

    areas.sort((a, b) {
      final distA = a.distanciaMetrosPaciente;
      final distB = b.distanciaMetrosPaciente;
      if (distA != null && distB != null) {
        final compDist = distA.compareTo(distB);
        if (compDist != 0) return compDist;
      } else if (distA != null) {
        return -1;
      } else if (distB != null) {
        return 1;
      }
      final compTitulo = compararAlfabeticamente(a.titulo, b.titulo);
      if (compTitulo != 0) return compTitulo;
      return a.id.compareTo(b.id);
    });

    return List<AreaMapaProfesionales>.unmodifiable(areas);
  }

  /// Nivel 1: agrupa profesionales que comparten coordenadas (precision ~1.1 m)
  /// o que estan a <= 15 m y comparten la misma direccion base normalizada.
  /// Deduplica por identificador canonico dentro de cada ubicacion y ordena A-Z.
  static List<UbicacionProfesionalesMapa> agruparPorMismaUbicacion(
    List<Profesional> profesionales,
  ) {
    final conUbicacion = profesionales
        .where((p) => p.tieneCoordenadasValidas)
        .toList(growable: false);
    if (conUbicacion.isEmpty) {
      return const <UbicacionProfesionalesMapa>[];
    }

    final acumuladores = <_AcumuladorUbicacion>[];
    for (final prof in conUbicacion) {
      final claveCoord = _claveCoordenadaExacta(prof.latitud, prof.longitud);
      final dirBase = normalizarDireccionBase(prof.direccionConsultorio);
      final idEdificio = extraerIdentificadorEdificio(
        prof.direccionConsultorio,
      );

      _AcumuladorUbicacion? destino;
      for (final acumulador in acumuladores) {
        final tieneConflictoEdificio =
            idEdificio.isNotEmpty &&
            acumulador.identificadorEdificio.isNotEmpty &&
            acumulador.identificadorEdificio != idEdificio;
        if (tieneConflictoEdificio) {
          continue;
        }
        if (acumulador.claveCoordenada == claveCoord) {
          destino = acumulador;
          break;
        }
        // Solo une coordenadas ligeramente distintas si ambos tienen la misma
        // direccion base normalizada y estan en el mismo edificio (<= 15 m).
        if (dirBase.isNotEmpty &&
            acumulador.direccionNormalizada.isNotEmpty &&
            acumulador.direccionNormalizada == dirBase) {
          final distancia = calcularDistanciaMetros(
            acumulador.latitudPromedio,
            acumulador.longitudPromedio,
            prof.latitud,
            prof.longitud,
          );
          if (distancia <= toleranciaMismoEdificioMetros) {
            destino = acumulador;
            break;
          }
        }
      }

      if (destino == null) {
        final existentesMismaCoord = acumuladores
            .where((a) => a.claveCoordenada == claveCoord)
            .length;
        final idUbicacion = existentesMismaCoord == 0
            ? 'ubicacion_$claveCoord'
            : 'ubicacion_${claveCoord}_${existentesMismaCoord + 1}';
        destino = _AcumuladorUbicacion(
          idUbicacion: idUbicacion,
          claveCoordenada: claveCoord,
          direccionNormalizada: dirBase,
          identificadorEdificio: idEdificio,
        );
        acumuladores.add(destino);
      }
      destino.agregar(prof);
    }

    return acumuladores.map((acum) => acum.construir()).toList(growable: false);
  }

  /// Radio de agrupacion visual en metros para el nivel de zoom actual.
  /// Devuelve 0.0 cuando el zoom es igual o superior a [zoomSeparacionUbicaciones].
  static double calcularRadioAgrupacionMetros({
    required double zoom,
    required double latitudReferencia,
  }) {
    if (zoom >= zoomSeparacionUbicaciones) {
      return 0.0;
    }
    final zoomAcotado = zoom.clamp(10.0, zoomSeparacionUbicaciones - 0.01);
    final radLat = latitudReferencia * math.pi / 180.0;
    final metrosPorPixel =
        156543.03392 * math.cos(radLat).abs() / math.pow(2.0, zoomAcotado);
    return metrosPorPixel * _radioAgrupacionPixeles;
  }

  /// Distancia geodésica en metros (fórmula de Haversine), sin dependencias de
  /// plataforma para funcionar igual en Android, Chrome y pruebas unitarias.
  static double calcularDistanciaMetros(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    final dLat = _aRadianes(lat2 - lat1);
    final dLng = _aRadianes(lng2 - lng1);
    final radLat1 = _aRadianes(lat1);
    final radLat2 = _aRadianes(lat2);

    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(radLat1) *
            math.cos(radLat2) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return _radioTierraMetros * c;
  }

  /// Normaliza una direccion eliminando tildes, puntuacion y sufijos comunes de
  /// piso/consultorio/oficina para reconocer direcciones del mismo edificio,
  /// preservando identificadores de torre o bloque distintos.
  static String normalizarDireccionBase(String direccion) {
    var texto = normalizarTextoComparacion(direccion);
    if (texto.isEmpty) return '';

    // Retira sufijos habituales de oficina/consultorio/piso al comparar edificio,
    // sin eliminar identificadores de torre o bloque.
    texto = texto.replaceAll(
      RegExp(
        r'\b(consultorio|cons|oficina|of|piso|planta baja|pb|local|depto|departamento|suite|numero|nro|no)\b\.?\s*[a-z0-9\-]*',
      ),
      ' ',
    );
    texto = texto.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');
    texto = texto.replaceAll(RegExp(r'\s+'), ' ').trim();
    return texto;
  }

  /// Extrae identificadores normalizados de torre, bloque o edificio de una
  /// direccion para evitar fusionar edificios o torres distintas en Nivel 1.
  static String extraerIdentificadorEdificio(String direccion) {
    final normalizado = normalizarTextoComparacion(direccion);
    if (normalizado.isEmpty) return '';
    final segmentos = normalizado.split(RegExp(r'[,;\-/·]+'));
    final patronEdificio = RegExp(r'\b(torre|bloque|edificio)\b');
    final identificadores = <String>[];
    for (final segmento in segmentos) {
      if (!patronEdificio.hasMatch(segmento)) continue;
      final limpio = normalizarDireccionBase(segmento)
          .replaceFirst(RegExp(r'^edificio\s+(?=(?:torre|bloque)\b)'), '');
      if (limpio.isNotEmpty) {
        identificadores.add(limpio);
      }
    }
    return identificadores.join(' | ');
  }

  /// Normaliza texto para comparacion alfabetica estable en espanol (sin tildes).
  static String normalizarTextoComparacion(String entrada) {
    var resultado = entrada.trim().toLowerCase();
    resultado = resultado
        .replaceAll(RegExp(r'[áàäâ]'), 'a')
        .replaceAll(RegExp(r'[éèëê]'), 'e')
        .replaceAll(RegExp(r'[íìïî]'), 'i')
        .replaceAll(RegExp(r'[óòöô]'), 'o')
        .replaceAll(RegExp(r'[úùüû]'), 'u')
        .replaceAll('ñ', 'n');
    return resultado.replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Retira prefijos profesionales frecuentes al inicio del nombre para ordenar
  /// alfabeticamente por el nombre real del profesional.
  static String quitarPrefijoProfesional(String nombre) {
    final normalizado = normalizarTextoComparacion(nombre);
    if (normalizado.isEmpty) return '';
    final sinPrefijo = normalizado
        .replaceFirst(
          RegExp(
            r'^(?:(?:dra|dr|lic|lcda|lcdo|psic|ps|mgs|mgtr|msc|mg)\b\.?\s+)+',
          ),
          '',
        )
        .trim();
    return sinPrefijo.isNotEmpty ? sinPrefijo : normalizado;
  }

  /// Compara dos textos alfabeticamente de forma ascendente (A-Z) ignorando
  /// tildes y mayusculas, con desempate exacto para mantener estabilidad.
  static int compararAlfabeticamente(String a, String b) {
    final normA = normalizarTextoComparacion(a);
    final normB = normalizarTextoComparacion(b);
    final comp = normA.compareTo(normB);
    if (comp != 0) return comp;
    return a.trim().compareTo(b.trim());
  }

  /// Compara dos profesionales alfabeticamente (A-Z) por su nombre real,
  /// ignorando prefijos profesionales y manteniendo un desempate estable.
  static int compararProfesionalesPorNombre(Profesional a, Profesional b) {
    final compNombreReal = quitarPrefijoProfesional(a.nombre)
        .compareTo(quitarPrefijoProfesional(b.nombre));
    if (compNombreReal != 0) return compNombreReal;
    final compNombreCompleto = compararAlfabeticamente(a.nombre, b.nombre);
    if (compNombreCompleto != 0) return compNombreCompleto;
    final compIdCanon = _claveCanonProfesional(a)
        .compareTo(_claveCanonProfesional(b));
    if (compIdCanon != 0) return compIdCanon;
    return a.id.trim().compareTo(b.id.trim());
  }

  /// Ordena profesionales alfabeticamente (A-Z) por su nombre real, ignorando
  /// prefijos profesionales y manteniendo un desempate estable para homonimos.
  static List<Profesional> ordenarProfesionalesAlfabeticamente(
    Iterable<Profesional> profesionales,
  ) {
    final lista = profesionales.toList(growable: false);
    lista.sort(compararProfesionalesPorNombre);
    return List<Profesional>.unmodifiable(lista);
  }

  /// Indica si el profesional cuenta con al menos una calificacion real valida.
  static bool tieneCalificacionesReales(Profesional profesional) {
    final promedio = profesional.calificacion;
    final cantidad = profesional.cantidadCalificaciones ?? 0;
    return promedio != null && promedio.isFinite && cantidad > 0;
  }

  /// Calcula la distancia geografica en metros entre [puntoReferencia] y
  /// [profesional], o devuelve `null` si falta una referencia o coordenadas validas.
  static double? calcularDistanciaDesdeReferencia({
    required Profesional profesional,
    required CoordenadaMapa? puntoReferencia,
  }) {
    if (puntoReferencia == null ||
        !puntoReferencia.esValida ||
        !profesional.tieneCoordenadasValidas) {
      return null;
    }
    final metros = calcularDistanciaMetros(
      puntoReferencia.latitud,
      puntoReferencia.longitud,
      profesional.latitud,
      profesional.longitud,
    );
    if (!metros.isFinite || metros < 0) return null;
    return metros;
  }

  /// Formatea la distancia para las tarjetas del mapa respecto a [puntoReferencia].
  /// Si falta referencia valida o coordenadas, devuelve «Distancia no disponible».
  static String formatearDistanciaTarjetaMapa({
    required Profesional profesional,
    required CoordenadaMapa? puntoReferencia,
  }) {
    final metros = calcularDistanciaDesdeReferencia(
      profesional: profesional,
      puntoReferencia: puntoReferencia,
    );
    if (metros == null) {
      return 'Distancia no disponible';
    }
    if (metros < 1000) {
      return 'A ${metros.round()} m';
    }
    final km = (metros / 1000.0).toStringAsFixed(1).replaceAll('.', ',');
    return 'A $km km';
  }

  /// Devuelve una direccion breve y legible para las tarjetas del mapa.
  static String formatearDireccionBreveMapa(Profesional profesional) {
    final direccion = profesional.direccionConsultorio.trim();
    if (direccion.isEmpty) {
      if (profesional.modalidad.trim().toLowerCase() == 'virtual') {
        return 'Modalidad virtual';
      }
      return 'Ubicación de consultorio por confirmar';
    }
    final formateada = formatearTituloUbicacion(direccion, respaldo: direccion);
    return formateada.trim().isNotEmpty ? formateada : direccion;
  }

  /// Ordena un grupo completo de profesionales del mapa antes de paginar:
  /// 1) Mayor calificacion promedio real (sin redondear).
  /// 2) En empate, menor distancia geografica al [puntoReferencia].
  /// 3) En empate o sin distancia, orden alfabetico por nombre completo.
  /// 4) Al final, quienes aun no tienen resenas, ordenados por distancia y nombre.
  static List<Profesional> ordenarProfesionalesGrupoMapa(
    Iterable<Profesional> profesionales, {
    CoordenadaMapa? puntoReferencia,
  }) {
    final lista = profesionales.toList(growable: false);
    final distanciasPorClave = <String, double?>{
      for (final p in lista)
        _claveCanonProfesional(p): calcularDistanciaDesdeReferencia(
          profesional: p,
          puntoReferencia: puntoReferencia,
        ),
    };

    lista.sort((a, b) {
      final tieneA = tieneCalificacionesReales(a);
      final tieneB = tieneCalificacionesReales(b);
      if (tieneA != tieneB) {
        return tieneA ? -1 : 1;
      }

      if (tieneA && tieneB) {
        final compCalif = b.calificacion!.compareTo(a.calificacion!);
        if (compCalif != 0) return compCalif;
      }

      final distA = distanciasPorClave[_claveCanonProfesional(a)];
      final distB = distanciasPorClave[_claveCanonProfesional(b)];
      if (distA != null && distB != null) {
        if ((distA - distB).abs() > 1e-6) {
          return distA.compareTo(distB);
        }
      } else if (distA != null) {
        return -1;
      } else if (distB != null) {
        return 1;
      }

      final compNombre = compararAlfabeticamente(a.nombre, b.nombre);
      if (compNombre != 0) return compNombre;
      final compIdCanon = _claveCanonProfesional(a)
          .compareTo(_claveCanonProfesional(b));
      if (compIdCanon != 0) return compIdCanon;
      return a.id.trim().compareTo(b.id.trim());
    });

    return List<Profesional>.unmodifiable(lista);
  }

  /// Limpia una direccion para mostrar un titulo de ubicacion claro y legible
  /// (sin guiones vacios, codigos postales ni geografia redundante), sin
  /// alterar la direccion completa original del profesional.
  static String formatearTituloUbicacion(
    String direccion, {
    String respaldo = 'Consultorio en Riobamba',
  }) {
    final partesLimpias = _extraerPartesVisiblesDireccion(direccion);
    if (partesLimpias.isEmpty) return respaldo;

    if (partesLimpias.length == 1 &&
        normalizarTextoComparacion(partesLimpias.first) == 'riobamba') {
      return respaldo;
    }

    return partesLimpias.join(', ');
  }

  /// Construye un titulo claro para un area que agrupa multiples ubicaciones,
  /// priorizando el sector o referencia principal sin inventar nombres.
  static String formatearTituloArea(String direccionReferencia) {
    final partesLimpias = _extraerPartesVisiblesDireccion(direccionReferencia);
    if (partesLimpias.isEmpty) {
      return 'Área cercana en Riobamba';
    }

    final sinCiudad = <String>[];
    String? ciudad;
    for (final parte in partesLimpias) {
      if (normalizarTextoComparacion(parte) == 'riobamba') {
        ciudad ??= 'Riobamba';
      } else {
        sinCiudad.add(parte);
      }
    }

    if (sinCiudad.isEmpty) {
      return 'Área cercana en Riobamba';
    }

    final referencia = sinCiudad.first;
    final yaMencionaCiudad =
        ciudad != null &&
        RegExp(r'\briobamba\b')
            .hasMatch(normalizarTextoComparacion(referencia));
    if (ciudad != null && !yaMencionaCiudad) {
      return 'Área cercana · $referencia, $ciudad';
    }
    return 'Área cercana · $referencia';
  }

  static List<String> _extraerPartesVisiblesDireccion(String direccion) {
    final bruto = direccion.trim();
    if (bruto.isEmpty) return const <String>[];

    final fragmentos = bruto.split(RegExp(r'[,;\n]+'));
    final resultado = <String>[];
    final vistos = <String>{};
    var incluirRiobambaAlFinal = false;

    for (final fragmento in fragmentos) {
      var limpio = fragmento.trim();
      if (limpio.isEmpty) continue;

      // Retira codigos postales (5 o 6 digitos, con o sin prefijo EC/CP).
      limpio = limpio.replaceAll(
        RegExp(r'\b(?:ec\s*)?(?:c\.?p\.?\s*)?\d{5,6}\b', caseSensitive: false),
        ' ',
      );
      // Limpia separadores sobrantes en los extremos.
      limpio = limpio
          .replaceAll(RegExp(r'^[\s\-–—·/.,]+|[\s\-–—·/.,]+$'), '')
          .replaceAll(RegExp(r'\s{2,}'), ' ')
          .trim();
      if (limpio.isEmpty) continue;

      final norm = normalizarTextoComparacion(limpio);
      if (norm.isEmpty) continue;

      if (norm == 'n/a' ||
          norm == 'na' ||
          norm == 's/n' ||
          norm == 'sn' ||
          norm == 'sin numero' ||
          norm == 'sin direccion' ||
          norm == 'null') {
        continue;
      }

      if (norm == 'ecuador' ||
          norm == 'ec' ||
          norm == 'chimborazo' ||
          norm == 'provincia de chimborazo' ||
          norm == 'provincia chimborazo') {
        continue;
      }

      if (norm == 'riobamba' ||
          norm == 'canton riobamba' ||
          norm == 'ciudad de riobamba') {
        incluirRiobambaAlFinal = true;
        continue;
      }

      if (vistos.add(norm)) {
        resultado.add(limpio);
      }
    }

    if (incluirRiobambaAlFinal) {
      final yaMencionaRiobamba = resultado.any(
        (parte) =>
            RegExp(r'\briobamba\b').hasMatch(normalizarTextoComparacion(parte)),
      );
      if (!yaMencionaRiobamba && vistos.add('riobamba')) {
        resultado.add('Riobamba');
      }
    }

    return resultado;
  }

  static AreaMapaProfesionales _construirArea({
    required List<UbicacionProfesionalesMapa> ubicacionesGrupo,
    required CoordenadaMapa? ubicacionPaciente,
  }) {
    // Deduplica profesionales por identificador canonico dentro del area.
    final mapaProfesionales = <String, Profesional>{};
    for (final ubicacion in ubicacionesGrupo) {
      for (final prof in ubicacion.profesionales) {
        final clave = _claveCanonProfesional(prof);
        mapaProfesionales.putIfAbsent(clave, () => prof);
      }
    }

    final profesionalesOrdenados = ordenarProfesionalesAlfabeticamente(
      mapaProfesionales.values,
    );

    final latPromedio =
        ubicacionesGrupo.fold<double>(0.0, (acc, u) => acc + u.latitud) /
        ubicacionesGrupo.length;
    final lngPromedio =
        ubicacionesGrupo.fold<double>(0.0, (acc, u) => acc + u.longitud) /
        ubicacionesGrupo.length;

    double? distanciaMinima;
    if (ubicacionPaciente != null) {
      for (final ubicacion in ubicacionesGrupo) {
        final d = calcularDistanciaMetros(
          ubicacionPaciente.latitud,
          ubicacionPaciente.longitud,
          ubicacion.latitud,
          ubicacion.longitud,
        );
        if (distanciaMinima == null || d < distanciaMinima) {
          distanciaMinima = d;
        }
      }
    }

    final esIndividual =
        ubicacionesGrupo.length == 1 && profesionalesOrdenados.length == 1;
    final String idArea;
    if (esIndividual) {
      // Mantiene el id del profesional para marcadores individuales.
      idArea = profesionalesOrdenados.first.id;
    } else if (ubicacionesGrupo.length == 1) {
      idArea = ubicacionesGrupo.first.id;
    } else {
      final idsOrdenados = ubicacionesGrupo.map((u) => u.id).toList()..sort();
      idArea = 'area_${idsOrdenados.join('__')}';
    }

    final String titulo;
    if (ubicacionesGrupo.length == 1) {
      titulo = ubicacionesGrupo.first.titulo;
    } else {
      final primeraConReferencia = ubicacionesGrupo
          .where(
            (u) =>
                u.direccionNormalizada.isNotEmpty &&
                u.titulo != 'Consultorio en Riobamba',
          )
          .firstOrNull;
      titulo = primeraConReferencia != null
          ? formatearTituloArea(primeraConReferencia.titulo)
          : 'Área cercana en Riobamba';
    }

    return AreaMapaProfesionales(
      id: idArea,
      titulo: titulo,
      latitud: latPromedio,
      longitud: lngPromedio,
      ubicaciones: List<UbicacionProfesionalesMapa>.unmodifiable(
        ubicacionesGrupo,
      ),
      profesionales: profesionalesOrdenados,
      distanciaMetrosPaciente: distanciaMinima,
    );
  }

  static String _claveCoordenadaExacta(double latitud, double longitud) {
    // Precision de 5 decimales (~1.1 m) para agrupar pines identicos.
    return '${latitud.toStringAsFixed(5)}_${longitud.toStringAsFixed(5)}';
  }

  static String _claveCanonProfesional(Profesional profesional) {
    final efectivo = profesional.idProfesionalEfectivo.trim();
    if (efectivo.isNotEmpty) return efectivo;
    return profesional.id.trim();
  }

  static double _aRadianes(double grados) => grados * math.pi / 180.0;
}

class _AcumuladorUbicacion {
  final String idUbicacion;
  final String claveCoordenada;
  final String direccionNormalizada;
  final String identificadorEdificio;
  final Map<String, Profesional> _profesionalesPorId = <String, Profesional>{};
  double _sumaLat = 0.0;
  double _sumaLng = 0.0;
  int _totalCoordenadas = 0;

  _AcumuladorUbicacion({
    required this.idUbicacion,
    required this.claveCoordenada,
    required this.direccionNormalizada,
    required this.identificadorEdificio,
  });

  double get latitudPromedio =>
      _totalCoordenadas == 0 ? 0.0 : _sumaLat / _totalCoordenadas;
  double get longitudPromedio =>
      _totalCoordenadas == 0 ? 0.0 : _sumaLng / _totalCoordenadas;

  void agregar(Profesional profesional) {
    final clave = profesional.idProfesionalEfectivo.trim().isNotEmpty
        ? profesional.idProfesionalEfectivo.trim()
        : profesional.id.trim();
    if (_profesionalesPorId.containsKey(clave)) {
      return;
    }
    _profesionalesPorId[clave] = profesional;
    _sumaLat += profesional.latitud;
    _sumaLng += profesional.longitud;
    _totalCoordenadas++;
  }

  UbicacionProfesionalesMapa construir() {
    final ordenados =
        AgrupadorMapaProfesionales.ordenarProfesionalesAlfabeticamente(
          _profesionalesPorId.values,
        );
    final titulo = _resolverTituloUbicacion(ordenados);
    final dirNorm = direccionNormalizada.isNotEmpty
        ? direccionNormalizada
        : AgrupadorMapaProfesionales.normalizarDireccionBase(titulo);

    return UbicacionProfesionalesMapa(
      id: idUbicacion,
      titulo: titulo,
      direccionNormalizada: dirNorm,
      latitud: latitudPromedio,
      longitud: longitudPromedio,
      profesionales: ordenados,
    );
  }

  String _resolverTituloUbicacion(List<Profesional> profesionales) {
    final direccionesValidas = profesionales
        .map((p) => p.direccionConsultorio.trim())
        .where((d) => d.isNotEmpty)
        .toList(growable: false);

    if (direccionesValidas.isEmpty) {
      return 'Consultorio en Riobamba';
    }

    // Si todos comparten la misma direccion exacta, se formatea limpiamente.
    final unicas = direccionesValidas.toSet();
    if (unicas.length == 1) {
      return AgrupadorMapaProfesionales.formatearTituloUbicacion(unicas.first);
    }

    // Cuando hay variantes por piso/consultorio dentro del mismo edificio,
    // intenta extraer el prefijo comun (antes de "Cons.", "Of.", "Piso", etc.).
    final bases = direccionesValidas
        .map(_limpiarSufijoConsultorioVisible)
        .map(AgrupadorMapaProfesionales.formatearTituloUbicacion)
        .where((b) => b.isNotEmpty && b != 'Consultorio en Riobamba')
        .toList(growable: false);
    if (bases.isNotEmpty) {
      final frecuencias = <String, int>{};
      for (final base in bases) {
        frecuencias[base] = (frecuencias[base] ?? 0) + 1;
      }
      final entradas = frecuencias.entries.toList()
        ..sort((a, b) {
          final compFreq = b.value.compareTo(a.value);
          if (compFreq != 0) return compFreq;
          final compLen = a.key.length.compareTo(b.key.length);
          if (compLen != 0) return compLen;
          return AgrupadorMapaProfesionales.compararAlfabeticamente(
            a.key,
            b.key,
          );
        });
      return entradas.first.key;
    }

    return AgrupadorMapaProfesionales.formatearTituloUbicacion(
      direccionesValidas.first,
    );
  }

  String _limpiarSufijoConsultorioVisible(String direccion) {
    final sinSufijo = direccion
        .replaceAll(
          RegExp(
            r'([,\-·]\s*)?\b(consultorio|cons\.?|oficina|of\.?|piso|planta baja|pb|local|depto\.?|departamento|suite)\b\s*[a-zA-Z0-9\-]*',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .replaceAll(RegExp(r'[\s,\-·]+$'), '')
        .trim();
    return sinSufijo.isNotEmpty ? sinSufijo : direccion.trim();
  }
}
