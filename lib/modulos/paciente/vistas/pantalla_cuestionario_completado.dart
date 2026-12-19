import 'package:flutter/material.dart';

import 'package:boom/repositorios/repositorio_profesionales.dart';

import '../../../nucleo/componentes/fondo_decorativo_bloom.dart';
import '../../../nucleo/idioma/traducciones_psicobloom.dart';
import '../../../nucleo/tema/tema_psicobloom.dart';
import '../controladores/gestor_resultado_orientacion.dart';
import 'pantalla_cuestionario_orientacion.dart';
import 'pantalla_resultado_orientacion.dart';

/// Pantalla informativa que se muestra cuando el usuario ya ha completado
/// el cuestionario de orientacion en su sesion actual, permitiendole
/// consultar sus recomendaciones o repetir la encuesta si lo desea.
class PantallaCuestionarioCompletado extends StatelessWidget {
  final RepositorioProfesionales? repositorio;

  const PantallaCuestionarioCompletado({super.key, this.repositorio});

  Future<void> _confirmarYRepetir(BuildContext context) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.paleta.colorSuperficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          context.tr(
            '¿Deseas repetir el cuestionario?',
            'Retake the questionnaire?',
          ),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: context.paleta.colorTexto,
          ),
        ),
        content: Text(
          context.tr(
            'Al iniciar un nuevo cuestionario, se descartarán los resultados temporales actuales y comenzarás una nueva orientación desde el inicio.\n\n'
                'Tus respuestas no se guardan en tablas de historial clínico de PsicoBloom; si el servicio en línea está activo pueden procesarse en el servidor y mediante un proveedor externo de IA.',
            'Starting a new questionnaire will discard your current temporary results and begin a new guidance session from scratch.\n\n'
                'Your answers are not stored in clinical record tables in PsicoBloom; if the online service is active they may be processed on the server and through an external AI provider.',
          ),
          style: TextStyle(color: context.paleta.colorTexto, height: 1.35),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.tr('Cancelar', 'Cancel')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.paleta.colorPrincipal,
              foregroundColor: Colors.white,
            ),
            child: Text(context.tr('Sí, repetir', 'Yes, retake')),
          ),
        ],
      ),
    );

    if (confirmar == true && context.mounted) {
      GestorResultadoOrientacion.instancia.limpiar();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (context) =>
              PantallaCuestionarioOrientacion(repositorio: repositorio),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final resultado = GestorResultadoOrientacion.instancia.resultadoActual;

    return Scaffold(
      backgroundColor: context.paleta.colorFondo,
      appBar: AppBar(
        title: Text(
          context.tr('Orientación psicológica', 'Psychological guidance'),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: context.tr('Atrás', 'Back'),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 24.0,
              vertical: 20.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),

                // Icono central e indicador de estado completado
                Center(
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: context.paleta.colorLavanda,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: context.paleta.colorPrincipal.withValues(
                          alpha: 0.3,
                        ),
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      Icons.task_alt_rounded,
                      size: 46,
                      color: context.paleta.colorPrincipal,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                Text(
                  context.tr(
                    'Cuestionario completado',
                    'Questionnaire completed',
                  ),
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorTexto,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),

                Text(
                  context.tr(
                    'Ya has completado tu cuestionario de orientación psicológica en esta sesión. Tus recomendaciones están listas para que las consultes.',
                    'You have already completed your guidance questionnaire in this session. Your recommendations are ready to view.',
                  ),
                  style: TextStyle(
                    fontSize: 14.5,
                    color: context.paleta.colorTextoSecundario,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),

                // Tarjeta resumen del resultado en memoria
                if (resultado != null) ...[
                  Container(
                    padding: const EdgeInsets.all(20.0),
                    decoration: BoxDecoration(
                      color: context.paleta.colorSuperficie,
                      borderRadius: BorderRadius.circular(18.0),
                      border: Border.all(
                        color: context.paleta.colorBorde,
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: context.paleta.colorTexto.withValues(
                            alpha: 0.04,
                          ),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: context.paleta.colorMenta,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.psychology_outlined,
                                color: context.paleta.colorSecundario,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                context.tr(
                                  'Orientación actual disponible',
                                  'Current guidance available',
                                ),
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.bold,
                                  color: context.paleta.colorTexto,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          context.tr(
                            'Especialidad sugerida para tu caso:',
                            'Suggested specialty for your needs:',
                          ),
                          style: TextStyle(
                            fontSize: 13,
                            color: context.paleta.colorTextoSecundario,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          resultado.especialidadRecomendada,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: context.paleta.colorPrincipalOscuro,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          resultado.etiquetaOrigen,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: context.paleta.colorInformacion,
                          ),
                        ),
                        if (resultado.categoriasDetectadas.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 6.0,
                            runSpacing: 6.0,
                            children: resultado.categoriasDetectadas
                                .map(
                                  (categoria) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10.0,
                                      vertical: 4.0,
                                    ),
                                    decoration: BoxDecoration(
                                      color: context.paleta.colorLavanda,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      categoria,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            context.paleta.colorPrincipalOscuro,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                ],

                // Boton principal: Ver recomendaciones
                ElevatedButton(
                  onPressed: () {
                    if (resultado != null) {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (context) => PantallaResultadoOrientacion(
                            resultado: resultado,
                            repositorio: repositorio,
                          ),
                        ),
                      );
                    }
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.visibility_outlined, size: 20),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          context.tr(
                            'Ver recomendaciones detalladas',
                            'View detailed recommendations',
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Boton secundario: Repetir cuestionario
                OutlinedButton(
                  onPressed: () => _confirmarYRepetir(context),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.refresh_rounded, size: 20),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          context.tr(
                            'Volver a realizar el cuestionario',
                            'Retake the questionnaire',
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Enlace para volver al inicio
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(context.tr('Volver al inicio', 'Back to home')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
