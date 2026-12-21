import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';

import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/modulos/paciente/modelos/cita_paciente.dart';
import 'package:boom/modulos/profesional/modelos/cita_profesional.dart';
import 'package:boom/modulos/profesional/modelos/horario_disponibilidad.dart';
import 'package:boom/modelos/adelanto_cita.dart';

/// Formatos estandar soportados para descarga de horarios y citas en PsicoBloom.
enum FormatoArchivoExportacion {
  csv('CSV (.csv)', 'CSV', 'csv', 'text/csv'),
  excel(
    'Excel (.xlsx)',
    'Excel',
    'xlsx',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  ),
  pdf('PDF (.pdf)', 'PDF', 'pdf', 'application/pdf');

  const FormatoArchivoExportacion(
    this.etiqueta,
    this.nombreCorto,
    this.extensionArchivo,
    this.tipoMime,
  );

  final String etiqueta;
  final String nombreCorto;
  final String extensionArchivo;
  final String tipoMime;
}

/// Documento binario generado en memoria listo para guardarse en el dispositivo.
class ArchivoExportadoGenerado {
  const ArchivoExportadoGenerado({
    required this.nombreArchivo,
    required this.bytes,
    required this.formato,
    required this.totalRegistros,
  });

  final String nombreArchivo;
  final Uint8List bytes;
  final FormatoArchivoExportacion formato;
  final int totalRegistros;
}

/// Firma inyectable para guardar un archivo exportado en el dispositivo o navegador.
typedef GuardadorArchivoExportacion = Future<String?> Function({
  required String nombreArchivo,
  required Uint8List bytes,
  required String tipoMime,
  String? tituloDialogo,
});

/// Servicio centralizado para generar plantillas descargables (CSV/Excel) y
/// exportar horarios o citas actualizadas en CSV, Excel (.xlsx) y PDF (.pdf).
class ServicioExportacionAgendaCitas {
  const ServicioExportacionAgendaCitas._();

  /// Abre el dialogo nativo para almacenar los [bytes] con su [nombreArchivo].
  static Future<String?> guardarArchivoEnDispositivo({
    required String nombreArchivo,
    required Uint8List bytes,
    required String tipoMime,
    String? tituloDialogo,
  }) async {
    final uriGuardado = await FilePicker.saveFile(
      fileName: nombreArchivo,
      bytes: bytes,
      mimeType: tipoMime,
      dialogTitle: tituloDialogo ?? 'Guardar archivo de PsicoBloom',
    );
    return uriGuardado?.toString();
  }

  // ---------------------------------------------------------------------------
  // 1. PLANTILLAS DESCARGABLES PARA EL PROFESIONAL (CSV y EXCEL)
  // ---------------------------------------------------------------------------

  static ArchivoExportadoGenerado generarPlantillaHorarios({
    required FormatoArchivoExportacion formato,
    DateTime? referenciaEcuador,
  }) {
    final formatoEfectivo = formato == FormatoArchivoExportacion.pdf
        ? FormatoArchivoExportacion.csv
        : formato;
    final base = HorarioDisponibilidad.normalizarFechaSoloDia(
      referenciaEcuador ?? HorarioDisponibilidad.obtenerAhoraEnEcuador(),
    );
    final fechaEjemplo1 = HorarioDisponibilidad.formatearFechaIso(
      base.add(const Duration(days: 2)),
    );
    final fechaEjemplo2 = HorarioDisponibilidad.formatearFechaIso(
      base.add(const Duration(days: 3)),
    );
    final fechaEjemplo3 = HorarioDisponibilidad.formatearFechaIso(
      base.add(const Duration(days: 4)),
    );

    const encabezados = <String>[
      'fecha',
      'hora_inicio',
      'hora_fin',
      'duracion_minutos',
      'descanso_minutos',
    ];
    final filasEjemplo = <List<String>>[
      <String>[fechaEjemplo1, '09:00', '12:00', '60', '0'],
      <String>[fechaEjemplo2, '15:00', '16:00', '', ''],
      <String>[fechaEjemplo3, '08:30', '11:30', '45', '15'],
    ];

    if (formatoEfectivo == FormatoArchivoExportacion.excel) {
      final bytes = _construirLibroExcel(
        hojas: <_HojaExcelDefinicion>[
          _HojaExcelDefinicion(
            nombreHoja: 'Horarios',
            encabezados: encabezados,
            filas: filasEjemplo,
            anchosColumnas: const <double>[16, 14, 14, 20, 20],
          ),
          const _HojaExcelDefinicion(
            nombreHoja: 'Instrucciones',
            encabezados: <String>['Campo', 'Descripción y formato recomendado'],
            filas: <List<String>>[
              <String>[
                'fecha',
                'Obligatorio. Formato AAAA-MM-DD (ej. 2026-12-15) o DD/MM/AAAA.',
              ],
              <String>[
                'hora_inicio',
                'Obligatorio. Hora inicial en formato 24h HH:MM (ej. 09:00).',
              ],
              <String>[
                'hora_fin',
                'Obligatorio. Hora final posterior a hora_inicio (ej. 12:00).',
              ],
              <String>[
                'duracion_minutos',
                'Opcional. Si se indica (ej. 60), divide el bloque automáticamente en turnos.',
              ],
              <String>[
                'descanso_minutos',
                'Opcional. Minutos de pausa entre cada turno generado (ej. 0 o 15).',
              ],
            ],
            anchosColumnas: <double>[22, 68],
          ),
        ],
      );
      return ArchivoExportadoGenerado(
        nombreArchivo: 'plantilla_horarios_psicobloom.xlsx',
        bytes: bytes,
        formato: FormatoArchivoExportacion.excel,
        totalRegistros: filasEjemplo.length,
      );
    }

    final bytesCsv = _codificarCsvConBom(
      encabezados: encabezados,
      filas: filasEjemplo,
    );
    return ArchivoExportadoGenerado(
      nombreArchivo: 'plantilla_horarios_psicobloom.csv',
      bytes: bytesCsv,
      formato: FormatoArchivoExportacion.csv,
      totalRegistros: filasEjemplo.length,
    );
  }

  // ---------------------------------------------------------------------------
  // 2. EXPORTACION VIVA DE HORARIOS Y CITAS DEL PROFESIONAL (CSV, EXCEL, PDF)
  // ---------------------------------------------------------------------------

  static ArchivoExportadoGenerado generarReporteProfesional({
    required FormatoArchivoExportacion formato,
    required List<HorarioDisponibilidad> horarios,
    required List<CitaProfesional> citas,
    Map<String, DiaNoLaborableProfesional> diasNoLaborables =
        const <String, DiaNoLaborableProfesional>{},
    required String nombreProfesional,
    DateTime? referenciaEcuador,
  }) {
    final ahoraEc =
        referenciaEcuador ?? HorarioDisponibilidad.obtenerAhoraEnEcuador();
    final marcaArchivo = HorarioDisponibilidad.formatearFechaIso(ahoraEc);

    final citasPorDisponibilidad = <String, CitaProfesional>{};
    for (final cita in citas) {
      final existente = citasPorDisponibilidad[cita.idDisponibilidad];
      if (existente == null ||
          _prioridadEstadoCita(cita) > _prioridadEstadoCita(existente)) {
        citasPorDisponibilidad[cita.idDisponibilidad] = cita;
      }
    }

    final horariosOrdenados = List<HorarioDisponibilidad>.from(horarios)
      ..sort((a, b) {
        final cmp = a.fechaIso.compareTo(b.fechaIso);
        if (cmp != 0) return cmp;
        return a.minutosInicio.compareTo(b.minutosInicio);
      });

    final idsIncluidos = <String>{};
    final filasDatos = <List<String>>[];

    for (final horario in horariosOrdenados) {
      idsIncluidos.add(horario.idDisponibilidad);
      final citaVinculada = citasPorDisponibilidad[horario.idDisponibilidad];
      final esNoLab = diasNoLaborables.containsKey(horario.fechaIso);
      final estadoHorario = esNoLab && !horario.esReservada
          ? 'No laborable (${horario.etiquetaEstado})'
          : horario.etiquetaEstado;

      filasDatos.add(<String>[
        horario.fechaIso,
        HorarioDisponibilidad.formatearNombreDiaSemana(horario.fecha),
        horario.horaInicioNormalizada,
        horario.horaFinNormalizada,
        '${horario.duracionMinutos}',
        estadoHorario,
        citaVinculada?.nombrePaciente ?? '—',
        citaVinculada?.etiquetaEstado ?? 'Sin cita',
        citaVinculada?.modalidadProfesional ?? '—',
      ]);
    }

    // Incluye citas activas/historicas cuyo intervalo no estuviera en la lista local.
    final citasRestantes =
        citas.where((c) => !idsIncluidos.contains(c.idDisponibilidad)).toList()
          ..sort((a, b) {
            final cmp = a.fechaIso.compareTo(b.fechaIso);
            if (cmp != 0) return cmp;
            return a.minutosInicio.compareTo(b.minutosInicio);
          });

    for (final cita in citasRestantes) {
      filasDatos.add(<String>[
        cita.fechaIso,
        HorarioDisponibilidad.formatearNombreDiaSemana(cita.fecha),
        cita.horaInicioNormalizada,
        cita.horaFinNormalizada,
        '${cita.duracionMinutos}',
        cita.esConfirmada || cita.esPendiente ? 'Reservado' : 'Disponible',
        cita.nombrePaciente,
        cita.etiquetaEstado,
        cita.modalidadProfesional,
      ]);
    }

    const encabezados = <String>[
      'fecha',
      'dia',
      'hora_inicio',
      'hora_fin',
      'duracion_minutos',
      'estado',
      'paciente',
      'estado_cita',
      'modalidad',
    ];

    const encabezadosLegiblesPdf = <String>[
      'Fecha',
      'Día',
      'Inicio',
      'Fin',
      'Min',
      'Horario',
      'Paciente',
      'Cita',
      'Modalidad',
    ];

    final nombreLimpio = nombreProfesional.trim().isNotEmpty
        ? nombreProfesional.trim()
        : 'Profesional PsicoBloom';

    switch (formato) {
      case FormatoArchivoExportacion.csv:
        return ArchivoExportadoGenerado(
          nombreArchivo: 'horarios_profesional_$marcaArchivo.csv',
          bytes: _codificarCsvConBom(
            encabezados: encabezados,
            filas: filasDatos,
          ),
          formato: FormatoArchivoExportacion.csv,
          totalRegistros: filasDatos.length,
        );

      case FormatoArchivoExportacion.excel:
        return ArchivoExportadoGenerado(
          nombreArchivo: 'horarios_profesional_$marcaArchivo.xlsx',
          bytes: _construirLibroExcel(
            hojas: <_HojaExcelDefinicion>[
              _HojaExcelDefinicion(
                nombreHoja: 'Horarios y Citas',
                encabezados: encabezados,
                filas: filasDatos,
                anchosColumnas: const <double>[
                  14,
                  13,
                  13,
                  13,
                  17,
                  18,
                  26,
                  15,
                  15,
                ],
              ),
            ],
          ),
          formato: FormatoArchivoExportacion.excel,
          totalRegistros: filasDatos.length,
        );

      case FormatoArchivoExportacion.pdf:
        final disponibles = horarios.where((h) => h.esDisponible).length;
        final reservados = horarios.where((h) => h.esReservada).length;
        final confirmadas = citas.where((c) => c.esConfirmada).length;
        return ArchivoExportadoGenerado(
          nombreArchivo: 'horarios_profesional_$marcaArchivo.pdf',
          bytes: _generarDocumentoPdfTabla(
            tituloReporte: 'Agenda de Horarios y Citas — Profesional',
            subtituloUsuario: 'Profesional: $nombreLimpio',
            resumenEstadistico:
                'Total registros: ${filasDatos.length}  |  Disponibles: $disponibles  |  Reservados: $reservados  |  Citas confirmadas: $confirmadas',
            fechaGeneracionTexto: _formatearMarcaTiempoEcuador(ahoraEc),
            encabezados: encabezadosLegiblesPdf,
            filas: filasDatos,
            pesosColumnas: const <double>[11, 10, 7, 7, 6, 14, 21, 12, 12],
          ),
          formato: FormatoArchivoExportacion.pdf,
          totalRegistros: filasDatos.length,
        );
    }
  }

  // ---------------------------------------------------------------------------
  // 3. EXPORTACION VIVA DE CITAS DEL PACIENTE (CSV, EXCEL, PDF — SIN SUBIDA)
  // ---------------------------------------------------------------------------

  static ArchivoExportadoGenerado generarReportePaciente({
    required FormatoArchivoExportacion formato,
    required List<CitaPaciente> citas,
    required String nombrePaciente,
    DateTime? referenciaUtc,
  }) {
    final ahoraEc = HorarioDisponibilidad.obtenerAhoraEnEcuador(
      referenciaUtc: referenciaUtc,
    );
    final marcaArchivo = HorarioDisponibilidad.formatearFechaIso(ahoraEc);

    final ordenadas = List<CitaPaciente>.from(citas)
      ..sort((a, b) {
        final cmp = a.fechaIso.compareTo(b.fechaIso);
        if (cmp != 0) return cmp;
        return a.minutosInicio.compareTo(b.minutosInicio);
      });

    final filasDatos = ordenadas
        .map((cita) {
          final estadoVisible = cita.etiquetaEstadoEnEcuador(
            referenciaUtc: referenciaUtc,
          );
          final direccionVisible = cita.debeMostrarDireccionConsultorio
              ? cita.direccionConsultorio
              : (cita.esModalidadVirtual ? 'Atención virtual' : '—');
          return <String>[
            cita.fechaIso,
            HorarioDisponibilidad.formatearNombreDiaSemana(cita.fecha),
            cita.horaInicioNormalizada,
            cita.horaFinNormalizada,
            '${cita.duracionMinutos}',
            cita.nombreProfesional,
            cita.especialidadProfesional,
            cita.modalidadProfesional,
            estadoVisible,
            direccionVisible,
          ];
        })
        .toList(growable: false);

    const encabezadosCsvExcel = <String>[
      'Fecha',
      'Día',
      'Hora inicio',
      'Hora fin',
      'Duración (min)',
      'Profesional',
      'Especialidad',
      'Modalidad',
      'Estado',
      'Ubicación / Modalidad atención',
    ];

    const encabezadosPdf = <String>[
      'Fecha',
      'Día',
      'Inicio',
      'Fin',
      'Profesional',
      'Especialidad',
      'Modalidad',
      'Estado',
    ];

    final filasPdf = filasDatos
        .map((f) => <String>[f[0], f[1], f[2], f[3], f[5], f[6], f[7], f[8]])
        .toList(growable: false);

    final nombreLimpio = nombrePaciente.trim().isNotEmpty
        ? nombrePaciente.trim()
        : 'Paciente PsicoBloom';

    switch (formato) {
      case FormatoArchivoExportacion.csv:
        return ArchivoExportadoGenerado(
          nombreArchivo: 'mis_citas_psicobloom_$marcaArchivo.csv',
          bytes: _codificarCsvConBom(
            encabezados: encabezadosCsvExcel,
            filas: filasDatos,
          ),
          formato: FormatoArchivoExportacion.csv,
          totalRegistros: filasDatos.length,
        );

      case FormatoArchivoExportacion.excel:
        return ArchivoExportadoGenerado(
          nombreArchivo: 'mis_citas_psicobloom_$marcaArchivo.xlsx',
          bytes: _construirLibroExcel(
            hojas: <_HojaExcelDefinicion>[
              _HojaExcelDefinicion(
                nombreHoja: 'Mis Citas',
                encabezados: encabezadosCsvExcel,
                filas: filasDatos,
                anchosColumnas: const <double>[
                  14,
                  13,
                  13,
                  13,
                  15,
                  25,
                  22,
                  14,
                  22,
                  30,
                ],
              ),
            ],
          ),
          formato: FormatoArchivoExportacion.excel,
          totalRegistros: filasDatos.length,
        );

      case FormatoArchivoExportacion.pdf:
        final confirmadas = ordenadas.where((c) => c.esConfirmada).length;
        final pendientes = ordenadas
            .where(
              (c) =>
                  c.esPendiente &&
                  !c.esSolicitudPendienteVencida(referenciaUtc: referenciaUtc),
            )
            .length;
        return ArchivoExportadoGenerado(
          nombreArchivo: 'mis_citas_psicobloom_$marcaArchivo.pdf',
          bytes: _generarDocumentoPdfTabla(
            tituloReporte: 'Mis Citas y Horarios Agendados — PsicoBloom',
            subtituloUsuario: 'Paciente: $nombreLimpio',
            resumenEstadistico:
                'Total citas registradas: ${filasDatos.length}  |  Confirmadas: $confirmadas  |  Pendientes vigentes: $pendientes',
            fechaGeneracionTexto: _formatearMarcaTiempoEcuador(ahoraEc),
            encabezados: encabezadosPdf,
            filas: filasPdf,
            pesosColumnas: const <double>[11, 10, 7, 7, 22, 18, 11, 14],
          ),
          formato: FormatoArchivoExportacion.pdf,
          totalRegistros: filasDatos.length,
        );
    }
  }

  static int _prioridadEstadoCita(CitaProfesional cita) {
    if (cita.esConfirmada) return 4;
    if (cita.esPendiente) return 3;
    if (cita.esCancelada) return 2;
    return 1;
  }

  static String _formatearMarcaTiempoEcuador(DateTime fechaHoraEc) {
    final fecha = HorarioDisponibilidad.formatearFechaIso(fechaHoraEc);
    final hora =
        '${fechaHoraEc.hour.toString().padLeft(2, '0')}:${fechaHoraEc.minute.toString().padLeft(2, '0')}';
    return '$fecha $hora (América/Guayaquil, UTC-05:00)';
  }

  // ---------------------------------------------------------------------------
  // Generador CSV RFC-4180 con BOM UTF-8 (compatible con Excel en español)
  // ---------------------------------------------------------------------------
  static Uint8List _codificarCsvConBom({
    required List<String> encabezados,
    required List<List<String>> filas,
  }) {
    final buffer = StringBuffer('\uFEFF');
    buffer.writeln(encabezados.map(_escaparCeldaCsv).join(','));
    for (final fila in filas) {
      buffer.writeln(fila.map(_escaparCeldaCsv).join(','));
    }
    return Uint8List.fromList(utf8.encode(buffer.toString()));
  }

  static String _escaparCeldaCsv(String valor) {
    final limpio = valor.replaceAll('\r\n', ' ').replaceAll('\n', ' ');
    if (limpio.contains(',') || limpio.contains(';') || limpio.contains('"')) {
      return '"${limpio.replaceAll('"', '""')}"';
    }
    return limpio;
  }

  // ---------------------------------------------------------------------------
  // Generador nativo OpenXML (.xlsx) con estilos corporativos PsicoBloom
  // ---------------------------------------------------------------------------
  static Uint8List _construirLibroExcel({
    required List<_HojaExcelDefinicion> hojas,
  }) {
    final archivoZip = Archive();

    final overridesHojas = StringBuffer();
    final sheetsWorkbook = StringBuffer();
    final relsWorkbook = StringBuffer();

    for (var i = 0; i < hojas.length; i++) {
      final numero = i + 1;
      overridesHojas.write(
        '<Override PartName="/xl/worksheets/sheet$numero.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>',
      );
      sheetsWorkbook.write(
        '<sheet name="${_escaparXml(hojas[i].nombreHoja)}" sheetId="$numero" r:id="rId$numero"/>',
      );
      relsWorkbook.write(
        '<Relationship Id="rId$numero" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" '
        'Target="worksheets/sheet$numero.xml"/>',
      );
    }
    final idEstiloRel = hojas.length + 1;

    _agregarArchivoTextoZip(
      archivoZip,
      '[Content_Types].xml',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
          '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
          '<Default Extension="xml" ContentType="application/xml"/>'
          '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
          '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
          '$overridesHojas'
          '</Types>',
    );

    _agregarArchivoTextoZip(
      archivoZip,
      '_rels/.rels',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
          '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
          '</Relationships>',
    );

    _agregarArchivoTextoZip(
      archivoZip,
      'xl/workbook.xml',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
          'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
          '<sheets>$sheetsWorkbook</sheets>'
          '</workbook>',
    );

    _agregarArchivoTextoZip(
      archivoZip,
      'xl/_rels/workbook.xml.rels',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
          '$relsWorkbook'
          '<Relationship Id="rId$idEstiloRel" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
          '</Relationships>',
    );

    // Estilo 0: celda normal con borde suave; Estilo 1: encabezado PsicoBloom (#6D4BC3, texto blanco en negrita)
    _agregarArchivoTextoZip(
      archivoZip,
      'xl/styles.xml',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
          '<fonts count="2">'
          '<font><sz val="11"/><color rgb="FF2D253A"/><name val="Calibri"/></font>'
          '<font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font>'
          '</fonts>'
          '<fills count="3">'
          '<fill><patternFill patternType="none"/></fill>'
          '<fill><patternFill patternType="gray125"/></fill>'
          '<fill><patternFill patternType="solid"><fgColor rgb="FF6D4BC3"/><bgColor indexed="64"/></patternFill></fill>'
          '</fills>'
          '<borders count="2">'
          '<border><left/><right/><top/><bottom/><diagonal/></border>'
          '<border>'
          '<left style="thin"><color rgb="FFD8D0E5"/></left>'
          '<right style="thin"><color rgb="FFD8D0E5"/></right>'
          '<top style="thin"><color rgb="FFD8D0E5"/></top>'
          '<bottom style="thin"><color rgb="FFD8D0E5"/></bottom>'
          '<diagonal/>'
          '</border>'
          '</borders>'
          '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
          '<cellXfs count="2">'
          '<xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyBorder="1"/>'
          '<xf numFmtId="0" fontId="1" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1"/>'
          '</cellXfs>'
          '</styleSheet>',
    );

    for (var i = 0; i < hojas.length; i++) {
      final numero = i + 1;
      _agregarArchivoTextoZip(
        archivoZip,
        'xl/worksheets/sheet$numero.xml',
        _construirXmlHojaExcel(hojas[i]),
      );
    }

    final codificado = ZipEncoder().encode(archivoZip);
    return Uint8List.fromList(codificado);
  }

  static String _construirXmlHojaExcel(_HojaExcelDefinicion definicion) {
    final colsXml = StringBuffer();
    if (definicion.anchosColumnas.isNotEmpty) {
      colsXml.write('<cols>');
      for (var c = 0; c < definicion.anchosColumnas.length; c++) {
        final colNum = c + 1;
        final ancho = definicion.anchosColumnas[c];
        colsXml.write(
          '<col min="$colNum" max="$colNum" width="$ancho" customWidth="1"/>',
        );
      }
      colsXml.write('</cols>');
    }

    final filasXml = StringBuffer();
    // Fila 1: encabezados con estilo 1
    filasXml.write('<row r="1" ht="22" customHeight="1">');
    for (var c = 0; c < definicion.encabezados.length; c++) {
      final ref = '${_convertirIndiceALetrasColumna(c)}1';
      filasXml.write(
        '<c r="$ref" s="1" t="inlineStr"><is><t xml:space="preserve">${_escaparXml(definicion.encabezados[c])}</t></is></c>',
      );
    }
    filasXml.write('</row>');

    // Filas de datos con estilo 0
    for (var r = 0; r < definicion.filas.length; r++) {
      final numeroFila = r + 2;
      final fila = definicion.filas[r];
      filasXml.write('<row r="$numeroFila">');
      for (var c = 0; c < fila.length; c++) {
        final ref = '${_convertirIndiceALetrasColumna(c)}$numeroFila';
        final valor = fila[c];
        filasXml.write(
          '<c r="$ref" s="0" t="inlineStr"><is><t xml:space="preserve">${_escaparXml(valor)}</t></is></c>',
        );
      }
      filasXml.write('</row>');
    }

    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        '$colsXml'
        '<sheetData>$filasXml</sheetData>'
        '</worksheet>';
  }

  static String _convertirIndiceALetrasColumna(int indiceBaseCero) {
    var n = indiceBaseCero + 1;
    var letras = '';
    while (n > 0) {
      final resto = (n - 1) % 26;
      letras = String.fromCharCode(65 + resto) + letras;
      n = (n - 1) ~/ 26;
    }
    return letras;
  }

  static void _agregarArchivoTextoZip(
    Archive archivoZip,
    String rutaInterna,
    String contenidoXml,
  ) {
    final bytes = utf8.encode(contenidoXml);
    archivoZip.addFile(ArchiveFile(rutaInterna, bytes.length, bytes));
  }

  static String _escaparXml(String valor) {
    return valor
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  // ---------------------------------------------------------------------------
  // Generador PDF 1.4 (ISO 32000-1) con codificacion WinAnsi para español
  // ---------------------------------------------------------------------------
  // ---------------------------------------------------------------------------
  // 4. REPORTES ADMINISTRATIVOS COMPLETOS (CITAS Y USUARIOS: CSV, EXCEL, PDF)
  // ---------------------------------------------------------------------------

  static String _seudonimizarNombre(String nombreCompleto) {
    final partes = nombreCompleto
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (partes.isEmpty) return '—';
    return partes.map((p) => '${p[0].toUpperCase()}.').join(' ');
  }

  static String _formatearFechaRegistroAdmin(DateTime? fecha) {
    if (fecha == null) return '—';
    final local = fecha.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    final yyyy = local.year.toString();
    return '$yyyy-$mm-$dd';
  }

  static String _formatearFechaHoraCortaAdmin(DateTime? fecha) {
    if (fecha == null) return '—';
    final local = fecha.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    final yyyy = local.year.toString();
    final hh = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$yyyy-$mm-$dd $hh:$min';
  }

  /// Genera un reporte administrativo completo de citas (CSV, XLSX o PDF)
  /// conforme a minimizacion de datos (LOPDP / HIPAA): sin contenido clinico.
  static ArchivoExportadoGenerado generarReporteCitasAdministracion({
    required FormatoArchivoExportacion formato,
    required List<CitaAdministracion> citas,
    Map<String, ResumenAdelantoCita> adelantosPorCita =
        const <String, ResumenAdelantoCita>{},
    required String nombreAdministrador,
    String filtroAplicado = 'Todas',
    bool seudonimizado = false,
    bool enIngles = false,
    DateTime? referenciaEcuador,
  }) {
    final ahoraEc =
        referenciaEcuador ?? HorarioDisponibilidad.obtenerAhoraEnEcuador();
    final marcaArchivo = HorarioDisponibilidad.formatearFechaIso(ahoraEc);
    final adminLimpio = nombreAdministrador.trim().isNotEmpty
        ? nombreAdministrador.trim()
        : (enIngles ? 'PsicoBloom Administrator' : 'Administrador PsicoBloom');

    final ordenadas = List<CitaAdministracion>.from(citas)
      ..sort((a, b) {
        final cmp = b.fecha.compareTo(a.fecha);
        if (cmp != 0) return cmp;
        return b.horaInicio.compareTo(a.horaInicio);
      });

    String estadoLocalizado(CitaAdministracion cita) {
      if (!enIngles) return cita.estadoLegible;
      switch (cita.estado) {
        case 'pendiente':
          return 'Pending';
        case 'confirmada':
          return 'Confirmed';
        case 'rechazada':
          return 'Declined';
        case 'cancelada':
          return 'Cancelled';
        case 'finalizada':
          return 'Completed';
        default:
          return cita.estado;
      }
    }

    final filasDatos = ordenadas.map((cita) {
      final codigoCorto = cita.idCita.length >= 8
          ? cita.idCita.substring(0, 8).toUpperCase()
          : cita.idCita.toUpperCase();
      final paciente = seudonimizado
          ? _seudonimizarNombre(cita.pacienteNombre)
          : cita.pacienteNombre;
      final profesional = seudonimizado
          ? _seudonimizarNombre(cita.profesionalNombre)
          : cita.profesionalNombre;
      final adelanto = adelantosPorCita[cita.idCita];
      final estadoAdelanto = adelanto != null
          ? adelanto.etiquetaEstado
          : (enIngles ? 'No deposit' : 'Sin adelanto');

      return <String>[
        codigoCorto,
        cita.fecha,
        cita.horaInicio,
        cita.horaFin,
        paciente,
        profesional,
        estadoLocalizado(cita),
        estadoAdelanto,
        _formatearFechaHoraCortaAdmin(cita.fechaSolicitud),
        cita.motivoRespuesta?.trim().isNotEmpty == true
            ? cita.motivoRespuesta!.trim()
            : '—',
      ];
    }).toList();

    final encabezados = enIngles
        ? const <String>[
            'code',
            'date',
            'start_time',
            'end_time',
            'patient',
            'specialist',
            'status',
            'deposit_status',
            'requested_at',
            'reason',
          ]
        : const <String>[
            'codigo',
            'fecha',
            'hora_inicio',
            'hora_fin',
            'paciente',
            'profesional',
            'estado',
            'adelanto',
            'fecha_solicitud',
            'motivo',
          ];

    final encabezadosPdf = enIngles
        ? const <String>[
            'Code',
            'Date',
            'Start',
            'End',
            'Patient',
            'Specialist',
            'Status',
            'Deposit',
            'Requested',
            'Reason',
          ]
        : const <String>[
            'Código',
            'Fecha',
            'Inicio',
            'Fin',
            'Paciente',
            'Profesional',
            'Estado',
            'Adelanto',
            'Solicitud',
            'Motivo',
          ];

    final pendientes = ordenadas.where((c) => c.estado == 'pendiente').length;
    final confirmadas = ordenadas.where((c) => c.estado == 'confirmada').length;
    final finalizadas = ordenadas.where((c) => c.estado == 'finalizada').length;
    final canceladas = ordenadas.where((c) => c.estado == 'cancelada').length;
    final rechazadas = ordenadas.where((c) => c.estado == 'rechazada').length;

    final sufijoPrivacidad = seudonimizado ? '_anon' : '';

    switch (formato) {
      case FormatoArchivoExportacion.csv:
        return ArchivoExportadoGenerado(
          nombreArchivo: 'citas_admin_$marcaArchivo$sufijoPrivacidad.csv',
          bytes: _codificarCsvConBom(
            encabezados: encabezados,
            filas: filasDatos,
          ),
          formato: FormatoArchivoExportacion.csv,
          totalRegistros: filasDatos.length,
        );

      case FormatoArchivoExportacion.excel:
        final filasResumen = enIngles
            ? <List<String>>[
                ['Generated by', adminLimpio],
                [
                  'Generated at (Ecuador)',
                  _formatearMarcaTiempoEcuador(ahoraEc),
                ],
                ['Filter applied', filtroAplicado],
                ['Pseudonymized mode', seudonimizado ? 'Yes (initials)' : 'No'],
                ['Total appointments', '${ordenadas.length}'],
                ['Pending', '$pendientes'],
                ['Confirmed', '$confirmadas'],
                ['Completed', '$finalizadas'],
                ['Cancelled', '$canceladas'],
                ['Declined', '$rechazadas'],
                [
                  'Privacy notice',
                  'Administrative metadata only. No clinical notes (HIPAA / LOPDP).',
                ],
              ]
            : <List<String>>[
                ['Generado por', adminLimpio],
                [
                  'Fecha generación (Ecuador)',
                  _formatearMarcaTiempoEcuador(ahoraEc),
                ],
                ['Filtro aplicado', filtroAplicado],
                ['Modo seudonimizado', seudonimizado ? 'Sí (iniciales)' : 'No'],
                ['Total de citas', '${ordenadas.length}'],
                ['Pendientes', '$pendientes'],
                ['Confirmadas', '$confirmadas'],
                ['Finalizadas', '$finalizadas'],
                ['Canceladas', '$canceladas'],
                ['Rechazadas', '$rechazadas'],
                [
                  'Aviso de privacidad',
                  'Solo metadatos operativos. Sin notas clínicas (LOPDP / HIPAA).',
                ],
              ];
        return ArchivoExportadoGenerado(
          nombreArchivo: 'citas_admin_$marcaArchivo$sufijoPrivacidad.xlsx',
          bytes: _construirLibroExcel(
            hojas: <_HojaExcelDefinicion>[
              _HojaExcelDefinicion(
                nombreHoja: enIngles ? 'Appointments' : 'Citas',
                encabezados: encabezados,
                filas: filasDatos,
                anchosColumnas: const <double>[
                  12,
                  13,
                  11,
                  11,
                  24,
                  24,
                  14,
                  22,
                  18,
                  24,
                ],
              ),
              _HojaExcelDefinicion(
                nombreHoja: enIngles ? 'Summary' : 'Resumen',
                encabezados: enIngles
                    ? const <String>['Metric', 'Value']
                    : const <String>['Indicador', 'Valor'],
                filas: filasResumen,
                anchosColumnas: const <double>[28, 56],
              ),
            ],
          ),
          formato: FormatoArchivoExportacion.excel,
          totalRegistros: filasDatos.length,
        );

      case FormatoArchivoExportacion.pdf:
        return ArchivoExportadoGenerado(
          nombreArchivo: 'citas_admin_$marcaArchivo$sufijoPrivacidad.pdf',
          bytes: _generarDocumentoPdfTabla(
            tituloReporte: enIngles
                ? 'PsicoBloom — Administrative Appointments Report'
                : 'PsicoBloom — Reporte Administrativo de Citas',
            subtituloUsuario: enIngles
                ? 'Admin: $adminLimpio  |  Filter: $filtroAplicado${seudonimizado ? '  |  Pseudonymized' : ''}'
                : 'Admin: $adminLimpio  |  Filtro: $filtroAplicado${seudonimizado ? '  |  Seudonimizado' : ''}',
            resumenEstadistico: enIngles
                ? 'Total: ${ordenadas.length}  |  Pending: $pendientes  |  Confirmed: $confirmadas  |  Completed: $finalizadas  |  Cancelled: $canceladas  |  Declined: $rechazadas'
                : 'Total: ${ordenadas.length}  |  Pendientes: $pendientes  |  Confirmadas: $confirmadas  |  Finalizadas: $finalizadas  |  Canceladas: $canceladas  |  Rechazadas: $rechazadas',
            fechaGeneracionTexto: _formatearMarcaTiempoEcuador(ahoraEc),
            encabezados: encabezadosPdf,
            filas: filasDatos,
            pesosColumnas: const <double>[8, 10, 6, 6, 15, 15, 10, 12, 10, 8],
          ),
          formato: FormatoArchivoExportacion.pdf,
          totalRegistros: filasDatos.length,
        );
    }
  }

  /// Genera un reporte administrativo completo de usuarios y estado de cuentas
  /// (activos vs bloqueados/deshabilitados) en CSV, Excel (.xlsx) o PDF (.pdf).
  static ArchivoExportadoGenerado generarReporteUsuariosAdministracion({
    required FormatoArchivoExportacion formato,
    required List<UsuarioAdministracion> usuarios,
    required String nombreAdministrador,
    String filtroAplicado = 'Todos',
    bool seudonimizado = false,
    bool enIngles = false,
    DateTime? referenciaEcuador,
  }) {
    final ahoraEc =
        referenciaEcuador ?? HorarioDisponibilidad.obtenerAhoraEnEcuador();
    final marcaArchivo = HorarioDisponibilidad.formatearFechaIso(ahoraEc);
    final adminLimpio = nombreAdministrador.trim().isNotEmpty
        ? nombreAdministrador.trim()
        : (enIngles ? 'PsicoBloom Administrator' : 'Administrador PsicoBloom');

    final ordenados = List<UsuarioAdministracion>.from(usuarios)
      ..sort((a, b) {
        if (a.cuentaActiva != b.cuentaActiva) {
          return a.cuentaActiva ? 1 : -1; // Bloqueados primero para visibilidad
        }
        return a.nombreCompleto.toLowerCase().compareTo(
          b.nombreCompleto.toLowerCase(),
        );
      });

    String rolLocalizado(UsuarioAdministracion u) {
      if (!enIngles) return u.rolLegible;
      switch (u.rol) {
        case 'profesional':
          return 'Specialist';
        case 'paciente':
          return 'Patient';
        case 'administrador':
          return 'Administrator';
        default:
          return u.rol;
      }
    }

    String aprobacionLocalizada(UsuarioAdministracion u) {
      if (u.rol != 'profesional') return '—';
      switch (u.aprobacion) {
        case 'aprobado':
          return enIngles ? 'Approved' : 'Aprobado';
        case 'rechazado':
          return enIngles ? 'Declined' : 'Rechazado';
        default:
          return enIngles ? 'Pending' : 'Pendiente';
      }
    }

    String enmascararCorreo(String correo) {
      final partes = correo.split('@');
      if (partes.length != 2 || partes.first.isEmpty) return '—';
      final usuario = partes.first;
      final prefijo = usuario.length <= 2
          ? usuario[0]
          : usuario.substring(0, 2);
      return '$prefijo***@${partes[1]}';
    }

    final filasDatos = ordenados.map((u) {
      final estadoCuenta = u.cuentaActiva
          ? (enIngles ? 'Active' : 'Activo')
          : (enIngles ? 'Blocked / Inactive' : 'Bloqueado / Inactivo');
      return <String>[
        seudonimizado
            ? _seudonimizarNombre(u.nombreCompleto)
            : u.nombreCompleto,
        seudonimizado ? enmascararCorreo(u.correo) : u.correo,
        rolLocalizado(u),
        estadoCuenta,
        aprobacionLocalizada(u),
        u.motivoEstadoCuenta?.trim().isNotEmpty == true
            ? u.motivoEstadoCuenta!.trim()
            : '—',
        _formatearFechaRegistroAdmin(u.creadoEn),
      ];
    }).toList();

    final encabezados = enIngles
        ? const <String>[
            'full_name',
            'email',
            'role',
            'account_status',
            'approval',
            'status_reason',
            'registered_at',
          ]
        : const <String>[
            'nombre_completo',
            'correo',
            'rol',
            'estado_cuenta',
            'aprobacion',
            'motivo_estado',
            'fecha_registro',
          ];

    final encabezadosPdf = enIngles
        ? const <String>[
            'Full name',
            'Email',
            'Role',
            'Account status',
            'Approval',
            'Status reason',
            'Registered',
          ]
        : const <String>[
            'Nombre completo',
            'Correo',
            'Rol',
            'Estado cuenta',
            'Aprobación',
            'Motivo estado',
            'Registro',
          ];

    final totalActivos = ordenados.where((u) => u.cuentaActiva).length;
    final totalBloqueados = ordenados.where((u) => !u.cuentaActiva).length;
    final totalPacientes = ordenados.where((u) => u.rol == 'paciente').length;
    final totalProfesionales = ordenados
        .where((u) => u.rol == 'profesional')
        .length;
    final profPendientes = ordenados
        .where(
          (u) =>
              u.rol == 'profesional' &&
              u.cuentaActiva &&
              u.aprobacion == 'pendiente',
        )
        .length;

    final sufijoPrivacidad = seudonimizado ? '_anon' : '';

    switch (formato) {
      case FormatoArchivoExportacion.csv:
        return ArchivoExportadoGenerado(
          nombreArchivo: 'usuarios_admin_$marcaArchivo$sufijoPrivacidad.csv',
          bytes: _codificarCsvConBom(
            encabezados: encabezados,
            filas: filasDatos,
          ),
          formato: FormatoArchivoExportacion.csv,
          totalRegistros: filasDatos.length,
        );

      case FormatoArchivoExportacion.excel:
        final filasResumen = enIngles
            ? <List<String>>[
                ['Generated by', adminLimpio],
                [
                  'Generated at (Ecuador)',
                  _formatearMarcaTiempoEcuador(ahoraEc),
                ],
                ['Filter applied', filtroAplicado],
                ['Pseudonymized mode', seudonimizado ? 'Yes' : 'No'],
                ['Total users', '${ordenados.length}'],
                ['Patients', '$totalPacientes'],
                ['Specialists', '$totalProfesionales'],
                ['Active accounts', '$totalActivos'],
                ['Blocked / Inactive accounts', '$totalBloqueados'],
                ['Pending specialist approvals', '$profPendientes'],
              ]
            : <List<String>>[
                ['Generado por', adminLimpio],
                [
                  'Fecha generación (Ecuador)',
                  _formatearMarcaTiempoEcuador(ahoraEc),
                ],
                ['Filtro aplicado', filtroAplicado],
                ['Modo seudonimizado', seudonimizado ? 'Sí' : 'No'],
                ['Total usuarios', '${ordenados.length}'],
                ['Pacientes', '$totalPacientes'],
                ['Profesionales', '$totalProfesionales'],
                ['Cuentas activas', '$totalActivos'],
                ['Cuentas bloqueadas / inactivas', '$totalBloqueados'],
                ['Profesionales pendientes', '$profPendientes'],
              ];

        return ArchivoExportadoGenerado(
          nombreArchivo: 'usuarios_admin_$marcaArchivo$sufijoPrivacidad.xlsx',
          bytes: _construirLibroExcel(
            hojas: <_HojaExcelDefinicion>[
              _HojaExcelDefinicion(
                nombreHoja: enIngles ? 'Users' : 'Usuarios',
                encabezados: encabezados,
                filas: filasDatos,
                anchosColumnas: const <double>[24, 28, 15, 20, 14, 30, 14],
              ),
              _HojaExcelDefinicion(
                nombreHoja: enIngles ? 'Summary' : 'Resumen',
                encabezados: enIngles
                    ? const <String>['Metric', 'Value']
                    : const <String>['Indicador', 'Valor'],
                filas: filasResumen,
                anchosColumnas: const <double>[32, 46],
              ),
            ],
          ),
          formato: FormatoArchivoExportacion.excel,
          totalRegistros: filasDatos.length,
        );

      case FormatoArchivoExportacion.pdf:
        return ArchivoExportadoGenerado(
          nombreArchivo: 'usuarios_admin_$marcaArchivo$sufijoPrivacidad.pdf',
          bytes: _generarDocumentoPdfTabla(
            tituloReporte: enIngles
                ? 'PsicoBloom — Users & Account Status Report'
                : 'PsicoBloom — Reporte de Usuarios y Estado de Cuentas',
            subtituloUsuario: enIngles
                ? 'Admin: $adminLimpio  |  Filter: $filtroAplicado${seudonimizado ? '  |  Pseudonymized' : ''}'
                : 'Admin: $adminLimpio  |  Filtro: $filtroAplicado${seudonimizado ? '  |  Seudonimizado' : ''}',
            resumenEstadistico: enIngles
                ? 'Total: ${ordenados.length}  |  Patients: $totalPacientes  |  Specialists: $totalProfesionales  |  Active: $totalActivos  |  Blocked: $totalBloqueados'
                : 'Total: ${ordenados.length}  |  Pacientes: $totalPacientes  |  Profesionales: $totalProfesionales  |  Activos: $totalActivos  |  Bloqueados: $totalBloqueados',
            fechaGeneracionTexto: _formatearMarcaTiempoEcuador(ahoraEc),
            encabezados: encabezadosPdf,
            filas: filasDatos,
            pesosColumnas: const <double>[18, 22, 11, 14, 10, 16, 9],
          ),
          formato: FormatoArchivoExportacion.pdf,
          totalRegistros: filasDatos.length,
        );
    }
  }

  static Uint8List _generarDocumentoPdfTabla({
    required String tituloReporte,
    required String subtituloUsuario,
    required String resumenEstadistico,
    required String fechaGeneracionTexto,
    required List<String> encabezados,
    required List<List<String>> filas,
    required List<double> pesosColumnas,
  }) {
    const double anchoPagina = 841.89; // A4 horizontal
    const double altoPagina = 595.28;
    const double margenX = 36.0;
    const double anchoTabla = anchoPagina - (margenX * 2);
    const double altoFilaDatos = 20.0;
    const int filasPorPagina = 19;

    final sumaPesos = pesosColumnas.fold<double>(0, (acc, p) => acc + p);
    final anchosColumnas = pesosColumnas
        .map((peso) => (peso / sumaPesos) * anchoTabla)
        .toList(growable: false);

    final paginasDatos = <List<List<String>>>[];
    if (filas.isEmpty) {
      paginasDatos.add(const <List<String>>[]);
    } else {
      for (var i = 0; i < filas.length; i += filasPorPagina) {
        final fin = (i + filasPorPagina < filas.length)
            ? i + filasPorPagina
            : filas.length;
        paginasDatos.add(filas.sublist(i, fin));
      }
    }

    final contenidosPorPagina = <Uint8List>[];
    for (var indicePag = 0; indicePag < paginasDatos.length; indicePag++) {
      final loteFilas = paginasDatos[indicePag];
      final comandos = StringBuffer();

      // Franja superior morada PsicoBloom (#6D4BC3 -> 0.427, 0.294, 0.765)
      comandos.writeln('0.427 0.294 0.765 rg');
      comandos.writeln(
        '${_numPdf(margenX)} ${_numPdf(altoPagina - 82)} ${_numPdf(anchoTabla)} 50 re f',
      );

      // Titulo blanco sobre franja
      comandos.writeln('1 1 1 rg');
      _escribirTextoPdf(
        comandos,
        fuente: 'F2',
        tamano: 15,
        x: margenX + 14,
        y: altoPagina - 53,
        texto: tituloReporte,
      );
      _escribirTextoPdf(
        comandos,
        fuente: 'F1',
        tamano: 9.5,
        x: margenX + 14,
        y: altoPagina - 71,
        texto: '$subtituloUsuario   |   Generado: $fechaGeneracionTexto',
      );

      // Banda resumen estadistico (#EDE6FA -> 0.929, 0.902, 0.980)
      comandos.writeln('0.929 0.902 0.980 rg');
      comandos.writeln(
        '${_numPdf(margenX)} ${_numPdf(altoPagina - 110)} ${_numPdf(anchoTabla)} 22 re f',
      );
      comandos.writeln('0.298 0.196 0.561 rg');
      _escribirTextoPdf(
        comandos,
        fuente: 'F2',
        tamano: 9.2,
        x: margenX + 12,
        y: altoPagina - 102,
        texto: resumenEstadistico,
      );

      // Encabezado de tabla (#4C328F -> 0.298, 0.196, 0.561)
      var cursorY = altoPagina - 140;
      comandos.writeln('0.298 0.196 0.561 rg');
      comandos.writeln(
        '${_numPdf(margenX)} ${_numPdf(cursorY)} ${_numPdf(anchoTabla)} 22 re f',
      );
      comandos.writeln('1 1 1 rg');

      var cursorX = margenX;
      for (var c = 0; c < encabezados.length; c++) {
        final maxCaracteres = (anchosColumnas[c] / 5.3).floor().clamp(4, 60);
        _escribirTextoPdf(
          comandos,
          fuente: 'F2',
          tamano: 8.8,
          x: cursorX + 5,
          y: cursorY + 7,
          texto: _recortarTexto(encabezados[c], maxCaracteres),
        );
        cursorX += anchosColumnas[c];
      }

      if (loteFilas.isEmpty) {
        cursorY -= 36;
        comandos.writeln('0.980 0.973 0.992 rg');
        comandos.writeln(
          '${_numPdf(margenX)} ${_numPdf(cursorY)} ${_numPdf(anchoTabla)} 32 re f',
        );
        comandos.writeln('0.396 0.365 0.439 rg');
        _escribirTextoPdf(
          comandos,
          fuente: 'F1',
          tamano: 10,
          x: margenX + 14,
          y: cursorY + 12,
          texto: 'No existen registros activos para mostrar en este momento.',
        );
      } else {
        for (var r = 0; r < loteFilas.length; r++) {
          cursorY -= altoFilaDatos;
          if (r.isOdd) {
            comandos.writeln('0.969 0.957 0.992 rg');
            comandos.writeln(
              '${_numPdf(margenX)} ${_numPdf(cursorY)} ${_numPdf(anchoTabla)} ${_numPdf(altoFilaDatos)} re f',
            );
          }
          // Linea divisoria inferior suave
          comandos.writeln('0.847 0.816 0.898 RG 0.5 w');
          comandos.writeln(
            '${_numPdf(margenX)} ${_numPdf(cursorY)} m ${_numPdf(margenX + anchoTabla)} ${_numPdf(cursorY)} l S',
          );

          comandos.writeln('0.176 0.145 0.227 rg');
          var xCelda = margenX;
          final fila = loteFilas[r];
          for (var c = 0; c < fila.length && c < anchosColumnas.length; c++) {
            final maxCaracteres = (anchosColumnas[c] / 4.8).floor().clamp(
              4,
              64,
            );
            _escribirTextoPdf(
              comandos,
              fuente: 'F1',
              tamano: 8.4,
              x: xCelda + 5,
              y: cursorY + 6,
              texto: _recortarTexto(fila[c], maxCaracteres),
            );
            xCelda += anchosColumnas[c];
          }
        }
      }

      // Pie de pagina con lema institucional y numeracion
      comandos.writeln('0.396 0.365 0.439 rg');
      _escribirTextoPdf(
        comandos,
        fuente: 'F1',
        tamano: 8.2,
        x: margenX,
        y: 22,
        texto: 'PsicoBloom • Tu camino hacia el bienestar comienza con una conexión.',
      );
      _escribirTextoPdf(
        comandos,
        fuente: 'F2',
        tamano: 8.5,
        x: anchoPagina - margenX - 75,
        y: 22,
        texto: 'Página ${indicePag + 1} de ${paginasDatos.length}',
      );

      contenidosPorPagina.add(latin1.encode(comandos.toString()));
    }

    // Ensamblado de objetos PDF 1.4:
    // 1: Catalog, 2: Pages, 3: Font F1 (Helvetica), 4: Font F2 (Helvetica-Bold),
    // y por cada pagina i: objeto Page + objeto Stream de contenido.
    final totalPaginas = contenidosPorPagina.length;
    final idPrimerObjetoPagina = 5;
    final totalObjetos = 4 + (totalPaginas * 2);
    final desplazamientos = List<int>.filled(totalObjetos + 1, 0);
    final constructorBytes = BytesBuilder(copy: false);

    void escribirAscii(String texto) {
      constructorBytes.add(latin1.encode(texto));
    }

    escribirAscii('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n');

    // Obj 1: Catalog
    desplazamientos[1] = constructorBytes.length;
    escribirAscii('1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');

    // Obj 2: Pages
    final kidsRefs = List<String>.generate(
      totalPaginas,
      (i) => '${idPrimerObjetoPagina + (i * 2)} 0 R',
    ).join(' ');
    desplazamientos[2] = constructorBytes.length;
    escribirAscii(
      '2 0 obj\n<< /Type /Pages /Kids [ $kidsRefs ] /Count $totalPaginas >>\nendobj\n',
    );

    // Obj 3: Helvetica con WinAnsiEncoding
    desplazamientos[3] = constructorBytes.length;
    escribirAscii(
      '3 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>\nendobj\n',
    );

    // Obj 4: Helvetica-Bold con WinAnsiEncoding
    desplazamientos[4] = constructorBytes.length;
    escribirAscii(
      '4 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>\nendobj\n',
    );

    for (var i = 0; i < totalPaginas; i++) {
      final idPagina = idPrimerObjetoPagina + (i * 2);
      final idContenido = idPagina + 1;
      final streamBytes = contenidosPorPagina[i];

      desplazamientos[idPagina] = constructorBytes.length;
      escribirAscii(
        '$idPagina 0 obj\n'
        '<< /Type /Page /Parent 2 0 R '
        '/MediaBox [ 0 0 ${_numPdf(anchoPagina)} ${_numPdf(altoPagina)} ] '
        '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> '
        '/Contents $idContenido 0 R >>\n'
        'endobj\n',
      );

      desplazamientos[idContenido] = constructorBytes.length;
      escribirAscii(
        '$idContenido 0 obj\n<< /Length ${streamBytes.length} >>\nstream\n',
      );
      constructorBytes.add(streamBytes);
      escribirAscii('\nendstream\nendobj\n');
    }

    final posicionXref = constructorBytes.length;
    escribirAscii('xref\n0 ${totalObjetos + 1}\n');
    escribirAscii('0000000000 65535 f \n');
    for (var id = 1; id <= totalObjetos; id++) {
      escribirAscii(
        '${desplazamientos[id].toString().padLeft(10, '0')} 00000 n \n',
      );
    }
    escribirAscii(
      'trailer\n<< /Size ${totalObjetos + 1} /Root 1 0 R >>\nstartxref\n$posicionXref\n%%EOF\n',
    );

    return constructorBytes.toBytes();
  }

  static void _escribirTextoPdf(
    StringBuffer buffer, {
    required String fuente,
    required double tamano,
    required double x,
    required double y,
    required String texto,
  }) {
    final codificado = _codificarLiteralWinAnsiPdf(texto);
    buffer.writeln(
      'BT /$fuente ${_numPdf(tamano)} Tf ${_numPdf(x)} ${_numPdf(y)} Td ($codificado) Tj ET',
    );
  }

  static String _codificarLiteralWinAnsiPdf(String texto) {
    final salida = StringBuffer();
    for (final runa in texto.runes) {
      int byteWinAnsi;
      if (runa >= 32 && runa <= 126) {
        byteWinAnsi = runa;
      } else if (runa == 0x2013 || runa == 0x2014) {
        // Guion corto / largo en WinAnsi
        byteWinAnsi = runa == 0x2013 ? 0x96 : 0x97;
      } else if (runa == 0x2022) {
        // Vineta • en WinAnsi
        byteWinAnsi = 0x95;
      } else if (runa == 0x2026) {
        // Puntos suspensivos …
        byteWinAnsi = 0x85;
      } else if (runa >= 0xA0 && runa <= 0xFF) {
        // Todos los caracteres latinos y tildes del español (áéíóúñÁÉÍÓÚÑü¡¿)
        byteWinAnsi = runa;
      } else {
        byteWinAnsi = 0x20;
      }

      if (byteWinAnsi == 0x28 || byteWinAnsi == 0x29 || byteWinAnsi == 0x5C) {
        salida.write('\\${String.fromCharCode(byteWinAnsi)}');
      } else if (byteWinAnsi > 126) {
        final octal = byteWinAnsi.toRadixString(8).padLeft(3, '0');
        salida.write('\\$octal');
      } else {
        salida.writeCharCode(byteWinAnsi);
      }
    }
    return salida.toString();
  }

  static String _recortarTexto(String texto, int maximoCaracteres) {
    final limpio = texto.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (limpio.length <= maximoCaracteres) return limpio;
    if (maximoCaracteres <= 2) return limpio.substring(0, maximoCaracteres);
    return '${limpio.substring(0, maximoCaracteres - 1)}…';
  }

  static String _numPdf(double valor) => valor.toStringAsFixed(2);
}

class _HojaExcelDefinicion {
  const _HojaExcelDefinicion({
    required this.nombreHoja,
    required this.encabezados,
    required this.filas,
    this.anchosColumnas = const <double>[],
  });

  final String nombreHoja;
  final List<String> encabezados;
  final List<List<String>> filas;
  final List<double> anchosColumnas;
}
