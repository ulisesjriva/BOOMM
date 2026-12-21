import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/componentes/avatar_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_orientacion_ia.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/repositorios/repositorio_profesionales.dart';
import 'package:boom/repositorios/repositorio_profesionales_supabase.dart';

import '../modelos/cuestionario_orientacion.dart';
import 'pantalla_buscar_profesionales.dart';
import 'pantalla_perfil_publico_profesional.dart';

/// Pantalla que presenta la guia preliminar de orientacion, diferenciando de
/// forma explicita si provino de IA confirmada o de reglas locales, y conectando
/// unicamente con profesionales reales, aprobados y disponibles del directorio.
class PantallaResultadoOrientacion extends StatefulWidget {
  final ResultadoOrientacion resultado;
  final RepositorioProfesionales? repositorio;
  final ServicioCitasPaciente? servicioCitas;
  final bool mostrarMapaInteractivo;

  const PantallaResultadoOrientacion({
    super.key,
    required this.resultado,
    this.repositorio,
    this.servicioCitas,
    this.mostrarMapaInteractivo = true,
  });

  @override
  State<PantallaResultadoOrientacion> createState() =>
      _PantallaResultadoOrientacionState();
}

class _PantallaResultadoOrientacionState
    extends State<PantallaResultadoOrientacion> {
  List<Profesional> _profesionalesRecomendados = const <Profesional>[];
  bool _cargandoProfesionales = false;
  String? _errorProfesionales;

  @override
  void initState() {
    super.initState();
    unawaited(_cargarProfesionalesReales());
  }

  RepositorioProfesionales? _obtenerRepositorioReal() {
    if (widget.repositorio != null) {
      return widget.repositorio;
    }
    if (ConfiguracionSupabase.estaConfigurado) {
      return RepositorioProfesionalesSupabase();
    }
    return null;
  }

  Future<void> _cargarProfesionalesReales() async {
    final repositorio = _obtenerRepositorioReal();
    if (repositorio == null) {
      if (mounted) {
        setState(() {
          _profesionalesRecomendados = const <Profesional>[];
          _cargandoProfesionales = false;
          _errorProfesionales = null;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _cargandoProfesionales = true;
        _errorProfesionales = null;
      });
    }

    try {
      final todos = await repositorio.obtenerProfesionales();
      final recomendados =
          ServicioOrientacionIa.filtrarProfesionalesRealesRecomendados(
            profesionalesDirectorio: todos,
            resultado: widget.resultado,
          );
      if (!mounted) return;
      setState(() {
        _profesionalesRecomendados = recomendados;
        _cargandoProfesionales = false;
        _errorProfesionales = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _profesionalesRecomendados = const <Profesional>[];
        _cargandoProfesionales = false;
        _errorProfesionales = context.tr(
          'No pudimos consultar el directorio de profesionales en este momento.',
          'We could not load the professionals directory right now.',
        );
      });
    }
  }

  void _abrirDirectorio() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (context) =>
            PantallaBuscarProfesionales(repositorio: widget.repositorio),
      ),
    );
  }

  void _abrirPerfilProfesional(Profesional profesional) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => PantallaPerfilPublicoProfesional(
          profesional: profesional,
          servicioCitas: widget.servicioCitas,
          mostrarMapaInteractivo: widget.mostrarMapaInteractivo,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final resultado = widget.resultado;
    final esIa = resultado.esOrientacionIa;

    return PopScope(
      canPop: true,
      child: Scaffold(
        backgroundColor: context.paleta.colorFondo,
        appBar: AppBar(
          title: Text(
            context.tr('Resultado de orientación', 'Guidance results'),
          ),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            tooltip: context.tr('Cerrar', 'Close'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 20.0,
              vertical: 16.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (resultado.requiereAtencionPrioritaria) ...[
                  Container(
                    padding: const EdgeInsets.all(16.0),
                    decoration: BoxDecoration(
                      color: context.paleta.colorFondoError,
                      borderRadius: BorderRadius.circular(16.0),
                      border: Border.all(
                        color: context.paleta.colorError.withValues(alpha: 0.5),
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.emergency_outlined,
                          color: context.paleta.colorError,
                          size: 28,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.tr(
                                  'Acompañamiento prioritario',
                                  'Priority support',
                                ),
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: context.paleta.colorError,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                context.tr(
                                  'Tus respuestas indican momentos de malestar intenso. No estás solo/a. Puedes comunicarte de forma gratuita a la línea 171 (Opción 6) o al ECU 911 para recibir contención inmediata.',
                                  'Your answers indicate intense emotional distress. You are not alone. You can call the free support line 171 (Option 6) or ECU 911 for immediate help.',
                                ),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: context.paleta.colorTexto,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                ],

                // Tarjeta principal con especialidad sugerida y origen explicito
                Container(
                  padding: const EdgeInsets.all(20.0),
                  decoration: BoxDecoration(
                    color: context.paleta.colorSuperficie,
                    borderRadius: BorderRadius.circular(20.0),
                    border: Border.all(
                      color: context.paleta.colorPrincipal.withValues(
                        alpha: 0.3,
                      ),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: context.paleta.colorPrincipal.withValues(
                          alpha: 0.08,
                        ),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Semantics(
                            image: true,
                            label: context.tr(
                              'Mascota de orientación IA PsicoBloom',
                              'PsicoBloom AI guidance mascot',
                            ),
                            child: Container(
                              key: const Key('mascotaResultadoOrientacionIa'),
                              width: 58,
                              height: 58,
                              decoration: BoxDecoration(
                                color: context.paleta.colorLavanda,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: context.paleta.colorPrincipal
                                      .withValues(alpha: 0.22),
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Image.asset(
                                'assets/imagenes/mascota_orientacion_ia.png',
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Icon(
                                  Icons.psychology_outlined,
                                  color: context.paleta.colorPrincipal,
                                  size: 28,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr(
                                    'Especialidad sugerida',
                                    'Suggested specialty',
                                  ),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: context.paleta.colorTextoSecundario,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  key: const Key('etiquetaOrigenOrientacion'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: esIa
                                        ? context.paleta.colorMenta
                                        : context.paleta.colorFondoInformacion,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    resultado.etiquetaOrigenLocalizada(context),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: esIa
                                          ? context.paleta.colorSecundario
                                          : context.paleta.colorInformacion,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        resultado.especialidadRecomendada,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: context.paleta.colorPrincipalOscuro,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        resultado.descripcion,
                        style: TextStyle(
                          fontSize: 14,
                          color: context.paleta.colorTexto,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Divider(height: 1, color: context.paleta.colorBorde),
                      const SizedBox(height: 14),
                      Text(
                        context.tr(
                          'Áreas de interés identificadas:',
                          'Identified focus areas:',
                        ),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: context.paleta.colorTextoSecundario,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: resultado.categoriasDetectadas.map((cat) {
                          return Chip(
                            label: Text(cat),
                            backgroundColor: context.paleta.colorMenta,
                            side: BorderSide.none,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: context.paleta.colorSecundario,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Seccion de profesionales reales del directorio
                _construirSeccionProfesionalesReales(),
                const SizedBox(height: 20),

                // Tarjeta de centros publicos de referencia en Riobamba
                Container(
                  padding: const EdgeInsets.all(18.0),
                  decoration: BoxDecoration(
                    color: context.paleta.colorSuperficie,
                    borderRadius: BorderRadius.circular(18.0),
                    border: Border.all(color: context.paleta.colorBorde),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            color: context.paleta.colorSecundario,
                            size: 22,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              context.tr(
                                'Centros de referencia en Riobamba',
                                'Reference centers in Riobamba',
                              ),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: context.paleta.colorTexto,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ...resultado.centrosRecomendadosRiobamba.map(
                        (centro) => Padding(
                          padding: const EdgeInsets.only(bottom: 8.0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: EdgeInsets.only(top: 4.0),
                                child: Icon(
                                  Icons.check_circle_outline_rounded,
                                  size: 16,
                                  color: context.paleta.colorSecundario,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  centro,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: context.paleta.colorTexto,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Descargo etico / orientacion no diagnostica
                Container(
                  padding: const EdgeInsets.all(14.0),
                  decoration: BoxDecoration(
                    color: context.paleta.colorFondoInformacion,
                    borderRadius: BorderRadius.circular(14.0),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: context.paleta.colorInformacion,
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          context.tr(
                            'Aviso ético: Esta orientación tiene carácter estrictamente informativo y preliminar. No constituye ni sustituye un diagnóstico clínico formal.',
                            'Ethical notice: This guidance is strictly informative and preliminary. It does not constitute or replace a formal clinical diagnosis.',
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: context.paleta.colorTexto,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                ElevatedButton.icon(
                  key: const Key('botonIrDirectorioDesdeOrientacion'),
                  onPressed: _abrirDirectorio,
                  icon: const Icon(Icons.search_rounded, size: 20),
                  label: Text(
                    context.tr('Explorar directorio', 'Explore directory'),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(context.tr('Volver al inicio', 'Back to home')),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _construirSeccionProfesionalesReales() {
    return Container(
      key: const Key('seccionProfesionalesRecomendados'),
      padding: const EdgeInsets.all(18.0),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18.0),
        border: Border.all(
          color: context.paleta.colorSecundario.withValues(alpha: 0.35),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: context.paleta.colorMenta,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.person_search_rounded,
                  color: context.paleta.colorSecundario,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.tr(
                    'Profesionales disponibles en el directorio',
                    'Available professionals in the directory',
                  ),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_cargandoProfesionales)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: CircularProgressIndicator(
                  color: context.paleta.colorPrincipal,
                ),
              ),
            )
          else if (_errorProfesionales != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _errorProfesionales!,
                  style: TextStyle(
                    fontSize: 13,
                    color: context.paleta.colorError,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const Key('botonReintentarDirectorioOrientacion'),
                  onPressed: _cargarProfesionalesReales,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(context.tr('Reintentar', 'Retry')),
                ),
              ],
            )
          else if (_profesionalesRecomendados.isEmpty)
            Column(
              key: const Key('estadoVacioProfesionalesOrientacion'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    'Por ahora no encontramos perfiles disponibles que coincidan directamente con la especialidad sugerida en el directorio.',
                    'Right now we found no available profiles directly matching the suggested specialty in the directory.',
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    color: context.paleta.colorTextoSecundario,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  key: const Key('botonVerDirectorioVacioOrientacion'),
                  onPressed: _abrirDirectorio,
                  icon: const Icon(Icons.explore_outlined, size: 18),
                  label: Text(
                    context.tr(
                      'Ver todos los profesionales disponibles',
                      'View all available professionals',
                    ),
                  ),
                ),
              ],
            )
          else
            Column(
              children: _profesionalesRecomendados
                  .map(_construirTarjetaProfesionalReal)
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget _construirTarjetaProfesionalReal(Profesional profesional) {
    return Container(
      key: Key('tarjetaRecomendacionProfesional_${profesional.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.paleta.colorFondo,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AvatarPaciente(
                fotoUrl: profesional.fotoUrl,
                nombreCompleto: profesional.nombre,
                diametro: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profesional.nombre,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorPrincipalOscuro,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      profesional.especialidad,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: context.paleta.colorSecundario,
                      ),
                    ),
                    if (profesional.modalidad.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        context.tr(
                          'Modalidad: ${profesional.modalidad}',
                          'Format: ${TraduccionesPsicobloom.etiquetaModalidad(profesional.modalidad)}',
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          color: context.paleta.colorTextoSecundario,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: Key('botonVerPerfilRecomendado_${profesional.id}'),
              onPressed: () => _abrirPerfilProfesional(profesional),
              icon: const Icon(Icons.person_outline_rounded, size: 18),
              label: Text(
                context.tr('Ver perfil y horarios', 'View profile & schedule'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
