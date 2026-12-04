import 'package:flutter/material.dart';

import 'package:boom/nucleo/servicios/servicio_exportacion_agenda_citas.dart';
import 'package:boom/nucleo/servicios/servicio_importacion_horarios.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Componentes modales reutilizables para seleccionar formatos de descarga
/// (CSV, Excel, PDF), obtener plantillas y presentar el reporte de carga masiva.
class DialogosArchivosAgendaBloom {
  const DialogosArchivosAgendaBloom._();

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
      backgroundColor: TemaPsicobloom.colorSuperficie,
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
                    color: TemaPsicobloom.colorBorde,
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
                      color: TemaPsicobloom.colorLavanda,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.download_rounded,
                      color: TemaPsicobloom.colorPrincipal,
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
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: TemaPsicobloom.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitulo,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: TemaPsicobloom.colorTextoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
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
                  color: TemaPsicobloom.colorFondo,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: TemaPsicobloom.colorBorde),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.sync_rounded,
                      size: 16,
                      color: TemaPsicobloom.colorExito,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        totalRegistros == 1
                            ? 'Sincronizado en tiempo real · 1 registro listo para exportar'
                            : 'Sincronizado en tiempo real · $totalRegistros registros listos para exportar',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: TemaPsicobloom.colorTexto,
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
                colorIcono: TemaPsicobloom.colorExito,
                colorFondoIcono: TemaPsicobloom.colorFondoExito,
                titulo: 'Excel (.xlsx)',
                descripcion:
                    'Hoja de cálculo estructurada con columnas ajustadas.',
                alSeleccionar: () =>
                    Navigator.of(contextoModal)
                        .pop(FormatoArchivoExportacion.excel),
              ),
              const SizedBox(height: 8),
              _TarjetaOpcionFormato(
                clave: Key('${prefijoClaveOpcion}_csv'),
                icono: Icons.description_outlined,
                colorIcono: TemaPsicobloom.colorInformacion,
                colorFondoIcono: TemaPsicobloom.colorFondoInformacion,
                titulo: 'CSV (.csv)',
                descripcion: 'Valores separados por comas compatibles con cualquier sistema.',
                alSeleccionar: () =>
                    Navigator.of(contextoModal)
                        .pop(FormatoArchivoExportacion.csv),
              ),
              const SizedBox(height: 8),
              _TarjetaOpcionFormato(
                clave: Key('${prefijoClaveOpcion}_pdf'),
                icono: Icons.picture_as_pdf_outlined,
                colorIcono: TemaPsicobloom.colorPrincipalOscuro,
                colorFondoIcono: TemaPsicobloom.colorLavanda,
                titulo: 'Documento PDF (.pdf)',
                descripcion:
                    'Reporte imprimible listo para compartir o archivar.',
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
      backgroundColor: TemaPsicobloom.colorSuperficie,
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
                    color: TemaPsicobloom.colorBorde,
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
                      color: TemaPsicobloom.colorMenta,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.file_present_outlined,
                      color: TemaPsicobloom.colorSecundario,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Descargar plantilla de horarios',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: TemaPsicobloom.colorTexto,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Incluye las columnas exactas y ejemplos listos para completar.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: TemaPsicobloom.colorTextoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.of(contextoModal).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _TarjetaOpcionFormato(
                clave: const Key('opcionPlantilla_csv'),
                icono: Icons.description_outlined,
                colorIcono: TemaPsicobloom.colorInformacion,
                colorFondoIcono: TemaPsicobloom.colorFondoInformacion,
                titulo: 'Plantilla CSV (.csv)',
                descripcion: 'Formato ligero de texto con columnas: fecha, hora_inicio, hora_fin, duracion_minutos, descanso_minutos.',
                alSeleccionar: () =>
                    Navigator.of(contextoModal)
                        .pop(FormatoArchivoExportacion.csv),
              ),
              const SizedBox(height: 8),
              _TarjetaOpcionFormato(
                clave: const Key('opcionPlantilla_excel'),
                icono: Icons.table_view_rounded,
                colorIcono: TemaPsicobloom.colorExito,
                colorFondoIcono: TemaPsicobloom.colorFondoExito,
                titulo: 'Plantilla Excel (.xlsx)',
                descripcion: 'Libro de Excel con hoja de horarios e instrucciones paso a paso.',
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
          backgroundColor: TemaPsicobloom.colorSuperficie,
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
                    ? TemaPsicobloom.colorExito
                    : TemaPsicobloom.colorAdvertencia,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tuvoExito
                      ? 'Horarios integrados al calendario'
                      : 'Revisión de archivos importados',
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                    color: TemaPsicobloom.colorTexto,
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
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: TemaPsicobloom.colorTexto,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: TemaPsicobloom.colorFondo,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: TemaPsicobloom.colorBorde),
                    ),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      children: <Widget>[
                        Text(
                          'Archivos: ${resultado.archivosProcesados}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: TemaPsicobloom.colorPrincipalOscuro,
                          ),
                        ),
                        Text(
                          'Creados: ${resultado.horariosCreados}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: TemaPsicobloom.colorExito,
                          ),
                        ),
                        Text(
                          'Omitidos: ${resultado.horariosOmitidos}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: TemaPsicobloom.colorAdvertencia,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (resultado.tieneIncidencias) ...<Widget>[
                    const SizedBox(height: 12),
                    const Text(
                      'Observaciones detectadas:',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: TemaPsicobloom.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...resultado.incidencias.take(12).map((incidencia) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Text(
                          '• ${incidencia.descripcionCompleta}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: TemaPsicobloom.colorTextoSecundario,
                            height: 1.3,
                          ),
                        ),
                      );
                    }),
                    if (resultado.incidencias.length > 12)
                      Text(
                        '… y ${resultado.incidencias.length - 12} observación(es) adicional(es).',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontStyle: FontStyle.italic,
                          color: TemaPsicobloom.colorTextoSecundario,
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
              child: const Text('Cerrar'),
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
                label: const Text('Ver en calendario'),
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
      color: TemaPsicobloom.colorFondo,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: clave,
        borderRadius: BorderRadius.circular(14),
        onTap: alSeleccionar,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: TemaPsicobloom.colorBorde),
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
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: TemaPsicobloom.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      descripcion,
                      style: const TextStyle(
                        fontSize: 12,
                        color: TemaPsicobloom.colorTextoSecundario,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right_rounded,
                color: TemaPsicobloom.colorPrincipal,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
