import 'package:flutter/material.dart';

import 'package:boom/nucleo/servicios/servicio_exportacion_agenda_citas.dart';
import 'package:boom/nucleo/servicios/servicio_importacion_horarios.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Resultado seleccionado por el administrador al exportar un reporte.
class SeleccionExportacionAdmin {
  const SeleccionExportacionAdmin({
    required this.formato,
    required this.seudonimizado,
  });

  final FormatoArchivoExportacion formato;
  final bool seudonimizado;
}

/// Componentes modales reutilizables para seleccionar formatos de descarga
/// (CSV, Excel, PDF), obtener plantillas y presentar el reporte de carga masiva.
class DialogosArchivosAgendaBloom {
  const DialogosArchivosAgendaBloom._();

  /// Muestra una hoja inferior especifica para exportaciones administrativas
  /// con formatos CSV/Excel/PDF, opcion seudonimizada y aviso LOPDP/HIPAA.
  static Future<SeleccionExportacionAdmin?> mostrarSelectorExportacionAdmin({
    required BuildContext context,
    required String titulo,
    required String subtitulo,
    required int totalRegistros,
    String prefijoClaveOpcion = 'opcionFormatoExportacionAdmin',
  }) {
    var seudonimizado = false;
    return showModalBottomSheet<SeleccionExportacionAdmin>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.paleta.colorSuperficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (contextoModal) {
        return StatefulBuilder(
          builder: (contextoEstado, actualizarModal) {
            final paleta = contextoEstado.paleta;
            return SingleChildScrollView(
              key: const Key('modalSelectorExportacionAdmin'),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: paleta.colorBorde,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: paleta.colorLavanda,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          Icons.download_rounded,
                          color: paleta.colorPrincipal,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              titulo,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: paleta.colorTexto,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitulo,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: paleta.colorTextoSecundario,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: contextoEstado.tr('Cerrar', 'Close'),
                        onPressed: () => Navigator.of(contextoEstado).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: paleta.colorFondo,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: paleta.colorBorde),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.sync_rounded,
                          size: 16,
                          color: paleta.colorExito,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            totalRegistros == 1
                                ? contextoEstado.tr(
                                    'Reporte completo · 1 registro listo para descargar',
                                    'Full report · 1 record ready to download',
                                  )
                                : contextoEstado.tr(
                                    'Reporte completo · $totalRegistros registros listos para descargar',
                                    'Full report · $totalRegistros records ready to download',
                                  ),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: paleta.colorTexto,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Material(
                    color: paleta.colorLavanda.withValues(alpha: 0.35),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: paleta.colorPrincipal.withValues(alpha: 0.22),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SwitchListTile.adaptive(
                      key: const Key('switchSeudonimizarExportAdmin'),
                      dense: true,
                      value: seudonimizado,
                      onChanged: (valor) {
                        actualizarModal(() => seudonimizado = valor);
                      },
                      title: Text(
                        contextoEstado.tr(
                          'Modo seudonimizado (iniciales)',
                          'Pseudonymized mode (initials)',
                        ),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: paleta.colorTexto,
                        ),
                      ),
                      subtitle: Text(
                        contextoEstado.tr(
                          'Oculta nombres completos y correos para reportes estadísticos (LOPDP / HIPAA).',
                          'Masks full names and emails for statistical reports (HIPAA / LOPDP).',
                        ),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: paleta.colorTextoSecundario,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _TarjetaOpcionFormato(
                    clave: Key('${prefijoClaveOpcion}_excel'),
                    icono: Icons.table_view_rounded,
                    colorIcono: paleta.colorExito,
                    colorFondoIcono: paleta.colorFondoExito,
                    titulo: 'Excel (.xlsx)',
                    descripcion: contextoEstado.tr(
                      'Libro con hoja de datos y hoja de resumen ejecutivo.',
                      'Workbook with data sheet and executive summary sheet.',
                    ),
                    alSeleccionar: () => Navigator.of(contextoEstado).pop(
                      SeleccionExportacionAdmin(
                        formato: FormatoArchivoExportacion.excel,
                        seudonimizado: seudonimizado,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _TarjetaOpcionFormato(
                    clave: Key('${prefijoClaveOpcion}_csv'),
                    icono: Icons.description_outlined,
                    colorIcono: paleta.colorInformacion,
                    colorFondoIcono: paleta.colorFondoInformacion,
                    titulo: 'CSV (.csv)',
                    descripcion: contextoEstado.tr(
                      'Archivo tabular UTF-8 compatible con Excel y analítica.',
                      'UTF-8 tabular file compatible with Excel and analytics.',
                    ),
                    alSeleccionar: () => Navigator.of(contextoEstado).pop(
                      SeleccionExportacionAdmin(
                        formato: FormatoArchivoExportacion.csv,
                        seudonimizado: seudonimizado,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _TarjetaOpcionFormato(
                    clave: Key('${prefijoClaveOpcion}_pdf'),
                    icono: Icons.picture_as_pdf_outlined,
                    colorIcono: paleta.colorPrincipalOscuro,
                    colorFondoIcono: paleta.colorLavanda,
                    titulo: contextoEstado.tr(
                      'Documento PDF (.pdf)',
                      'PDF Document (.pdf)',
                    ),
                    descripcion: contextoEstado.tr(
                      'Reporte imprimible con totales, fecha y marca confidencial.',
                      'Printable report with totals, timestamp, and confidentiality footer.',
                    ),
                    alSeleccionar: () => Navigator.of(contextoEstado).pop(
                      SeleccionExportacionAdmin(
                        formato: FormatoArchivoExportacion.pdf,
                        seudonimizado: seudonimizado,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 15,
                        color: paleta.colorTextoSecundario,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          contextoEstado.tr(
                            'Uso administrativo exclusivo: resguarda el archivo descargado; no incluye notas clínicas.',
                            'Administrative use only: safeguard the downloaded file; no clinical notes included.',
                          ),
                          style: TextStyle(
                            fontSize: 11.2,
                            color: paleta.colorTextoSecundario,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Muestra una hoja inferior accesible para elegir formato CSV, Excel o PDF.
  static Future<FormatoArchivoExportacion?> mostrarSelectorFormatoExportacion({
    required BuildContext context,
    required String titulo,
    required String subtitulo,
    required int totalRegistros,
    String prefijoClaveOpcion = 'opcionFormatoExportacion',
  }) {
    return showModalBottomSheet<FormatoArchivoExportacion>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.paleta.colorSuperficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (contextoModal) {
        return Padding(
          key: const Key('modalSelectorFormatoExportacion'),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.paleta.colorBorde,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: context.paleta.colorLavanda,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.download_rounded,
                      color: context.paleta.colorPrincipal,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          titulo,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: context.paleta.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitulo,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: context.paleta.colorTextoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: contextoModal.tr('Cerrar', 'Close'),
                    onPressed: () => Navigator.of(contextoModal).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: context.paleta.colorFondo,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.paleta.colorBorde),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.sync_rounded,
                      size: 16,
                      color: context.paleta.colorExito,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        totalRegistros == 1
                            ? contextoModal.tr(
                                'Sincronizado en tiempo real · 1 registro listo para exportar',
                                'Synced in real time · 1 record ready to export',
                              )
                            : contextoModal.tr(
                                'Sincronizado en tiempo real · $totalRegistros registros listos para exportar',
                                'Synced in real time · $totalRegistros records ready to export',
                              ),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: context.paleta.colorTexto,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _TarjetaOpcionFormato(
                clave: Key('${prefijoClaveOpcion}_excel'),
                icono: Icons.table_view_rounded,
                colorIcono: context.paleta.colorExito,
                colorFondoIcono: context.paleta.colorFondoExito,
                titulo: 'Excel (.xlsx)',
                descripcion: contextoModal.tr(
                  'Hoja de cálculo estructurada con columnas ajustadas.',
                  'Structured spreadsheet with formatted columns.',
                ),
                alSeleccionar: () =>
                    Navigator.of(contextoModal)
                        .pop(FormatoArchivoExportacion.excel),
              ),
              const SizedBox(height: 8),
              _TarjetaOpcionFormato(
                clave: Key('${prefijoClaveOpcion}_csv'),
                icono: Icons.description_outlined,
                colorIcono: context.paleta.colorInformacion,
                colorFondoIcono: context.paleta.colorFondoInformacion,
                titulo: 'CSV (.csv)',
                descripcion: contextoModal.tr(
                  'Valores separados por comas compatibles con cualquier sistema.',
                  'Comma-separated values compatible with any tool.',
                ),
                alSeleccionar: () =>
                    Navigator.of(contextoModal)
                        .pop(FormatoArchivoExportacion.csv),
              ),
              const SizedBox(height: 8),
              _TarjetaOpcionFormato(
                clave: Key('${prefijoClaveOpcion}_pdf'),
                icono: Icons.picture_as_pdf_outlined,
                colorIcono: context.paleta.colorPrincipalOscuro,
                colorFondoIcono: context.paleta.colorLavanda,
                titulo: contextoModal.tr(
                  'Documento PDF (.pdf)',
                  'PDF Document (.pdf)',
                ),
                descripcion: contextoModal.tr(
                  'Reporte imprimible listo para compartir o archivar.',
                  'Printable report ready to share or archive.',
                ),
                alSeleccionar: () =>
                    Navigator.of(contextoModal)
                        .pop(FormatoArchivoExportacion.pdf),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Muestra una hoja inferior para descargar la plantilla oficial en CSV o Excel.
  static Future<FormatoArchivoExportacion?> mostrarSelectorFormatoPlantilla({
    required BuildContext context,
  }) {
    return showModalBottomSheet<FormatoArchivoExportacion>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.paleta.colorSuperficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (contextoModal) {
        return Padding(
          key: const Key('modalSelectorPlantillaHorarios'),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.paleta.colorBorde,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: context.paleta.colorMenta,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.file_present_outlined,
                      color: context.paleta.colorSecundario,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          contextoModal.tr(
                            'Descargar plantilla de horarios',
                            'Download schedule template',
                          ),
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: context.paleta.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          contextoModal.tr(
                            'Incluye las columnas exactas y ejemplos listos para completar.',
                            'Includes exact columns and ready-to-fill examples.',
                          ),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: context.paleta.colorTextoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: contextoModal.tr('Cerrar', 'Close'),
                    onPressed: () => Navigator.of(contextoModal).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _TarjetaOpcionFormato(
                clave: const Key('opcionPlantilla_csv'),
                icono: Icons.description_outlined,
                colorIcono: context.paleta.colorInformacion,
                colorFondoIcono: context.paleta.colorFondoInformacion,
                titulo: contextoModal.tr(
                  'Plantilla CSV (.csv)',
                  'CSV Template (.csv)',
                ),
                descripcion: contextoModal.tr(
                  'Formato ligero de texto con columnas: fecha, hora_inicio, hora_fin, duracion_minutos, descanso_minutos.',
                  'Lightweight text format with columns: fecha, hora_inicio, hora_fin, duracion_minutos, descanso_minutos.',
                ),
                alSeleccionar: () =>
                    Navigator.of(contextoModal)
                        .pop(FormatoArchivoExportacion.csv),
              ),
              const SizedBox(height: 8),
              _TarjetaOpcionFormato(
                clave: const Key('opcionPlantilla_excel'),
                icono: Icons.table_view_rounded,
                colorIcono: context.paleta.colorExito,
                colorFondoIcono: context.paleta.colorFondoExito,
                titulo: contextoModal.tr(
                  'Plantilla Excel (.xlsx)',
                  'Excel Template (.xlsx)',
                ),
                descripcion: contextoModal.tr(
                  'Libro de Excel con hoja de horarios e instrucciones paso a paso.',
                  'Excel workbook with schedule sheet and step-by-step instructions.',
                ),
                alSeleccionar: () =>
                    Navigator.of(contextoModal)
                        .pop(FormatoArchivoExportacion.excel),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Muestra un dialogo detallado con el resultado de la carga masiva multi-archivo.
  static Future<void> mostrarResumenImportacion({
    required BuildContext context,
    required ResultadoImportacionHorarios resultado,
    VoidCallback? alIrAAgenda,
  }) {
    final tuvoExito = resultado.tieneHorariosCreados;
    return showDialog<void>(
      context: context,
      builder: (contextoDialogo) {
        return AlertDialog(
          key: const Key('dialogoResumenImportacionHorarios'),
          backgroundColor: context.paleta.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Row(
            children: <Widget>[
              Icon(
                tuvoExito
                    ? Icons.check_circle_outline_rounded
                    : Icons.info_outline_rounded,
                color: tuvoExito
                    ? context.paleta.colorExito
                    : context.paleta.colorAdvertencia,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tuvoExito
                      ? 'Horarios integrados al calendario'
                      : 'Revisión de archivos importados',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460, maxHeight: 360),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    resultado.mensajeResumen,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: context.paleta.colorTexto,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: context.paleta.colorFondo,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.paleta.colorBorde),
                    ),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      children: <Widget>[
                        Text(
                          'Archivos: ${resultado.archivosProcesados}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: context.paleta.colorPrincipalOscuro,
                          ),
                        ),
                        Text(
                          'Creados: ${resultado.horariosCreados}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: context.paleta.colorExito,
                          ),
                        ),
                        Text(
                          'Omitidos: ${resultado.horariosOmitidos}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: context.paleta.colorAdvertencia,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (resultado.tieneIncidencias) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(
                      'Observaciones detectadas:',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...resultado.incidencias.take(12).map((incidencia) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Text(
                          '• ${incidencia.descripcionCompleta}',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.paleta.colorTextoSecundario,
                            height: 1.3,
                          ),
                        ),
                      );
                    }),
                    if (resultado.incidencias.length > 12)
                      Text(
                        '… y ${resultado.incidencias.length - 12} observación(es) adicional(es).',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontStyle: FontStyle.italic,
                          color: context.paleta.colorTextoSecundario,
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              key: const Key('botonCerrarResumenImportacion'),
              onPressed: () => Navigator.of(contextoDialogo).pop(),
              child: Text(contextoDialogo.tr('Cerrar', 'Close')),
            ),
            if (alIrAAgenda != null && tuvoExito)
              ElevatedButton.icon(
                key: const Key('botonVerCalendarioTrasImportacion'),
                style: ElevatedButton.styleFrom(minimumSize: const Size(0, 40)),
                onPressed: () {
                  Navigator.of(contextoDialogo).pop();
                  alIrAAgenda();
                },
                icon: const Icon(Icons.calendar_month_rounded, size: 18),
                label: Text(
                  contextoDialogo.tr('Ver en calendario', 'View in calendar'),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _TarjetaOpcionFormato extends StatelessWidget {
  const _TarjetaOpcionFormato({
    required this.clave,
    required this.icono,
    required this.colorIcono,
    required this.colorFondoIcono,
    required this.titulo,
    required this.descripcion,
    required this.alSeleccionar,
  });

  final Key clave;
  final IconData icono;
  final Color colorIcono;
  final Color colorFondoIcono;
  final String titulo;
  final String descripcion;
  final VoidCallback alSeleccionar;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.paleta.colorFondo,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: clave,
        borderRadius: BorderRadius.circular(14),
        onTap: alSeleccionar,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: context.paleta.colorBorde),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colorFondoIcono,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icono, color: colorIcono, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      titulo,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      descripcion,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.paleta.colorTextoSecundario,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                color: context.paleta.colorPrincipal,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
