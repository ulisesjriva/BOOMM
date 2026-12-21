import 'package:flutter/widgets.dart';

import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';

/// Tipos de preguntas admitidas en el cuestionario de orientacion.
enum TipoPreguntaOrientacion { siNo, seleccionMultiple }

/// Representa una pregunta individual dentro del cuestionario de salud mental.
class PreguntaOrientacion {
  final String id;
  final String texto;
  final TipoPreguntaOrientacion tipo;
  final String? contexto;
  final String? textoExplicativo;
  final List<String> opciones;
  final String? idCondicional;
  final dynamic valorCondicional;
  final bool esSensible;

  const PreguntaOrientacion({
    required this.id,
    required this.texto,
    this.tipo = TipoPreguntaOrientacion.siNo,
    this.contexto,
    this.textoExplicativo,
    this.opciones = const <String>['Sí', 'No'],
    this.idCondicional,
    this.valorCondicional,
    this.esSensible = false,
  });

  /// Indica si la pregunta debe ser visible segun las respuestas acumuladas en memoria.
  bool estaVisible(Map<String, dynamic> respuestas) {
    if (idCondicional == null) return true;
    return respuestas[idCondicional] == valorCondicional;
  }
}

/// Define cada una de las 10 etapas del cuestionario de orientacion de PsicoBloom.
enum EtapaCuestionario {
  introduccion(1, 'Introducción y Consentimiento', 'Introduction & Consent'),
  estadoDeAnimo(2, 'Estado de ánimo', 'Mood'),
  ansiedad(3, 'Ansiedad', 'Anxiety'),
  experienciasTraumaticas(
    4,
    'Experiencias traumáticas',
    'Traumatic experiences',
  ),
  atencion(5, 'Atención', 'Attention'),
  inquietudesComida(6, 'Inquietudes sobre la comida', 'Eating concerns'),
  cambiosPercepcion(7, 'Cambios de percepción', 'Perception changes'),
  alcoholSustancias(
    8,
    'Alcohol y otras sustancias',
    'Alcohol & other substances',
  ),
  otrasAdicciones(9, 'Otras adicciones', 'Other addictions'),
  resultado(10, 'Orientación y Recomendación', 'Guidance & Recommendation');

  final int numero;
  final String titulo;
  final String tituloEn;
  const EtapaCuestionario(this.numero, this.titulo, this.tituloEn);

  /// Devuelve el titulo en el idioma activo del usuario.
  String tituloLocalizado(BuildContext context) => context.tr(titulo, tituloEn);
}

/// Origen confirmado del resultado de orientacion.
enum OrigenResultadoOrientacion { iaConfirmada, reglasLocales }

/// Resultado de la evaluacion generado por el analisis de orientacion.
/// No incluye nombres ficticios de profesionales ni afirmaciones de afinidad
/// sin respaldo en el directorio real.
class ResultadoOrientacion {
  final String especialidadRecomendada;
  final String? especialidadBusquedaEs;
  final String descripcion;
  final List<String> categoriasDetectadas;
  final List<String> centrosRecomendadosRiobamba;
  final bool requiereAtencionPrioritaria;
  final OrigenResultadoOrientacion origen;

  const ResultadoOrientacion({
    required this.especialidadRecomendada,
    this.especialidadBusquedaEs,
    required this.descripcion,
    required this.categoriasDetectadas,
    required this.centrosRecomendadosRiobamba,
    this.requiereAtencionPrioritaria = false,
    this.origen = OrigenResultadoOrientacion.reglasLocales,
  });

  /// Indica si el servidor confirmo explicitamente que la respuesta provino de IA.
  bool get esOrientacionIa => origen == OrigenResultadoOrientacion.iaConfirmada;

  /// Etiqueta visible que diferencia claramente IA confirmada frente a reglas locales.
  String get etiquetaOrigen => esOrientacionIa
      ? 'Orientación con IA'
      : 'Orientación local basada en reglas';

  /// Etiqueta de origen localizada segun el idioma activo del usuario.
  String etiquetaOrigenLocalizada(BuildContext context) => esOrientacionIa
      ? context.tr('Orientación con IA', 'AI-assisted guidance')
      : context.tr(
          'Orientación local basada en reglas',
          'Local rule-based guidance',
        );
}
