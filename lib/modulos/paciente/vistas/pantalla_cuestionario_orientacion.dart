import 'package:flutter/material.dart';

import 'package:boom/repositorios/repositorio_profesionales.dart';

import '../../../nucleo/componentes/aviso_temporal_bloom.dart';
import '../../../nucleo/idioma/traducciones_psicobloom.dart';
import '../../../nucleo/tema/tema_psicobloom.dart';
import '../controladores/controlador_cuestionario_orientacion.dart';
import '../datos/preguntas_cuestionario.dart';
import '../datos/traducciones_cuestionario_en.dart';
import '../modelos/cuestionario_orientacion.dart';
import '../servicios/servicio_orientacion_ia.dart';
import 'pantalla_resultado_orientacion.dart';

/// Pantalla interactiva que guía al paciente por las 10 etapas del cuestionario de orientación.
/// Maneja las respuestas en memoria volátil y delega el análisis al servicio de orientación.
class PantallaCuestionarioOrientacion extends StatefulWidget {
  final RepositorioProfesionales? repositorio;
  final ServicioOrientacionIa servicio;

  const PantallaCuestionarioOrientacion({
    super.key,
    this.repositorio,
    this.servicio = const ServicioOrientacionIa(),
  });

  @override
  State<PantallaCuestionarioOrientacion> createState() =>
      _PantallaCuestionarioOrientacionState();
}

class _PantallaCuestionarioOrientacionState
    extends State<PantallaCuestionarioOrientacion> {
  late final ControladorCuestionarioOrientacion _controlador;

  @override
  void initState() {
    super.initState();
    _controlador = ControladorCuestionarioOrientacion(
      servicio: widget.servicio,
    );
    _controlador.addListener(_actualizar);
  }

  void _actualizar() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controlador.removeListener(_actualizar);
    _controlador.dispose();
    super.dispose();
  }

  Future<bool> _confirmarSalida() async {
    if (_controlador.etapaActual == EtapaCuestionario.introduccion ||
        _controlador.etapaActual == EtapaCuestionario.resultado) {
      return true;
    }

    final respuesta = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.paleta.colorSuperficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          context.tr(
            '¿Deseas salir del cuestionario?',
            'Exit the questionnaire?',
          ),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: context.paleta.colorTexto,
          ),
        ),
        content: Text(
          context.tr(
            'Tus respuestas temporales en memoria se descartarán y no se guardará ningún registro.',
            'Your temporary answers in memory will be discarded and no record will be saved.',
          ),
          style: TextStyle(color: context.paleta.colorTexto, height: 1.35),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              context.tr('Continuar cuestionario', 'Continue questionnaire'),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: context.paleta.colorError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(context.tr('Salir', 'Exit')),
          ),
        ],
      ),
    );
    return respuesta ?? false;
  }

  void _mostrarAvisoCrisis() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.paleta.colorSuperficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Icon(
              Icons.support_agent_rounded,
              color: context.paleta.colorPrincipal,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                context.tr(
                  'Líneas de ayuda y apoyo',
                  'Crisis & support helplines',
                ),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          context.tr(
            'En situaciones de crisis o malestar emocional intenso, puedes comunicarte inmediatamente con:\n\n'
                '• Línea gratuita de contención emocional: 171 (Opción 6)\n'
                '• Emergencias y auxilio médico: ECU 911\n\n'
                'Recuerda que este servicio es confidencial y está disponible 24/7 en todo el Ecuador.',
            'In situations of crisis or intense emotional distress, you can contact immediately:\n\n'
                '• Free emotional support helpline: 171 (Option 6)\n'
                '• Emergency and medical assistance: ECU 911\n\n'
                'Remember this service is confidential and available 24/7 across Ecuador.',
          ),
          style: TextStyle(color: context.paleta.colorTexto, height: 1.4),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.tr('Entendido', 'Got it')),
          ),
        ],
      ),
    );
  }

  Future<void> _avanzarOSometer() async {
    if (!_controlador.puedeAvanzar()) {
      AvisoTemporalBloom.mostrarAdvertencia(
        context,
        mensaje: context.tr(
          'Por favor responde las preguntas visibles antes de continuar.',
          'Please answer the visible questions before continuing.',
        ),
      );
      return;
    }

    if (_controlador.etapaActual == EtapaCuestionario.otrasAdicciones) {
      await _controlador.finalizarYAnalizar();
      if (!mounted) return;
      if (_controlador.resultado != null) {
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (context) => PantallaResultadoOrientacion(
              resultado: _controlador.resultado!,
              repositorio: widget.repositorio,
            ),
          ),
        );
      }
    } else {
      _controlador.avanzar();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navegador = Navigator.of(context);
        final salir = await _confirmarSalida();
        if (salir && mounted) {
          navegador.pop();
        }
      },
      child: Scaffold(
        backgroundColor: context.paleta.colorFondo,
        appBar: AppBar(
          title: Text(_controlador.etapaActual.tituloLocalizado(context)),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            tooltip: context.tr('Atrás', 'Back'),
            onPressed: () async {
              if (_controlador.etapaActual == EtapaCuestionario.introduccion) {
                Navigator.of(context).pop();
              } else {
                _controlador.retroceder();
              }
            },
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.close_rounded),
              tooltip: context.tr('Salir', 'Exit'),
              onPressed: () async {
                final navegador = Navigator.of(context);
                final salir = await _confirmarSalida();
                if (salir && mounted) {
                  navegador.pop();
                }
              },
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(6.0),
            child: LinearProgressIndicator(
              value: _controlador.progreso,
              backgroundColor: context.paleta.colorBorde,
              valueColor: AlwaysStoppedAnimation<Color>(
                context.paleta.colorPrincipal,
              ),
              minHeight: 5.0,
            ),
          ),
        ),
        body: _controlador.estaProcesando
            ? _construirVistaCargando()
            : _controlador.etapaActual == EtapaCuestionario.introduccion
            ? _construirVistaIntroduccion()
            : _construirVistaPreguntas(),
      ),
    );
  }

  Widget _construirVistaCargando() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: context.paleta.colorPrincipal),
            const SizedBox(height: 24),
            Text(
              context.tr(
                'Analizando tus respuestas...',
                'Analyzing your answers...',
              ),
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: context.paleta.colorTexto,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              context.tr(
                'Preparando una guía preliminar de orientación para ayudarte a explorar especialidades y perfiles disponibles en el directorio.',
                'Preparing a preliminary guidance summary to help you explore specialties and available profiles in the directory.',
              ),
              style: TextStyle(
                fontSize: 13.5,
                color: context.paleta.colorTextoSecundario,
                height: 1.35,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _construirVistaIntroduccion() {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Icono ilustrativo y titulo
            Center(
              child: Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  color: context.paleta.colorLavanda,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.explore_outlined,
                  size: 48,
                  color: context.paleta.colorPrincipal,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              context.tr(
                'Cuestionario de Orientación',
                'Guidance Questionnaire',
              ),
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: context.paleta.colorTexto,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              context.tr(
                'Un breve recorrido para identificar tus necesidades de salud mental y conectarte con el especialista o centro adecuado en Riobamba.',
                'A short step-by-step guide to identify your mental health needs and connect you with the right specialist or center in Riobamba.',
              ),
              style: TextStyle(
                fontSize: 14.5,
                color: context.paleta.colorTextoSecundario,
                height: 1.35,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),

            // DESCARGO DE RESPONSABILIDAD OBLIGATORIO
            Container(
              padding: const EdgeInsets.all(18.0),
              decoration: BoxDecoration(
                color: context.paleta.colorFondoAdvertencia,
                borderRadius: BorderRadius.circular(16.0),
                border: Border.all(
                  color: context.paleta.colorAdvertencia.withValues(alpha: 0.4),
                  width: 1.2,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.shield_outlined,
                    color: context.paleta.colorAdvertencia,
                    size: 26,
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(
                            'Aviso importante y descargo ético',
                            'Important notice & ethical disclaimer',
                          ),
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: context.paleta.colorAdvertencia,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          context.tr(
                            'Esta encuesta es exclusivamente una guía informativa de orientación para ayudarte a elegir qué tipo de profesional consultar.\n\n'
                                'NO constituye una respuesta médica ni un diagnóstico psicológico verídico, ni sustituye una evaluación clínica formal.',
                            'This questionnaire is strictly an informative orientation guide to help you choose what type of professional to consult.\n\n'
                                'It is NOT medical advice or a clinical diagnosis, and does not replace a formal professional evaluation.',
                          ),
                          style: TextStyle(
                            fontSize: 13,
                            color: context.paleta.colorTexto,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Tarjeta de uso de respuestas y privacidad
            Container(
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                color: context.paleta.colorSuperficie,
                borderRadius: BorderRadius.circular(16.0),
                border: Border.all(color: context.paleta.colorBorde),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        color: context.paleta.colorSecundario,
                        size: 22,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          context.tr(
                            'Uso de tus respuestas y privacidad',
                            'Use of your answers & privacy',
                          ),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: context.paleta.colorTexto,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.tr(
                      'PsicoBloom no guarda tus respuestas en tablas de historial clínico. Si el servicio en línea de orientación está disponible, tus respuestas se envían a nuestro servidor y pueden transmitirse a un proveedor externo de IA para generar la guía; si no está disponible, se aplica orientación local basada en reglas en tu dispositivo.',
                      'PsicoBloom does not store your answers in clinical record tables. When the online guidance service is available, your answers are sent to our server and may be forwarded to an external AI provider to generate your guide; otherwise, local rule-based guidance runs on your device.',
                    ),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: context.paleta.colorTextoSecundario,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Boton para comenzar
            ElevatedButton(
              onPressed: () => _controlador.avanzar(),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      context.tr(
                        'Entendido y comenzar',
                        'Understood, start now',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward_rounded, size: 20),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _construirVistaPreguntas() {
    final etapa = _controlador.etapaActual;
    final preguntas = preguntasPorEtapa[etapa] ?? const [];
    final preguntasVisibles = preguntas
        .where((p) => p.estaVisible(_controlador.respuestas))
        .toList();

    return Column(
      children: [
        // Encabezado de la etapa
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
          color: context.paleta.colorSuperficie,
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: context.paleta.colorLavanda,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  context.tr(
                    'Etapa ${etapa.numero} de 10',
                    'Step ${etapa.numero} of 10',
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorPrincipalOscuro,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  etapa.tituloLocalizado(context),
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: context.paleta.colorTexto,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: context.paleta.colorBorde),

        // Lista deslizable de preguntas
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(
              horizontal: 20.0,
              vertical: 16.0,
            ),
            itemCount: preguntasVisibles.length,
            separatorBuilder: (_, _) => const SizedBox(height: 16),
            itemBuilder: (context, indice) {
              final pregunta = preguntasVisibles[indice];
              return _construirTarjetaPregunta(pregunta, indice + 1);
            },
          ),
        ),

        // Barra inferior de navegacion protegida con SafeArea para no chocar
        // con la barra de botones o gestos del sistema en Android/iOS.
        Container(
          decoration: BoxDecoration(
            color: context.paleta.colorSuperficie,
            border: Border(
              top: BorderSide(
                color: context.paleta.colorBorde.withValues(alpha: 0.8),
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 14.0),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _controlador.retroceder(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      child: Text(context.tr('Anterior', 'Previous')),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _avanzarOSometer,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      child: Text(
                        etapa == EtapaCuestionario.otrasAdicciones
                            ? context.tr('Analizar con IA', 'Analyze with AI')
                            : context.tr('Siguiente', 'Next'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _construirTarjetaPregunta(
    PreguntaOrientacion pregunta,
    int numeroOrden,
  ) {
    final respuestaActual = _controlador.obtenerRespuesta(pregunta.id);

    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(
          color: respuestaActual != null
              ? context.paleta.colorPrincipal.withValues(alpha: 0.35)
              : context.paleta.colorBorde,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: context.paleta.colorTexto.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (pregunta.contexto != null) ...[
            Text(
              TraduccionesCuestionarioOrientacion.contexto(
                context,
                pregunta.contexto,
              ),
              style: TextStyle(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: context.paleta.colorTextoSecundario,
              ),
            ),
            const SizedBox(height: 6),
          ],
          Text(
            '$numeroOrden. ${TraduccionesCuestionarioOrientacion.pregunta(context, pregunta.id, pregunta.texto)}',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: context.paleta.colorTexto,
              height: 1.35,
            ),
          ),
          if (pregunta.textoExplicativo != null) ...[
            const SizedBox(height: 6),
            Text(
              TraduccionesCuestionarioOrientacion.explicacion(
                context,
                pregunta.id,
                pregunta.textoExplicativo!,
              ),
              style: TextStyle(
                fontSize: 12.5,
                color: context.paleta.colorTextoSecundario,
                height: 1.3,
              ),
            ),
          ],
          if (pregunta.esSensible) ...[
            const SizedBox(height: 8),
            InkWell(
              onTap: _mostrarAvisoCrisis,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: context.paleta.colorFondoInformacion,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.phone_in_talk_rounded,
                      color: context.paleta.colorInformacion,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        context.tr(
                          'Línea de contención en crisis 171 (Opción 6)',
                          'Crisis support helpline 171 (Option 6)',
                        ),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: context.paleta.colorInformacion,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),

          // Control de respuesta segun tipo
          if (pregunta.tipo == TipoPreguntaOrientacion.siNo)
            _construirOpcionesSiNo(pregunta.id, respuestaActual as String?)
          else
            _construirOpcionesMultiples(
              pregunta.id,
              pregunta.opciones,
              (respuestaActual as List<dynamic>?)?.cast<String>() ?? const [],
            ),
        ],
      ),
    );
  }

  Widget _construirOpcionesSiNo(String idPregunta, String? respuestaActual) {
    return Row(
      children: [
        Expanded(
          child: _botonAlternable(
            etiqueta: context.tr('Sí', 'Yes'),
            estaSeleccionado: respuestaActual == 'Sí',
            alPresionar: () => _controlador.responderSiNo(idPregunta, 'Sí'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _botonAlternable(
            etiqueta: 'No',
            estaSeleccionado: respuestaActual == 'No',
            alPresionar: () => _controlador.responderSiNo(idPregunta, 'No'),
          ),
        ),
      ],
    );
  }

  Widget _botonAlternable({
    required String etiqueta,
    required bool estaSeleccionado,
    required VoidCallback alPresionar,
  }) {
    return InkWell(
      onTap: alPresionar,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: estaSeleccionado
              ? context.paleta.colorPrincipal
              : context.paleta.colorFondo,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: estaSeleccionado
                ? context.paleta.colorPrincipal
                : context.paleta.colorBorde,
            width: estaSeleccionado ? 1.5 : 1.0,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          etiqueta,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.bold,
            color: estaSeleccionado ? Colors.white : context.paleta.colorTexto,
          ),
        ),
      ),
    );
  }

  Widget _construirOpcionesMultiples(
    String idPregunta,
    List<String> opciones,
    List<String> seleccionadas,
  ) {
    return Column(
      children: opciones.map((opcion) {
        final estaMarcada = seleccionadas.contains(opcion);
        return CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(
            TraduccionesCuestionarioOrientacion.opcion(context, opcion),
            style: TextStyle(
              fontSize: 13,
              fontWeight: estaMarcada ? FontWeight.w600 : FontWeight.normal,
              color: estaMarcada
                  ? context.paleta.colorPrincipalOscuro
                  : context.paleta.colorTexto,
            ),
          ),
          value: estaMarcada,
          activeColor: context.paleta.colorPrincipal,
          controlAffinity: ListTileControlAffinity.leading,
          onChanged: (_) =>
              _controlador.alternarOpcionMultiple(idPregunta, opcion),
        );
      }).toList(),
    );
  }
}
