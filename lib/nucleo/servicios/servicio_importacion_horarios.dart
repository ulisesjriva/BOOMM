import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';

import 'package:boom/modulos/profesional/modelos/horario_disponibilidad.dart';

/// Archivo seleccionado por el profesional para carga masiva de horarios.
class ArchivoHorarioEntrada {
  const ArchivoHorarioEntrada({
    required this.nombreArchivo,
    required this.bytes,
  });

  final String nombreArchivo;
  final Uint8List bytes;
}

/// Intervalo candidato validado preliminarmente a partir de una fila de CSV o Excel.
class IntervaloImportadoCandidato {
  const IntervaloImportadoCandidato({
    required this.nombreArchivo,
    required this.numeroFila,
    required this.fecha,
    required this.horaInicio,
    required this.horaFin,
  });

  final String nombreArchivo;
  final int numeroFila;
  final DateTime fecha;
  final String horaInicio;
  final String horaFin;

  String get fechaIso => HorarioDisponibilidad.formatearFechaIso(fecha);

  int get minutosInicio =>
      HorarioDisponibilidad.convertirHoraAMinutos(horaInicio) ?? 0;

  int get minutosFin =>
      HorarioDisponibilidad.convertirHoraAMinutos(horaFin) ?? 0;

  String get rangoCompacto =>
      '${HorarioDisponibilidad.normalizarHoraTexto(horaInicio)}–${HorarioDisponibilidad.normalizarHoraTexto(horaFin)}';
}

/// Detalle de una fila o intervalo omitido durante la importacion masiva.
class IncidenciaImportacionHorario {
  const IncidenciaImportacionHorario({
    required this.nombreArchivo,
    required this.numeroFila,
    required this.motivo,
  });

  final String nombreArchivo;
  final int numeroFila;
  final String motivo;

  String get descripcionCompleta => numeroFila > 0
      ? '$nombreArchivo (fila $numeroFila): $motivo'
      : '$nombreArchivo: $motivo';
}

/// Resultado consolidado tras procesar e integrar uno o varios archivos CSV/Excel.
class ResultadoImportacionHorarios {
  const ResultadoImportacionHorarios({
    required this.archivosProcesados,
    required this.horariosCreados,
    required this.horariosOmitidos,
    required this.horariosNuevos,
    required this.incidencias,
  });

  final int archivosProcesados;
  final int horariosCreados;
  final int horariosOmitidos;
  final List<HorarioDisponibilidad> horariosNuevos;
  final List<IncidenciaImportacionHorario> incidencias;

  bool get tieneHorariosCreados => horariosCreados > 0;
  bool get tieneIncidencias => incidencias.isNotEmpty;

  String get mensajeResumen {
    final etiquetaArchivos = archivosProcesados == 1
        ? '1 archivo procesado'
        : '$archivosProcesados archivos procesados';
    if (horariosCreados > 0 && horariosOmitidos == 0) {
      return '$etiquetaArchivos: se integraron $horariosCreados horario(s) automáticamente en tu calendario.';
    }
    if (horariosCreados > 0 && horariosOmitidos > 0) {
      return '$etiquetaArchivos: se integraron $horariosCreados horario(s) y se omitieron $horariosOmitidos con observaciones.';
    }
    return '$etiquetaArchivos: no se agregaron horarios nuevos ($horariosOmitidos omitido(s)). Revisa el detalle.';
  }
}

/// Firma inyectable para seleccionar multiples archivos CSV o Excel.
typedef SelectorArchivosHorarios =
    Future<List<ArchivoHorarioEntrada>> Function();

/// Servicio encargado de leer multiples archivos `.csv` y `.xlsx`, normalizar
/// fechas/horas y extraer los intervalos de disponibilidad del profesional.
class ServicioImportacionHorarios {
  const ServicioImportacionHorarios._();

  static final RegExp _patronEntidadDecimal = RegExp(r'&#(\d+);');
  static final RegExp _patronEntidadHex = RegExp(r'&#x([0-9a-fA-F]+);');

  /// Abre el selector nativo permitiendo escoger uno o varios archivos CSV o Excel.
  static Future<List<ArchivoHorarioEntrada>>
  seleccionarArchivosCsvOExcel() async {
    final seleccionados = await FilePicker.pickFiles(
      dialogTitle: 'Selecciona uno o varios archivos CSV o Excel',
      type: FileType.custom,
      allowedExtensions: const <String>['csv', 'xlsx'],
    );
    if (seleccionados.isEmpty) {
      return const <ArchivoHorarioEntrada>[];
    }

    final resultado = <ArchivoHorarioEntrada>[];
    for (final archivo in seleccionados) {
      final bytes = await archivo.readAsBytes();
      resultado.add(
        ArchivoHorarioEntrada(nombreArchivo: archivo.name, bytes: bytes),
      );
    }
    return resultado;
  }

  /// Analiza varios archivos `.csv` o `.xlsx` y extrae los intervalos candidatos
  /// junto con cualquier incidencia de formato por archivo y fila.
  static ({
    List<IntervaloImportadoCandidato> candidatos,
    List<IncidenciaImportacionHorario> incidencias,
  })
  extraerCandidatosDesdeArchivos(List<ArchivoHorarioEntrada> archivos) {
    final candidatos = <IntervaloImportadoCandidato>[];
    final incidencias = <IncidenciaImportacionHorario>[];

    for (final archivo in archivos) {
      final nombre = archivo.nombreArchivo.trim().isEmpty
          ? 'archivo_sin_nombre'
          : archivo.nombreArchivo.trim();
      if (archivo.bytes.isEmpty) {
        incidencias.add(
          IncidenciaImportacionHorario(
            nombreArchivo: nombre,
            numeroFila: 0,
            motivo: 'El archivo está vacío.',
          ),
        );
        continue;
      }

      final esExcel = _pareceArchivoExcel(nombre, archivo.bytes);
      final esCsv = nombre.toLowerCase().endsWith('.csv') || !esExcel;

      List<List<String>> matrizFilas;
      try {
        matrizFilas = esExcel
            ? _leerFilasDesdeXlsx(archivo.bytes)
            : (esCsv
                  ? _leerFilasDesdeCsv(archivo.bytes)
                  : const <List<String>>[]);
      } catch (_) {
        incidencias.add(
          IncidenciaImportacionHorario(
            nombreArchivo: nombre,
            numeroFila: 0,
            motivo: 'No se pudo leer el archivo. Verifica que sea un CSV o Excel (.xlsx) válido.',
          ),
        );
        continue;
      }

      if (matrizFilas.isEmpty) {
        incidencias.add(
          IncidenciaImportacionHorario(
            nombreArchivo: nombre,
            numeroFila: 0,
            motivo: 'No se encontraron filas con horarios en el archivo.',
          ),
        );
        continue;
      }

      _procesarMatrizArchivo(
        nombreArchivo: nombre,
        filas: matrizFilas,
        candidatosDestino: candidatos,
        incidenciasDestino: incidencias,
      );
    }

    return (candidatos: candidatos, incidencias: incidencias);
  }

  static bool _pareceArchivoExcel(String nombreArchivo, Uint8List bytes) {
    if (nombreArchivo.toLowerCase().endsWith('.xlsx')) {
      return true;
    }
    // Firma PK\x03\x04 de contenedor ZIP OpenXML (.xlsx)
    return bytes.length >= 4 &&
        bytes[0] == 0x50 &&
        bytes[1] == 0x4B &&
        bytes[2] == 0x03 &&
        bytes[3] == 0x04;
  }

  static void _procesarMatrizArchivo({
    required String nombreArchivo,
    required List<List<String>> filas,
    required List<IntervaloImportadoCandidato> candidatosDestino,
    required List<IncidenciaImportacionHorario> incidenciasDestino,
  }) {
    int indiceFilaEncabezado = -1;
    _MapaColumnasHorario? mapaColumnas;

    for (var i = 0; i < filas.length; i++) {
      final filaLimpia = filas[i].map((c) => c.trim()).toList(growable: false);
      if (_esFilaVaciaOComentario(filaLimpia)) {
        continue;
      }
      final detectado = _detectarColumnasDesdeEncabezado(filaLimpia);
      if (detectado != null) {
        indiceFilaEncabezado = i;
        mapaColumnas = detectado;
        break;
      }
      if (filaLimpia.length >= 3 &&
          _parsearFechaFlexible(filaLimpia[0]) != null) {
        // Archivo sin fila de encabezado: usa orden estandar de la plantilla.
        indiceFilaEncabezado = i - 1;
        mapaColumnas = const _MapaColumnasHorario(
          columnaFecha: 0,
          columnaHoraInicio: 1,
          columnaHoraFin: 2,
          columnaDuracion: 3,
          columnaDescanso: 4,
        );
        break;
      }
    }

    if (mapaColumnas == null) {
      incidenciasDestino.add(
        IncidenciaImportacionHorario(
          nombreArchivo: nombreArchivo,
          numeroFila: 1,
          motivo: 'Encabezados no reconocidos. Usa las columnas: fecha, hora_inicio, hora_fin (y opcionalmente duracion_minutos, descanso_minutos).',
        ),
      );
      return;
    }

    var filasUtilesProcesadas = 0;
    for (var i = indiceFilaEncabezado + 1; i < filas.length; i++) {
      final fila = filas[i];
      final numeroFilaHumana = i + 1;
      if (_esFilaVaciaOComentario(fila)) {
        continue;
      }
      filasUtilesProcesadas++;

      final estadoTexto = _leerCelda(
        fila,
        mapaColumnas.columnaEstado,
      ).toLowerCase();
      if (estadoTexto.isNotEmpty &&
          !estadoTexto.contains('disponible') &&
          estadoTexto != 'libre') {
        incidenciasDestino.add(
          IncidenciaImportacionHorario(
            nombreArchivo: nombreArchivo,
            numeroFila: numeroFilaHumana,
            motivo:
                'Se omitió porque su estado en el archivo es "$estadoTexto" (solo se importan horarios disponibles).',
          ),
        );
        continue;
      }

      final textoFecha = _leerCelda(fila, mapaColumnas.columnaFecha);
      final textoInicio = _leerCelda(fila, mapaColumnas.columnaHoraInicio);
      final textoFin = _leerCelda(fila, mapaColumnas.columnaHoraFin);
      final textoDuracion = _leerCelda(fila, mapaColumnas.columnaDuracion);
      final textoDescanso = _leerCelda(fila, mapaColumnas.columnaDescanso);

      final fecha = _parsearFechaFlexible(textoFecha);
      if (fecha == null) {
        incidenciasDestino.add(
          IncidenciaImportacionHorario(
            nombreArchivo: nombreArchivo,
            numeroFila: numeroFilaHumana,
            motivo:
                'Fecha inválida "$textoFecha". Usa formato AAAA-MM-DD o DD/MM/AAAA.',
          ),
        );
        continue;
      }

      final horaInicio = _parsearHoraFlexible(textoInicio);
      final horaFin = _parsearHoraFlexible(textoFin);
      if (horaInicio == null || horaFin == null) {
        incidenciasDestino.add(
          IncidenciaImportacionHorario(
            nombreArchivo: nombreArchivo,
            numeroFila: numeroFilaHumana,
            motivo:
                'Hora inválida ("$textoInicio" - "$textoFin"). Usa formato 24h HH:MM (ej. 09:00).',
          ),
        );
        continue;
      }

      final minInicio = HorarioDisponibilidad.convertirHoraAMinutos(
        horaInicio,
      )!;
      final minFin = HorarioDisponibilidad.convertirHoraAMinutos(horaFin)!;
      if (minFin <= minInicio) {
        incidenciasDestino.add(
          IncidenciaImportacionHorario(
            nombreArchivo: nombreArchivo,
            numeroFila: numeroFilaHumana,
            motivo:
                'La hora final ($horaFin) debe ser posterior a la hora inicial ($horaInicio).',
          ),
        );
        continue;
      }

      if (textoDuracion.isNotEmpty) {
        final duracion = int.tryParse(textoDuracion.split('.').first.trim());
        final descanso = textoDescanso.isEmpty
            ? 0
            : int.tryParse(textoDescanso.split('.').first.trim());
        if (duracion == null || duracion < 0) {
          incidenciasDestino.add(
            IncidenciaImportacionHorario(
              nombreArchivo: nombreArchivo,
              numeroFila: numeroFilaHumana,
              motivo:
                  'Duración inválida "$textoDuracion". Indica minutos enteros mayores a 0.',
            ),
          );
          continue;
        }
        if (descanso == null || descanso < 0) {
          incidenciasDestino.add(
            IncidenciaImportacionHorario(
              nombreArchivo: nombreArchivo,
              numeroFila: numeroFilaHumana,
              motivo:
                  'Descanso inválido "$textoDescanso". Indica 0 o más minutos.',
            ),
          );
          continue;
        }

        if (duracion > 0 && (duracion < (minFin - minInicio) || descanso > 0)) {
          final generados = HorarioDisponibilidad.generarIntervalosJornada(
            horaInicioJornada: horaInicio,
            horaFinJornada: horaFin,
            duracionMinutos: duracion,
            descansoMinutos: descanso,
          );
          if (generados.isEmpty) {
            incidenciasDestino.add(
              IncidenciaImportacionHorario(
                nombreArchivo: nombreArchivo,
                numeroFila: numeroFilaHumana,
                motivo:
                    'No cabe ningún turno de $duracion min entre $horaInicio y $horaFin.',
              ),
            );
            continue;
          }
          for (final item in generados) {
            candidatosDestino.add(
              IntervaloImportadoCandidato(
                nombreArchivo: nombreArchivo,
                numeroFila: numeroFilaHumana,
                fecha: fecha,
                horaInicio: item.horaInicioNormalizada,
                horaFin: item.horaFinNormalizada,
              ),
            );
          }
          continue;
        }
      }

      candidatosDestino.add(
        IntervaloImportadoCandidato(
          nombreArchivo: nombreArchivo,
          numeroFila: numeroFilaHumana,
          fecha: fecha,
          horaInicio: horaInicio,
          horaFin: horaFin,
        ),
      );
    }

    if (filasUtilesProcesadas == 0) {
      incidenciasDestino.add(
        IncidenciaImportacionHorario(
          nombreArchivo: nombreArchivo,
          numeroFila: 0,
          motivo: 'El archivo solo contiene encabezados sin filas de horarios.',
        ),
      );
    }
  }

  static bool _esFilaVaciaOComentario(List<String> fila) {
    if (fila.isEmpty) return true;
    final sinVacios = fila.where((c) => c.trim().isNotEmpty).toList();
    if (sinVacios.isEmpty) return true;
    return sinVacios.first.trim().startsWith('#');
  }

  static String _leerCelda(List<String> fila, int? indice) {
    if (indice == null || indice < 0 || indice >= fila.length) {
      return '';
    }
    return fila[indice].trim();
  }

  static String _normalizarClaveColumna(String texto) {
    return texto
        .trim()
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ñ', 'n')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  static _MapaColumnasHorario? _detectarColumnasDesdeEncabezado(
    List<String> encabezados,
  ) {
    int? colFecha;
    int? colInicio;
    int? colFin;
    int? colDuracion;
    int? colDescanso;
    int? colEstado;

    for (var i = 0; i < encabezados.length; i++) {
      final clave = _normalizarClaveColumna(encabezados[i]);
      if (clave.isEmpty) continue;

      if (colFecha == null &&
          (clave == 'fecha' ||
              clave == 'fecha_horario' ||
              clave == 'fecha_cita' ||
              clave == 'date')) {
        colFecha = i;
      } else if (colInicio == null &&
          (clave == 'hora_inicio' ||
              clave == 'hora_inicial' ||
              clave == 'inicio' ||
              clave == 'desde' ||
              clave == 'start_time')) {
        colInicio = i;
      } else if (colFin == null &&
          (clave == 'hora_fin' ||
              clave == 'hora_final' ||
              clave == 'fin' ||
              clave == 'hasta' ||
              clave == 'end_time')) {
        colFin = i;
      } else if (colDuracion == null &&
          (clave.startsWith('duracion') || clave == 'minutos_cita')) {
        colDuracion = i;
      } else if (colDescanso == null &&
          (clave.startsWith('descanso') || clave == 'pausa')) {
        colDescanso = i;
      } else if (colEstado == null &&
          (clave == 'estado' || clave == 'estado_horario')) {
        colEstado = i;
      }
    }

    if (colFecha != null && colInicio != null && colFin != null) {
      return _MapaColumnasHorario(
        columnaFecha: colFecha,
        columnaHoraInicio: colInicio,
        columnaHoraFin: colFin,
        columnaDuracion: colDuracion,
        columnaDescanso: colDescanso,
        columnaEstado: colEstado,
      );
    }
    return null;
  }

  static DateTime? _parsearFechaFlexible(String valorCrudo) {
    final limpio = valorCrudo.trim();
    if (limpio.isEmpty) return null;

    // Fecha serial numerica de Excel (ej. 46342 -> 2026-11-16)
    final numeroSerial = double.tryParse(limpio.replaceAll(',', '.'));
    if (numeroSerial != null &&
        numeroSerial >= 30000 &&
        numeroSerial <= 80000) {
      final baseExcel = DateTime.utc(1899, 12, 30);
      final convertida = baseExcel.add(Duration(days: numeroSerial.floor()));
      return DateTime(convertida.year, convertida.month, convertida.day);
    }

    final soloFecha = limpio.split(' ').first.split('T').first;
    final separador = soloFecha.contains('/')
        ? '/'
        : (soloFecha.contains('-') ? '-' : null);
    if (separador == null) return null;

    final partes = soloFecha.split(separador);
    if (partes.length != 3) return null;

    int? anio;
    int? mes;
    int? dia;
    if (partes[0].length == 4) {
      anio = int.tryParse(partes[0]);
      mes = int.tryParse(partes[1]);
      dia = int.tryParse(partes[2]);
    } else if (partes[2].length == 4) {
      dia = int.tryParse(partes[0]);
      mes = int.tryParse(partes[1]);
      anio = int.tryParse(partes[2]);
    } else {
      return null;
    }

    if (anio == null ||
        mes == null ||
        dia == null ||
        anio < 2000 ||
        anio > 2100 ||
        mes < 1 ||
        mes > 12 ||
        dia < 1 ||
        dia > 31) {
      return null;
    }
    final fecha = DateTime(anio, mes, dia);
    if (fecha.year != anio || fecha.month != mes || fecha.day != dia) {
      return null;
    }
    return fecha;
  }

  static String? _parsearHoraFlexible(String valorCrudo) {
    var limpio = valorCrudo.trim();
    if (limpio.isEmpty) return null;

    // Fraccion de dia numerica de Excel (0.0 <= valor < 1.0, ej. 0.375 -> 09:00)
    final fraccionExcel = double.tryParse(limpio.replaceAll(',', '.'));
    if (fraccionExcel != null &&
        !limpio.contains(':') &&
        fraccionExcel >= 0 &&
        fraccionExcel < 1.0) {
      final minutosTotales = (fraccionExcel * 24 * 60).round() % (24 * 60);
      return HorarioDisponibilidad.formatearHoraDesdeMinutos(minutosTotales);
    }

    final minuscula = limpio.toLowerCase();
    final esPm = minuscula.endsWith('pm') || minuscula.endsWith('p.m.');
    final esAm = minuscula.endsWith('am') || minuscula.endsWith('a.m.');
    if (esPm || esAm) {
      limpio = limpio.replaceAll(RegExp(r'[aApP]\.?\s*[mM]\.?$'), '').trim();
    }

    final partes = limpio.split(':');
    if (partes.length < 2) return null;
    var horas = int.tryParse(partes[0].trim());
    final minutos = int.tryParse(partes[1].trim());
    if (horas == null || minutos == null || minutos < 0 || minutos > 59) {
      return null;
    }

    if (esPm && horas < 12) {
      horas += 12;
    } else if (esAm && horas == 12) {
      horas = 0;
    }
    if (horas < 0 || horas > 23) return null;

    return '${horas.toString().padLeft(2, '0')}:${minutos.toString().padLeft(2, '0')}';
  }

  // ---------------------------------------------------------------------------
  // Lector CSV (UTF-8 / Latin-1 con autodeteccion de coma, punto y coma o tab)
  // ---------------------------------------------------------------------------
  static List<List<String>> _leerFilasDesdeCsv(Uint8List bytes) {
    String contenido;
    try {
      contenido = utf8.decode(bytes);
    } on FormatException {
      contenido = latin1.decode(bytes);
    }
    if (contenido.startsWith('\uFEFF')) {
      contenido = contenido.substring(1);
    }

    final primeraLineaUtil = contenido
        .split(RegExp(r'\r\n|\n|\r'))
        .map((l) => l.trim())
        .firstWhere(
          (l) => l.isNotEmpty && !l.startsWith('#'),
          orElse: () => '',
        );
    final delimitador = _detectarDelimitadorCsv(primeraLineaUtil);

    final filas = <List<String>>[];
    var filaActual = <String>[];
    final celdaActual = StringBuffer();
    var enComillas = false;

    for (var i = 0; i < contenido.length; i++) {
      final caracter = contenido[i];
      if (enComillas) {
        if (caracter == '"') {
          if (i + 1 < contenido.length && contenido[i + 1] == '"') {
            celdaActual.write('"');
            i++;
          } else {
            enComillas = false;
          }
        } else {
          celdaActual.write(caracter);
        }
      } else {
        if (caracter == '"') {
          enComillas = true;
        } else if (caracter == delimitador) {
          filaActual.add(celdaActual.toString());
          celdaActual.clear();
        } else if (caracter == '\r' || caracter == '\n') {
          if (caracter == '\r' &&
              i + 1 < contenido.length &&
              contenido[i + 1] == '\n') {
            i++;
          }
          filaActual.add(celdaActual.toString());
          celdaActual.clear();
          filas.add(filaActual);
          filaActual = <String>[];
        } else {
          celdaActual.write(caracter);
        }
      }
    }

    if (celdaActual.isNotEmpty || filaActual.isNotEmpty) {
      filaActual.add(celdaActual.toString());
      filas.add(filaActual);
    }
    return filas;
  }

  static String _detectarDelimitadorCsv(String lineaMuestra) {
    var comas = 0;
    var puntosYComa = 0;
    var tabulaciones = 0;
    var enComillas = false;
    for (var i = 0; i < lineaMuestra.length; i++) {
      final c = lineaMuestra[i];
      if (c == '"') {
        enComillas = !enComillas;
      } else if (!enComillas) {
        if (c == ',') comas++;
        if (c == ';') puntosYComa++;
        if (c == '\t') tabulaciones++;
      }
    }
    if (puntosYComa > comas && puntosYComa >= tabulaciones) return ';';
    if (tabulaciones > comas && tabulaciones > puntosYComa) return '\t';
    return ',';
  }

  // ---------------------------------------------------------------------------
  // Lector OpenXML Excel (.xlsx) sin dependencias externas de XML
  // ---------------------------------------------------------------------------
  static List<List<String>> _leerFilasDesdeXlsx(Uint8List bytes) {
    final archivoZip = ZipDecoder().decodeBytes(bytes);
    final cadenasCompartidas = _extraerSharedStringsXlsx(archivoZip);

    // Prioriza la primera hoja de horarios (sheet1.xml) o recorre hojas de trabajo.
    final hojas =
        archivoZip.files
            .where(
              (f) =>
                  f.isFile &&
                  f.name.startsWith('xl/worksheets/sheet') &&
                  f.name.endsWith('.xml'),
            )
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));

    if (hojas.isEmpty) {
      throw const FormatException('El archivo .xlsx no contiene hojas.');
    }

    for (final hoja in hojas) {
      final xmlHoja = utf8.decode(hoja.content, allowMalformed: true);
      final filasHoja = _extraerFilasDeHojaXml(xmlHoja, cadenasCompartidas);
      final tieneEncabezadoReconocible = filasHoja.any(
        (fila) =>
            !_esFilaVaciaOComentario(fila) &&
            (_detectarColumnasDesdeEncabezado(fila) != null ||
                (fila.length >= 3 && _parsearFechaFlexible(fila[0]) != null)),
      );
      if (tieneEncabezadoReconocible) {
        return filasHoja;
      }
    }

    final primeraXml = utf8.decode(hojas.first.content, allowMalformed: true);
    return _extraerFilasDeHojaXml(primeraXml, cadenasCompartidas);
  }

  static List<String> _extraerSharedStringsXlsx(Archive archivoZip) {
    final entrada = archivoZip.files
        .where((f) => f.isFile && f.name == 'xl/sharedStrings.xml')
        .firstOrNull;
    if (entrada == null) return const <String>[];

    final xml = utf8.decode(entrada.content, allowMalformed: true);
    final items = <String>[];
    final patronSi = RegExp(r'<si\b[^>]*>(.*?)</si>', dotAll: true);
    final patronTexto = RegExp(r'<t(?:\s[^>]*)?>(.*?)</t>', dotAll: true);

    for (final coincidenciaSi in patronSi.allMatches(xml)) {
      final bloque = coincidenciaSi.group(1) ?? '';
      final buffer = StringBuffer();
      for (final coincidenciaT in patronTexto.allMatches(bloque)) {
        buffer.write(_decodificarEntidadesXml(coincidenciaT.group(1) ?? ''));
      }
      items.add(buffer.toString());
    }
    return items;
  }

  static List<List<String>> _extraerFilasDeHojaXml(
    String xmlHoja,
    List<String> cadenasCompartidas,
  ) {
    final filas = <List<String>>[];
    final patronFila = RegExp(r'<row\b[^>]*>(.*?)</row>', dotAll: true);
    final patronCelda = RegExp(r'<c\b([^>]*?)(?:/>|>(.*?)</c>)', dotAll: true);
    final patronAtributoRef = RegExp(r'\br="([A-Za-z]+)\d+"');
    final patronAtributoTipo = RegExp(r'\bt="([^"]+)"');
    final patronValor = RegExp(r'<v(?:\s[^>]*)?>(.*?)</v>', dotAll: true);
    final patronTextoInline = RegExp(r'<t(?:\s[^>]*)?>(.*?)</t>', dotAll: true);

    for (final coincidenciaFila in patronFila.allMatches(xmlHoja)) {
      final interiorFila = coincidenciaFila.group(1) ?? '';
      final celdasPorColumna = <int, String>{};
      var maxColumna = -1;
      var cursorColumna = 0;

      for (final coincidenciaCelda in patronCelda.allMatches(interiorFila)) {
        final atributos = coincidenciaCelda.group(1) ?? '';
        final interiorCelda = coincidenciaCelda.group(2) ?? '';

        final refMatch = patronAtributoRef.firstMatch(atributos);
        final indiceColumna = refMatch != null
            ? _convertirLetrasColumnaAIndice(refMatch.group(1)!)
            : cursorColumna;
        cursorColumna = indiceColumna + 1;
        if (indiceColumna > maxColumna) {
          maxColumna = indiceColumna;
        }

        final tipo = patronAtributoTipo.firstMatch(atributos)?.group(1) ?? '';
        String valorExtraido = '';
        if (tipo == 'inlineStr') {
          final buffer = StringBuffer();
          for (final t in patronTextoInline.allMatches(interiorCelda)) {
            buffer.write(_decodificarEntidadesXml(t.group(1) ?? ''));
          }
          valorExtraido = buffer.toString();
        } else {
          final crudoV = _decodificarEntidadesXml(
            patronValor.firstMatch(interiorCelda)?.group(1) ?? '',
          );
          if (tipo == 's') {
            final idx = int.tryParse(crudoV.trim());
            if (idx != null && idx >= 0 && idx < cadenasCompartidas.length) {
              valorExtraido = cadenasCompartidas[idx];
            }
          } else {
            valorExtraido = crudoV;
          }
        }

        celdasPorColumna[indiceColumna] = valorExtraido;
      }

      if (maxColumna >= 0) {
        final listaFila = List<String>.generate(
          maxColumna + 1,
          (indice) => celdasPorColumna[indice] ?? '',
          growable: false,
        );
        filas.add(listaFila);
      }
    }
    return filas;
  }

  static int _convertirLetrasColumnaAIndice(String letras) {
    var resultado = 0;
    final mayusculas = letras.toUpperCase();
    for (var i = 0; i < mayusculas.length; i++) {
      final codigo = mayusculas.codeUnitAt(i);
      if (codigo >= 65 && codigo <= 90) {
        resultado = (resultado * 26) + (codigo - 64);
      }
    }
    return resultado > 0 ? resultado - 1 : 0;
  }

  static String _decodificarEntidadesXml(String texto) {
    if (!texto.contains('&')) return texto;
    return texto
        .replaceAllMapped(_patronEntidadDecimal, (m) {
          final codigo = int.tryParse(m.group(1) ?? '');
          return codigo != null ? String.fromCharCode(codigo) : m.group(0)!;
        })
        .replaceAllMapped(_patronEntidadHex, (m) {
          final codigo = int.tryParse(m.group(1) ?? '', radix: 16);
          return codigo != null ? String.fromCharCode(codigo) : m.group(0)!;
        })
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&');
  }
}

class _MapaColumnasHorario {
  const _MapaColumnasHorario({
    required this.columnaFecha,
    required this.columnaHoraInicio,
    required this.columnaHoraFin,
    this.columnaDuracion,
    this.columnaDescanso,
    this.columnaEstado,
  });

  final int columnaFecha;
  final int columnaHoraInicio;
  final int columnaHoraFin;
  final int? columnaDuracion;
  final int? columnaDescanso;
  final int? columnaEstado;
}
