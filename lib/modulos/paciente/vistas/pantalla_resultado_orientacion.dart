import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/componentes/avatar_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_orientacion_ia.dart';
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
        _errorProfesionales = 'No pudimos consultar el directorio de profesionales en este momento.';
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
        backgroundColor: TemaPsicobloom.colorFondo,
        appBar: AppBar(
          title: const Text('Resultado de orientación'),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Cerrar',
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
                      color: TemaPsicobloom.colorFondoError,
                      borderRadius: BorderRadius.circular(16.0),
                      border: Border.all(
                        color: TemaPsicobloom.colorError.withValues(alpha: 0.5),
                        width: 1.5,
                      ),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.emergency_outlined,
                          color: TemaPsicobloom.colorError,
                          size: 28,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Acompañamiento prioritario',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: TemaPsicobloom.colorError,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Tus respuestas indican momentos de malestar intenso. No estás solo/a. Puedes comunicarte de forma gratuita a la línea 171 (Opción 6) o al ECU 911 para recibir contención inmediata.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: TemaPsicobloom.colorTexto,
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
                    color: TemaPsicobloom.colorSuperficie,
                    borderRadius: BorderRadius.circular(20.0),
                    border: Border.all(
                      color: TemaPsicobloom.colorPrincipal.withValues(
                        alpha: 0.3,
                      ),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: TemaPsicobloom.colorPrincipal.withValues(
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
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: TemaPsicobloom.colorLavanda,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.psychology_outlined,
                              color: TemaPsicobloom.colorPrincipal,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Especialidad sugerida',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: TemaPsicobloom.colorTextoSecundario,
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
                                        ? TemaPsicobloom.colorMenta
                                        : TemaPsicobloom.colorFondoInformacion,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    resultado.etiquetaOrigen,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: esIa
                                          ? TemaPsicobloom.colorSecundario
                                          : TemaPsicobloom.colorInformacion,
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
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: TemaPsicobloom.colorPrincipalOscuro,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        resultado.descripcion,
                        style: const TextStyle(
                          fontSize: 14,
                          color: TemaPsicobloom.colorTexto,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Divider(
                        height: 1,
                        color: TemaPsicobloom.colorBorde,
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Áreas de interés identificadas:',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: TemaPsicobloom.colorTextoSecundario,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: resultado.categoriasDetectadas.map((cat) {
                          return Chip(
                            label: Text(cat),
                            backgroundColor: TemaPsicobloom.colorMenta,
                            side: BorderSide.none,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            labelStyle: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: TemaPsicobloom.colorSecundario,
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
                    color: TemaPsicobloom.colorSuperficie,
                    borderRadius: BorderRadius.circular(18.0),
                    border: Border.all(color: TemaPsicobloom.colorBorde),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            color: TemaPsicobloom.colorSecundario,
                            size: 22,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Centros de referencia en Riobamba',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: TemaPsicobloom.colorTexto,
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
                              const Padding(
                                padding: EdgeInsets.only(top: 4.0),
                                child: Icon(
                                  Icons.check_circle_outline_rounded,
                                  size: 16,
                                  color: TemaPsicobloom.colorSecundario,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  centro,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    color: TemaPsicobloom.colorTexto,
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
                    color: TemaPsicobloom.colorFondoInformacion,
                    borderRadius: BorderRadius.circular(14.0),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: TemaPsicobloom.colorInformacion,
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Aviso ético: Esta orientación tiene carácter estrictamente informativo y preliminar. No constituye ni sustituye un diagnóstico clínico formal.',
                          style: TextStyle(
                            fontSize: 12,
                            color: TemaPsicobloom.colorTexto,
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
                  label: const Text('Explorar directorio'),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Volver al inicio'),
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
        color: TemaPsicobloom.colorSuperficie,
        borderRadius: BorderRadius.circular(18.0),
        border: Border.all(
          color: TemaPsicobloom.colorSecundario.withValues(alpha: 0.35),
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
                  color: TemaPsicobloom.colorMenta,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.person_search_rounded,
                  color: TemaPsicobloom.colorSecundario,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Profesionales disponibles en el directorio',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: TemaPsicobloom.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_cargandoProfesionales)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: CircularProgressIndicator(
                  color: TemaPsicobloom.colorPrincipal,
                ),
              ),
            )
          else if (_errorProfesionales != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _errorProfesionales!,
                  style: const TextStyle(
                    fontSize: 13,
                    color: TemaPsicobloom.colorError,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const Key('botonReintentarDirectorioOrientacion'),
                  onPressed: _cargarProfesionalesReales,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Reintentar'),
                ),
              ],
            )
          else if (_profesionalesRecomendados.isEmpty)
            Column(
              key: const Key('estadoVacioProfesionalesOrientacion'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Por ahora no encontramos perfiles disponibles que coincidan directamente con la especialidad sugerida en el directorio.',
                  style: TextStyle(
                    fontSize: 13,
                    color: TemaPsicobloom.colorTextoSecundario,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  key: const Key('botonVerDirectorioVacioOrientacion'),
                  onPressed: _abrirDirectorio,
                  icon: const Icon(Icons.explore_outlined, size: 18),
                  label: const Text('Ver todos los profesionales disponibles'),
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
        color: TemaPsicobloom.colorFondo,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: TemaPsicobloom.colorBorde),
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
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: TemaPsicobloom.colorPrincipalOscuro,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      profesional.especialidad,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: TemaPsicobloom.colorSecundario,
                      ),
                    ),
                    if (profesional.modalidad.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Modalidad: ${profesional.modalidad}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: TemaPsicobloom.colorTextoSecundario,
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
              label: const Text('Ver perfil y horarios'),
            ),
          ),
        ],
      ),
    );
  }
}
