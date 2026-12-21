import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../configuracion/configuracion_supabase.dart';
import '../../../modelos/profesional.dart';
import '../../../nucleo/idioma/controlador_idioma_psicobloom.dart';
import '../modelos/cuestionario_orientacion.dart';

/// Respuesta cruda devuelta por la invocacion remota de `orientacion-ia`.
class RespuestaFuncionOrientacion {
  final int status;
  final dynamic data;

  const RespuestaFuncionOrientacion({required this.status, this.data});
}

/// Firma inyectable para invocar la Edge Function en pruebas sin red real.
typedef InvocadorFuncionOrientacion =
    Future<RespuestaFuncionOrientacion> Function(
      String nombreFuncion, {
      required Map<String, dynamic> body,
    });

/// Servicio responsable de procesar las respuestas del cuestionario y generar
/// una guia de orientacion preliminar mediante `orientacion-ia` (cuando el
/// servidor confirma explicitamente origen IA) o mediante reglas locales.
///
/// No persiste respuestas en tablas de historial de PsicoBloom y nunca inventa
/// profesionales ficticios ni afirmaciones de afinidad no verificables.
class ServicioOrientacionIa {
  final InvocadorFuncionOrientacion? invocadorFuncion;
  final bool? supabaseDisponible;

  const ServicioOrientacionIa({this.invocadorFuncion, this.supabaseDisponible});

  void _registrarDiagnostico(String mensaje) {
    if (kDebugMode) {
      debugPrint('[ServicioOrientacionIa] $mensaje');
    }
  }

  bool get _puedeInvocarRemoto =>
      invocadorFuncion != null ||
      (supabaseDisponible ?? ConfiguracionSupabase.estaConfigurado);

  /// Procesa las respuestas acumuladas en memoria y retorna el resultado con
  /// su origen real (`iaConfirmada` o `reglasLocales`).
  Future<ResultadoOrientacion> analizarRespuestas(
    Map<String, dynamic> respuestas,
  ) async {
    if (!_puedeInvocarRemoto) {
      _registrarDiagnostico(
        'Servicio remoto no disponible; se utilizará orientación local basada en reglas.',
      );
      return _analizarLocalmente(respuestas);
    }

    try {
      final respuesta = await _invocarOrientacionRemota(respuestas);

      if (respuesta.status == 200 && respuesta.data is Map) {
        final datos = Map<String, dynamic>.from(respuesta.data as Map);
        final origenConfirmado = _determinarOrigenConfirmado(datos);

        _registrarDiagnostico(
          origenConfirmado == OrigenResultadoOrientacion.iaConfirmada
              ? 'orientacion-ia respondió HTTP 200 con origen IA confirmado.'
              : 'orientacion-ia respondió HTTP 200 sin confirmación de IA (contingencia/reglas locales).',
        );

        final en = ControladorIdiomaPsicobloom.instancia.esIngles;
        final especialidad = _textoValido(
          datos['especialidad_recomendada'],
          respaldo: en
              ? 'General Psychology & Well-being'
              : 'Psicología General y Bienestar',
        );
        final especialidadBusquedaEsRaw =
            (datos['especialidad_busqueda_es'] as String?)?.trim();
        final especialidadBusquedaEs =
            (especialidadBusquedaEsRaw != null &&
                especialidadBusquedaEsRaw.isNotEmpty)
            ? especialidadBusquedaEsRaw
            : null;
        final descripcion = _textoValido(
          datos['descripcion'],
          respaldo: en
              ? 'This preliminary guidance suggests consulting a mental health professional for an initial evaluation.'
              : 'Esta orientación preliminar sugiere consultar con un profesional de la salud mental para una valoración inicial.',
        );
        final categorias = _listaTextosValidos(datos['categorias_detectadas']);
        final centros = _listaTextosValidos(datos['centros_recomendados']);

        return ResultadoOrientacion(
          especialidadRecomendada: especialidad,
          especialidadBusquedaEs: especialidadBusquedaEs,
          descripcion: descripcion,
          categoriasDetectadas: categorias.isEmpty
              ? <String>[en ? 'General Guidance' : 'Orientación General']
              : categorias,
          centrosRecomendadosRiobamba: centros.isEmpty
              ? _centrosPublicosReferencialesRiobamba
              : centros,
          requiereAtencionPrioritaria:
              datos['requiere_atencion_prioritaria'] == true ||
              respuestas['EA_05'] == 'Sí',
          origen: origenConfirmado,
        );
      }

      if (respuesta.status != 200) {
        _registrarDiagnostico(
          'orientacion-ia respondió con estado HTTP ${respuesta.status}; se utilizará orientación local basada en reglas.',
        );
      } else {
        _registrarDiagnostico(
          'orientacion-ia respondió con HTTP 200 y formato inesperado; se utilizará orientación local basada en reglas.',
        );
      }
    } on FunctionException catch (error) {
      // Registramos unicamente el codigo HTTP sin exponer respuestas ni secretos.
      _registrarDiagnostico(
        'orientacion-ia falló con estado HTTP ${error.status}; se utilizará orientación local basada en reglas.',
      );
    } catch (error) {
      // Registramos unicamente el tipo de error sin exponer datos sensibles.
      _registrarDiagnostico(
        'orientacion-ia falló (${error.runtimeType}); se utilizará orientación local basada en reglas.',
      );
    }

    return _analizarLocalmente(respuestas);
  }

  Future<RespuestaFuncionOrientacion> _invocarOrientacionRemota(
    Map<String, dynamic> respuestas,
  ) async {
    final cuerpo = <String, dynamic>{
      'respuestas': respuestas,
      'idioma': ControladorIdiomaPsicobloom.instancia.codigoIso,
    };
    if (invocadorFuncion != null) {
      return invocadorFuncion!('orientacion-ia', body: cuerpo);
    }
    final respuesta = await Supabase.instance.client.functions.invoke(
      'orientacion-ia',
      body: cuerpo,
    );
    return RespuestaFuncionOrientacion(
      status: respuesta.status,
      data: respuesta.data,
    );
  }

  /// No considera HTTP 200 como prueba suficiente de IA.
  /// Exige confirmacion explicita de origen IA en la carga util del servidor.
  OrigenResultadoOrientacion _determinarOrigenConfirmado(
    Map<String, dynamic> datos,
  ) {
    final origenTexto = (datos['origen'] as String?)?.trim().toLowerCase();
    final usandoIa = datos['usando_ia'];

    if (origenTexto == 'contingencia_local' ||
        origenTexto == 'reglas_locales' ||
        origenTexto == 'local' ||
        usandoIa == false) {
      return OrigenResultadoOrientacion.reglasLocales;
    }

    if (origenTexto == 'ia' || origenTexto == 'ia_confirmada') {
      return OrigenResultadoOrientacion.iaConfirmada;
    }

    if (usandoIa == true && origenTexto == null) {
      return OrigenResultadoOrientacion.iaConfirmada;
    }

    return OrigenResultadoOrientacion.reglasLocales;
  }

  String _textoValido(dynamic valor, {required String respaldo}) {
    if (valor is String && valor.trim().isNotEmpty) {
      return valor.trim();
    }
    return respaldo;
  }

  List<String> _listaTextosValidos(dynamic valor) {
    if (valor is! List) return const <String>[];
    return valor
        .map((item) => item?.toString().trim() ?? '')
        .where((texto) => texto.isNotEmpty)
        .toList();
  }

  static const List<String> _centrosPublicosReferencialesRiobamba = <String>[
    'Centro de Salud Tipo C Espoch - Lizarzaburu (Riobamba)',
    'Hospital General Docente de Riobamba - Consulta Externa de Psicología',
    'Centro de Salud Nro. 1 (Sector La Policlínica, Riobamba)',
  ];

  /// Filtra unicamente perfiles reales del directorio que esten disponibles y
  /// coincidan por especialidad o servicios con la orientacion obtenida.
  /// Nunca inventa nombres ni agrega perfiles ficticios.
  static List<Profesional> filtrarProfesionalesRealesRecomendados({
    required List<Profesional> profesionalesDirectorio,
    required ResultadoOrientacion resultado,
    int maximo = 3,
  }) {
    final disponibles = profesionalesDirectorio
        .where(
          (profesional) =>
              profesional.estaDisponible &&
              profesional.id.trim().isNotEmpty &&
              profesional.nombre.trim().isNotEmpty,
        )
        .toList();

    if (disponibles.isEmpty) {
      return const <Profesional>[];
    }

    final terminosObjetivo = _extraerTerminosSignificativos([
      resultado.especialidadRecomendada,
      if (resultado.especialidadBusquedaEs != null)
        resultado.especialidadBusquedaEs!,
      ...resultado.categoriasDetectadas,
    ]);

    if (terminosObjetivo.isEmpty) {
      return const <Profesional>[];
    }

    final puntuados = <({Profesional profesional, int puntaje})>[];
    for (final profesional in disponibles) {
      final textoEspecialidades = _normalizarTexto(
        [profesional.especialidad, ...profesional.especialidades].join(' '),
      );
      final textoServicios = _normalizarTexto(profesional.servicios);

      var puntaje = 0;
      for (final termino in terminosObjetivo) {
        if (textoEspecialidades.contains(termino)) {
          puntaje += 2;
        } else if (textoServicios.contains(termino)) {
          puntaje += 1;
        }
      }

      if (puntaje > 0) {
        puntuados.add((profesional: profesional, puntaje: puntaje));
      }
    }

    puntuados.sort((a, b) {
      final comparacion = b.puntaje.compareTo(a.puntaje);
      if (comparacion != 0) return comparacion;
      return a.profesional.nombre.compareTo(b.profesional.nombre);
    });

    return puntuados.take(maximo).map((e) => e.profesional).toList();
  }

  static const Map<String, List<String>> _equivalenciasInglesEspanol =
      <String, List<String>>{
        'clinical': <String>['clinica'],
        'psychotherapy': <String>['psicoterapia'],
        'cognitive': <String>['cognitiva', 'psicoterapia'],
        'neuropsychology': <String>['neuropsicologia'],
        'educational': <String>['educativa'],
        'family': <String>['familiar'],
        'child': <String>['infantil'],
        'adolescent': <String>['adolescente'],
        'anxiety': <String>['ansiedad'],
        'stress': <String>['estres'],
        'mood': <String>['animo', 'clinica'],
        'trauma': <String>['trauma', 'psicoterapia'],
        'general': <String>['general'],
        'eating': <String>['alimentaria', 'clinica'],
        'substance': <String>['sustancias', 'adicciones'],
        'addiction': <String>['adicciones'],
        'attention': <String>['atencion', 'neuropsicologia'],
        'focus': <String>['atencion', 'educativa'],
      };

  static Set<String> _extraerTerminosSignificativos(List<String> textos) {
    const palabrasIgnoradas = <String>{
      'de',
      'del',
      'la',
      'las',
      'el',
      'los',
      'en',
      'con',
      'para',
      'por',
      'y',
      'o',
      'a',
      'un',
      'una',
      'su',
      'sus',
      'manejo',
      'abordaje',
      'atencion',
      'acompanamiento',
      'prioritario',
      'orientacion',
      'bienestar',
      'prevencion',
      'psicologia',
      'psychology',
      'support',
      'care',
      'guidance',
      'management',
      'well',
      'being',
      'and',
      'the',
      'for',
      'with',
    };

    final terminos = <String>{};
    for (final texto in textos) {
      final normalizado = _normalizarTexto(texto);
      for (final palabra in normalizado.split(RegExp(r'[^a-z0-9]+'))) {
        if (palabra.length >= 4 && !palabrasIgnoradas.contains(palabra)) {
          terminos.add(palabra);
          final equivalentes = _equivalenciasInglesEspanol[palabra];
          if (equivalentes != null) {
            terminos.addAll(equivalentes);
          }
        }
      }
      // Si la orientacion menciona psicologia general/clinica (ES o EN), permite coincidir en BD.
      if (normalizado.contains('psicologia general') ||
          normalizado.contains('general psychology')) {
        terminos.add('general');
      }
      if (normalizado.contains('psicologia clinica') ||
          normalizado.contains('clinical psychology')) {
        terminos.add('clinica');
      }
    }
    return terminos;
  }

  static String _normalizarTexto(String texto) {
    return texto
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('ñ', 'n');
  }

  /// Analiza de forma determinista las respuestas en memoria para sugerir
  /// areas de orientacion, especialidad sugerida y centros publicos de referencia.
  ResultadoOrientacion _analizarLocalmente(Map<String, dynamic> respuestas) {
    final en = ControladorIdiomaPsicobloom.instancia.esIngles;
    final categorias = <String>[];
    var puntuacionAnimo = 0;
    var puntuacionAnsiedad = 0;
    var puntuacionAtencion = 0;
    var puntuacionComida = 0;
    var puntuacionSustancias = 0;
    var requiereAtencionPrioritaria = false;

    // Evaluacion de alerta prioritaria (EA_05)
    if (respuestas['EA_05'] == 'Sí') {
      requiereAtencionPrioritaria = true;
      categorias.add(
        en
            ? 'Priority Support & Care'
            : 'Atención y Acompañamiento Prioritario',
      );
    }

    // Estado de animo (EA)
    for (var i = 1; i <= 10; i++) {
      final clave = 'EA_${i.toString().padLeft(2, '0')}';
      if (respuestas[clave] == 'Sí') puntuacionAnimo++;
    }
    if (puntuacionAnimo >= 3) {
      categorias.add(
        en ? 'Mood & Emotional Balance' : 'Estado de Ánimo y Afectividad',
      );
    }

    // Ansiedad (AN)
    for (var i = 1; i <= 12; i++) {
      final clave = 'AN_${i.toString().padLeft(2, '0')}';
      if (respuestas[clave] == 'Sí') puntuacionAnsiedad++;
    }
    if (puntuacionAnsiedad >= 3) {
      categorias.add(
        en ? 'Stress & Anxiety Management' : 'Manejo del Estrés y Ansiedad',
      );
    }

    // Experiencias traumaticas (ET)
    if (respuestas['ET_01'] == 'Sí') {
      categorias.add(
        en ? 'Trauma Support' : 'Abordaje de Experiencias Traumáticas',
      );
    }

    // Atencion (AT)
    for (var i = 1; i <= 5; i++) {
      final clave = 'AT_${i.toString().padLeft(2, '0')}';
      if (respuestas[clave] == 'Sí') puntuacionAtencion++;
    }
    if (puntuacionAtencion >= 3) {
      categorias.add(en ? 'Focus & Attention' : 'Concentración y Atención');
    }

    // Alimentacion (IC)
    for (var i = 1; i <= 6; i++) {
      final clave = 'IC_${i.toString().padLeft(2, '0')}';
      if (respuestas[clave] == 'Sí') puntuacionComida++;
    }
    if (puntuacionComida >= 2) {
      categorias.add(
        en
            ? 'Eating Behavior & Self-Image'
            : 'Conducta Alimentaria y Autoimagen',
      );
    }

    // Sustancias y adicciones (AS)
    for (var i = 1; i <= 8; i++) {
      final clave = 'AS_${i.toString().padLeft(2, '0')}';
      if (respuestas[clave] == 'Sí') puntuacionSustancias++;
    }
    final drogas = respuestas['AS_09'];
    if (drogas is List &&
        drogas.isNotEmpty &&
        !drogas.contains('Ninguna de las anteriores')) {
      puntuacionSustancias += 2;
    }
    if (puntuacionSustancias >= 2) {
      categorias.add(
        en ? 'Substance Use & Prevention' : 'Uso de Sustancias y Prevención',
      );
    }

    String especialidad;
    String especialidadBusquedaEs;
    String descripcion;

    if (puntuacionAnimo >= 3 && puntuacionAnsiedad >= 3) {
      especialidad = en
          ? 'Clinical Psychology & Psychotherapy'
          : 'Psicología Clínica y Psicoterapia';
      especialidadBusquedaEs = 'Psicología Clínica Psicoterapia';
      descripcion = en
          ? 'Your answers indicate shared concerns between mood and daily tension. Consulting a Clinical Psychology or Psychotherapy specialist can provide initial guidance tailored to your needs.'
          : 'Tus respuestas señalan inquietudes compartidas entre el estado de ánimo y la tensión cotidiana. Consultar con un especialista en Psicología Clínica o Psicoterapia puede brindarte orientación inicial adaptada a tus necesidades.';
    } else if (puntuacionAnsiedad >= 3) {
      especialidad = en ? 'Cognitive Psychotherapy' : 'Psicoterapia Cognitiva';
      especialidadBusquedaEs = 'Psicoterapia';
      descripcion = en
          ? 'Frequent concerns related to worry or tension are observed. An initial Psychotherapy session can help you explore practical strategies to manage daily stress.'
          : 'Se observan inquietudes frecuentes relacionadas con preocupación o tensión. Una sesión de orientación en Psicoterapia puede ayudarte a explorar estrategias prácticas para manejar el estrés diario.';
    } else if (puntuacionAnimo >= 3) {
      especialidad = en ? 'Clinical Psychology' : 'Psicología Clínica';
      especialidadBusquedaEs = 'Psicología Clínica';
      descripcion = en
          ? 'Your answers suggest changes in interest, motivation, or mood. We recommend consulting a Clinical Psychology specialist for an initial assessment.'
          : 'Tus respuestas sugieren variaciones en el interés, la motivación o el ánimo. Te recomendamos consultar con un profesional en Psicología Clínica para recibir una valoración inicial.';
    } else if (puntuacionComida >= 2) {
      especialidad = en
          ? 'Eating & Self-Image Psychology'
          : 'Psicología de la Alimentación y Autoimagen';
      especialidadBusquedaEs = 'Psicología Clínica';
      descripcion = en
          ? 'Your answers reflect concerns around eating habits or body image. A specialist in this area can support you with respectful, personalized guidance.'
          : 'Tus respuestas reflejan inquietudes en torno a la alimentación o la imagen corporal. Un profesional del área puede acompañarte con una orientación respetuosa y personalizada.';
    } else if (puntuacionAtencion >= 3) {
      especialidad = en
          ? 'Educational Psychology / Neuropsychology'
          : 'Psicología Educativa / Neuropsicología';
      especialidadBusquedaEs = 'Psicología Educativa Neuropsicología';
      descripcion = en
          ? 'Frequent difficulties with focus or organization were identified. An educational psychology or neuropsychology specialist can help you evaluate these concerns.'
          : 'Se identifican dificultades frecuentes de concentración u organización. Un profesional en orientación psicológica o neuropsicología puede ayudarte a evaluar estas inquietudes.';
    } else {
      especialidad = en
          ? 'General Psychology & Well-being'
          : 'Psicología General y Bienestar';
      especialidadBusquedaEs = 'Psicología General';
      descripcion = en
          ? 'This questionnaire serves as an informational starting point. An initial guidance session with an accredited specialist can help you explore your concerns further.'
          : 'Este cuestionario sirve como punto de partida informativo. Una sesión de orientación inicial con un profesional acreditado te permitirá profundizar en tus inquietudes.';
    }

    return ResultadoOrientacion(
      especialidadRecomendada: especialidad,
      especialidadBusquedaEs: especialidadBusquedaEs,
      descripcion: descripcion,
      categoriasDetectadas: categorias.isEmpty
          ? <String>[en ? 'General Guidance' : 'Orientación General']
          : categorias,
      centrosRecomendadosRiobamba: _centrosPublicosReferencialesRiobamba,
      requiereAtencionPrioritaria: requiereAtencionPrioritaria,
      origen: OrigenResultadoOrientacion.reglasLocales,
    );
  }
}
