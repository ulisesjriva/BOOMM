import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/componentes/mapa_consultorio_ruta.dart';
import 'package:boom/modulos/paciente/componentes/resumen_calificacion_profesional.dart';
import 'package:boom/modulos/paciente/componentes/tarjeta_info_economica_profesional.dart';
import 'package:boom/modulos/paciente/controladores/controlador_info_economica_profesional.dart';
import 'package:boom/modulos/paciente/controladores/controlador_ruta_consultorio.dart';
import 'package:boom/modulos/paciente/modelos/calificacion_profesional.dart';
import 'package:boom/modulos/paciente/modelos/cita_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_calificaciones_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_info_economica_profesional.dart';
import 'package:boom/modulos/paciente/servicios/servicio_rutas_consultorio.dart';
import 'package:boom/modulos/profesional/servicios/servicio_ubicacion_consultorio.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/repositorios/repositorio_profesionales_supabase.dart';

import 'pantalla_horarios_profesional_paciente.dart';
import 'pantalla_mis_citas_paciente.dart';

/// Pantalla de perfil publico de un profesional con datos autorizados.
/// Expone nombre, fotografia, especialidades, modalidad, servicios, descripcion,
/// ubicacion en mapa y calculo de ruta, distancia y tiempo estimado cuando las
/// coordenadas del consultorio estan disponibles.
class PantallaPerfilPublicoProfesional extends StatefulWidget {
  final Profesional profesional;
  final bool mostrarMapaInteractivo;
  final ServicioUbicacionConsultorio servicioUbicacion;
  final ServicioRutasConsultorio servicioRutas;
  final ServicioCitasPaciente? servicioCitas;
  final ServicioInfoEconomicaProfesional? servicioInfoEconomica;
  final ServicioCalificacionesPaciente? servicioCalificaciones;
  final bool esVistaPreviaProfesional;

  const PantallaPerfilPublicoProfesional({
    super.key,
    required this.profesional,
    this.mostrarMapaInteractivo = true,
    this.servicioUbicacion = const ServicioUbicacionConsultorio(),
    this.servicioRutas = const ServicioRutasConsultorio(),
    this.servicioCitas,
    this.servicioInfoEconomica,
    this.servicioCalificaciones,
    this.esVistaPreviaProfesional = false,
  });

  @override
  State<PantallaPerfilPublicoProfesional> createState() =>
      _PantallaPerfilPublicoProfesionalState();
}

class _PantallaPerfilPublicoProfesionalState
    extends State<PantallaPerfilPublicoProfesional> {
  late final ControladorRutaConsultorio _controladorRuta;
  late final ControladorInfoEconomicaProfesional _controladorInfoEconomica;
  double? _promedioCalificacionActual;
  int _cantidadCalificacionesActual = 0;
  String? _idCitaCalificable;
  CalificacionProfesionalPaciente? _calificacionPrevia;

  @override
  void initState() {
    super.initState();
    _promedioCalificacionActual = widget.profesional.calificacion;
    _cantidadCalificacionesActual =
        widget.profesional.cantidadCalificaciones ?? 0;
    _controladorRuta = ControladorRutaConsultorio(
      servicioUbicacion: widget.servicioUbicacion,
      servicioRutas: widget.servicioRutas,
    )..addListener(_actualizarVista);
    _controladorInfoEconomica = ControladorInfoEconomicaProfesional(
      servicio: widget.servicioInfoEconomica,
    )..addListener(_actualizarVista);
    unawaited(
      _controladorInfoEconomica.cargar(
        widget.profesional.idProfesionalEfectivo,
      ),
    );
    unawaited(_cargarElegibilidadCalificacion());
  }

  Future<void> _cargarElegibilidadCalificacion() async {
    final puedeConsultar =
        ConfiguracionSupabase.estaConfigurado ||
        widget.servicioCalificaciones != null;
    if (!puedeConsultar) return;
    final servicioCal =
        widget.servicioCalificaciones ?? const ServicioCalificacionesPaciente();
    if (servicioCal.obtenerIdUsuarioActual() == null) return;

    final idProfObjetivo = widget.profesional.idProfesionalEfectivo;
    try {
      final resumenes = await servicioCal.obtenerResumenesCalificaciones();
      final resumenActual =
          resumenes[idProfObjetivo] ?? resumenes[widget.profesional.id];
      if (mounted && resumenActual != null) {
        setState(() {
          _promedioCalificacionActual = resumenActual.promedioCalificacion;
          _cantidadCalificacionesActual = resumenActual.cantidadCalificaciones;
        });
      }
    } catch (_) {
      // Conserva el resumen recibido en la tarjeta si falla la consulta auxiliar.
    }

    if (widget.esVistaPreviaProfesional) return;
    try {
      final estadoCal = await servicioCal.listarCalificacionesPropias();
      if (!mounted) return;
      final registro =
          estadoCal.paraProfesional(idProfObjetivo) ??
          estadoCal.paraProfesional(widget.profesional.id);
      final idCitaElegible =
          (registro != null && registro.citasCalificables.isNotEmpty)
          ? registro.citasCalificables.first
          : null;

      setState(() {
        _calificacionPrevia = registro;
        _idCitaCalificable = idCitaElegible;
      });
    } catch (_) {
      // No interrumpir el perfil publico si la consulta auxiliar falla.
    }
  }

  Future<void> _abrirDialogoEstadoCalificacion() async {
    final tienePrevia = _calificacionPrevia?.tieneValoracion == true;
    await showDialog<void>(
      context: context,
      builder: (contextoDialogo) {
        final paleta = contextoDialogo.paleta;
        return AlertDialog(
          key: const Key('dialogoRequisitosCalificacionPerfilPublico'),
          backgroundColor: paleta.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Row(
            children: [
              Icon(
                tienePrevia
                    ? Icons.verified_rounded
                    : Icons.star_outline_rounded,
                color: const Color(0xFFF5A623),
                size: 24,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tienePrevia
                      ? contextoDialogo.tr(
                          'Calificación registrada',
                          'Rating saved',
                        )
                      : contextoDialogo.tr(
                          'Calificar a este profesional',
                          'Rate this specialist',
                        ),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: paleta.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            tienePrevia
                ? contextoDialogo.tr(
                    'Ya enviaste ${_calificacionPrevia!.estrellas}/5 estrellas para ${widget.profesional.nombre}, vinculadas a su perfil. Podrás actualizar tu puntuación cuando completes una nueva cita finalizada.',
                    'You already submitted ${_calificacionPrevia!.estrellas}/5 stars for ${widget.profesional.nombre}, linked to their profile. You can update your rating after completing a new finished appointment.',
                  )
                : contextoDialogo.tr(
                    'Para mantener valoraciones verificadas, podrás calificar a ${widget.profesional.nombre} (1 a 5 estrellas) en cuanto completes una cita y el profesional la marque como finalizada. Al enviarla, se vinculará de inmediato con su perfil y promedio.',
                    'To keep ratings verified, you can rate ${widget.profesional.nombre} (1 to 5 stars) once you complete an appointment and the specialist marks it as finished. Once submitted, it links immediately to their profile and average.',
                  ),
            style: TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: paleta.colorTextoSecundario,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(contextoDialogo).pop(),
              child: Text(contextoDialogo.tr('Entendido', 'Got it')),
            ),
            TextButton(
              key: const Key('botonIrMisCitasDesdeCalificarPerfil'),
              onPressed: () {
                Navigator.of(contextoDialogo).pop();
                Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => PantallaMisCitasPaciente(
                      seccionInicial: SeccionMisCitas.historial,
                      servicioCitas: widget.servicioCitas,
                      servicioCalificaciones: widget.servicioCalificaciones,
                    ),
                  ),
                );
              },
              child: Text(
                contextoDialogo.tr('Ir a Mis citas', 'Go to My appointments'),
              ),
            ),
            if (!tienePrevia)
              ElevatedButton(
                onPressed: () {
                  Navigator.of(contextoDialogo).pop();
                  _abrirHorariosProfesional(widget.profesional);
                },
                child: Text(
                  contextoDialogo.tr('Consultar horarios', 'View schedule'),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _abrirDialogoCalificarDesdePerfil() async {
    final idCita = _idCitaCalificable;
    if (idCita == null) return;
    final tienePrevia = _calificacionPrevia?.tieneValoracion == true;
    int? estrellas = _calificacionPrevia?.estrellas;
    String? errorLocal;
    bool enviando = false;

    final resultado = await showDialog<ResultadoEnvioCalificacion>(
      context: context,
      builder: (contextoDialogo) {
        return StatefulBuilder(
          builder: (contextoEstado, actualizarDialogo) {
            final paleta = contextoEstado.paleta;
            return AlertDialog(
              key: const Key('dialogoCalificarDesdePerfilPublico'),
              backgroundColor: paleta.colorSuperficie,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: Text(
                tienePrevia
                    ? contextoEstado.tr(
                        'Actualizar tu calificación',
                        'Update your rating',
                      )
                    : contextoEstado.tr(
                        '¿Cómo fue tu atención?',
                        'How was your care?',
                      ),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: paleta.colorTexto,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    contextoEstado.tr(
                      'Califica tu consulta finalizada con ${widget.profesional.nombre}.',
                      'Rate your completed session with ${widget.profesional.nombre}.',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: paleta.colorTextoSecundario,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 2,
                    children: List<Widget>.generate(5, (i) {
                      final valor = i + 1;
                      final marcada = estrellas != null && valor <= estrellas!;
                      return IconButton(
                        key: Key('estrellaPerfilPublico_$valor'),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 42,
                          minHeight: 44,
                        ),
                        tooltip: contextoEstado.tr(
                          '$valor estrellas',
                          '$valor stars',
                        ),
                        onPressed: enviando
                            ? null
                            : () => actualizarDialogo(() {
                                estrellas = valor;
                                errorLocal = null;
                              }),
                        icon: Icon(
                          marcada
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 32,
                          color: marcada
                              ? const Color(0xFFF5A623)
                              : paleta.colorTextoSecundario,
                        ),
                      );
                    }),
                  ),
                  if (errorLocal != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      errorLocal!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: paleta.colorError,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: enviando
                      ? null
                      : () => Navigator.of(contextoEstado).pop(),
                  child: Text(contextoEstado.tr('Cancelar', 'Cancel')),
                ),
                ElevatedButton(
                  key: const Key('botonEnviarCalificacionPerfilPublico'),
                  onPressed: enviando || estrellas == null
                      ? null
                      : () async {
                          actualizarDialogo(() {
                            enviando = true;
                            errorLocal = null;
                          });
                          try {
                            final servicioCal =
                                widget.servicioCalificaciones ??
                                const ServicioCalificacionesPaciente();
                            final res = await servicioCal.calificarCita(
                              idCita: idCita,
                              estrellas: estrellas!,
                            );
                            if (contextoEstado.mounted) {
                              Navigator.of(contextoEstado).pop(res);
                            }
                          } catch (error) {
                            actualizarDialogo(() {
                              enviando = false;
                              errorLocal = error.toString();
                            });
                          }
                        },
                  child: enviando
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(contextoEstado.tr('Enviar', 'Submit')),
                ),
              ],
            );
          },
        );
      },
    );

    if (resultado == null || !mounted) return;

    // Refresca el promedio real actualizado desde el servidor.
    final servicioCal =
        widget.servicioCalificaciones ?? const ServicioCalificacionesPaciente();
    ResumenCalificacionProfesionalDto? resumenNuevo;
    try {
      final mapa = await servicioCal.obtenerResumenesCalificaciones();
      resumenNuevo =
          mapa[widget.profesional.idProfesionalEfectivo] ??
          mapa[widget.profesional.id];
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      if (resumenNuevo != null) {
        _promedioCalificacionActual = resumenNuevo.promedioCalificacion;
        _cantidadCalificacionesActual = resumenNuevo.cantidadCalificaciones;
      } else {
        _promedioCalificacionActual = resultado.estrellas.toDouble();
        if (_cantidadCalificacionesActual == 0) {
          _cantidadCalificacionesActual = 1;
        }
      }
      _idCitaCalificable = null;
      _calificacionPrevia = CalificacionProfesionalPaciente(
        idProfesional: resultado.idProfesional,
        idUltimaCita: resultado.idCita,
        estrellas: resultado.estrellas,
      );
    });
    RepositorioProfesionalesSupabase.notificarActualizacionCalificaciones();
    AvisoTemporalBloom.mostrarExito(
      context,
      mensaje: context.tr(
        '¡Gracias! Tu calificación fue registrada.',
        'Thank you! Your rating has been saved.',
      ),
    );
  }

  @override
  void didUpdateWidget(covariant PantallaPerfilPublicoProfesional oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profesional.idProfesionalEfectivo !=
        widget.profesional.idProfesionalEfectivo) {
      _promedioCalificacionActual = widget.profesional.calificacion;
      _cantidadCalificacionesActual =
          widget.profesional.cantidadCalificaciones ?? 0;
      _idCitaCalificable = null;
      _calificacionPrevia = null;
      unawaited(
        _controladorInfoEconomica.cargar(
          widget.profesional.idProfesionalEfectivo,
        ),
      );
      unawaited(_cargarElegibilidadCalificacion());
    }
  }

  void _actualizarVista() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _controladorRuta.removeListener(_actualizarVista);
    _controladorRuta.dispose();
    _controladorInfoEconomica.removeListener(_actualizarVista);
    _controladorInfoEconomica.dispose();
    super.dispose();
  }

  Future<void> _calcularRutaConsultorio() async {
    final prof = widget.profesional;
    await _controladorRuta.calcularRutaHaciaConsultorio(
      destinoLatitud: prof.tieneCoordenadasValidas ? prof.latitud : null,
      destinoLongitud: prof.tieneCoordenadasValidas ? prof.longitud : null,
    );
  }

  void _abrirHorariosProfesional(Profesional prof) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PantallaHorariosProfesionalPaciente(
          profesional: prof,
          servicioCitas: widget.servicioCitas,
          servicioInfoEconomica: widget.servicioInfoEconomica,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prof = widget.profesional;
    final especialidades = prof.especialidades.isNotEmpty
        ? prof.especialidades
        : (prof.especialidad.trim().isNotEmpty
              ? [prof.especialidad.trim()]
              : const <String>[]);

    return Scaffold(
      backgroundColor: context.paleta.colorFondo,
      appBar: AppBar(
        title: Text(
          context.tr('Perfil del profesional', 'Professional profile'),
        ),
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20.0),
            children: [
              _construirCabeceraPerfil(prof),
              const SizedBox(height: 16),
              TarjetaInfoEconomicaProfesional(
                controlador: _controladorInfoEconomica,
                alReintentar: () =>
                    unawaited(_controladorInfoEconomica.reintentar()),
              ),
              const SizedBox(height: 18),
              _construirSeccionEspecialidadesYModalidad(prof, especialidades),
              const SizedBox(height: 16),
              _construirSeccionAcercaDe(prof),
              const SizedBox(height: 16),
              _construirSeccionServicios(prof),
              const SizedBox(height: 16),
              _construirSeccionUbicacion(prof),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirCabeceraPerfil(Profesional prof) {
    final tieneFoto = prof.fotoUrl != null && prof.fotoUrl!.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: context.paleta.colorLavanda,
              shape: BoxShape.circle,
              border: Border.all(
                color: context.paleta.colorPrincipal.withValues(alpha: 0.4),
                width: 2,
              ),
            ),
            child: ClipOval(
              child: tieneFoto
                  ? Image.network(
                      prof.fotoUrl!.trim(),
                      width: 84,
                      height: 84,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          _construirAvatarIniciales(prof.nombre),
                    )
                  : _construirAvatarIniciales(prof.nombre),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            prof.nombre.trim().isNotEmpty
                ? prof.nombre.trim()
                : context.tr(
                    'Profesional de PsicoBloom',
                    'PsicoBloom Professional',
                  ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: context.paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            prof.especialidad.trim().isNotEmpty
                ? prof.especialidad.trim()
                : context.tr(
                    'Especialidad en actualización',
                    'Specialty being updated',
                  ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: context.paleta.colorPrincipal,
            ),
          ),
          const SizedBox(height: 6),
          ResumenCalificacionProfesional(
            promedio: _promedioCalificacionActual,
            cantidad: _cantidadCalificacionesActual,
            centrado: true,
          ),
          if (!widget.esVistaPreviaProfesional) ...[
            const SizedBox(height: 6),
            OutlinedButton.icon(
              key: const Key('botonCalificarDesdePerfilPublico'),
              onPressed: _idCitaCalificable != null
                  ? _abrirDialogoCalificarDesdePerfil
                  : _abrirDialogoEstadoCalificacion,
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                side: BorderSide(
                  color: _idCitaCalificable != null
                      ? const Color(0xFFF5A623)
                      : context.paleta.colorBorde,
                ),
              ),
              icon: Icon(
                _idCitaCalificable != null ||
                        _calificacionPrevia?.tieneValoracion == true
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
                size: 18,
                color: const Color(0xFFF5A623),
              ),
              label: Text(
                _idCitaCalificable != null
                    ? (_calificacionPrevia?.tieneValoracion == true
                          ? context.tr(
                              'Actualizar calificación',
                              'Update rating',
                            )
                          : context.tr(
                              'Calificar profesional',
                              'Rate specialist',
                            ))
                    : (_calificacionPrevia?.tieneValoracion == true
                          ? context.tr(
                              'Tu calificación: ${_calificacionPrevia!.estrellas}/5',
                              'Your rating: ${_calificacionPrevia!.estrellas}/5',
                            )
                          : context.tr(
                              'Calificar profesional',
                              'Rate specialist',
                            )),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (_calificacionPrevia?.tieneValoracion == true &&
              _idCitaCalificable == null) ...[
            const SizedBox(height: 4),
            Text(
              context.tr(
                'Tu calificación registrada: ${_calificacionPrevia!.estrellas}/5 ★',
                'Your submitted rating: ${_calificacionPrevia!.estrellas}/5 ★',
              ),
              key: const Key('textoCalificacionPropiaPerfilPublico'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: context.paleta.colorSecundario,
              ),
            ),
          ],
          if (prof.aniosExperiencia != null) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: context.paleta.colorMenta,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                context.tr(
                  '${prof.aniosExperiencia} ${prof.aniosExperiencia == 1 ? "año" : "años"} de experiencia profesional',
                  '${prof.aniosExperiencia} ${prof.aniosExperiencia == 1 ? "year" : "years"} of professional experience',
                ),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: context.paleta.colorSecundario,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: const Key('botonConsultarHorariosProfesional'),
              onPressed: () => _abrirHorariosProfesional(prof),
              icon: const Icon(Icons.event_available_outlined, size: 19),
              label: Text(context.tr('Consultar horarios', 'View schedule')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirAvatarIniciales(String nombre) {
    final partes = nombre
        .replaceAll('Dra. ', '')
        .replaceAll('Dr. ', '')
        .replaceAll('Lic. ', '')
        .trim()
        .split(RegExp(r'\s+'));
    String iniciales = 'PB';
    if (partes.length >= 2 && partes[0].isNotEmpty && partes[1].isNotEmpty) {
      iniciales = '${partes[0][0]}${partes[1][0]}'.toUpperCase();
    } else if (partes.isNotEmpty && partes[0].isNotEmpty) {
      iniciales = partes[0][0].toUpperCase();
    }
    return Center(
      child: Text(
        iniciales,
        style: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: context.paleta.colorPrincipalOscuro,
        ),
      ),
    );
  }

  Widget _construirSeccionEspecialidadesYModalidad(
    Profesional prof,
    List<String> especialidades,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Icon(
                Icons.people_outline_rounded,
                size: 20,
                color: context.paleta.colorPrincipal,
              ),
              Text(
                context.tr('Modalidad de atención:', 'Care format:'),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: context.paleta.colorTexto,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: context.paleta.colorLavanda,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  TraduccionesPsicobloom.etiquetaModalidad(
                    prof.modalidad.trim().isNotEmpty
                        ? prof.modalidad.trim()
                        : 'Presencial',
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorPrincipalOscuro,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            context.tr('Especialidades acreditadas', 'Accredited specialties'),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: context.paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 8),
          if (especialidades.isEmpty)
            Text(
              context.tr(
                'El profesional aún no ha detallado especialidades específicas.',
                'The professional has not listed specific specialties yet.',
              ),
              style: TextStyle(
                fontSize: 13.5,
                color: context.paleta.colorTextoSecundario,
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: especialidades.map((esp) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: context.paleta.colorFondo,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.paleta.colorBorde),
                  ),
                  child: Text(
                    esp,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: context.paleta.colorTexto,
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _construirSeccionAcercaDe(Profesional prof) {
    final descripcion = prof.descripcion.trim();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('Presentación profesional', 'Professional summary'),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: context.paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            descripcion.isNotEmpty
                ? descripcion
                : context.tr(
                    'El profesional aún no ha registrado una descripción detallada de su enfoque terapéutico.',
                    'The professional has not added a detailed description of their therapeutic approach yet.',
                  ),
            style: TextStyle(
              fontSize: 14,
              color: descripcion.isNotEmpty
                  ? context.paleta.colorTexto
                  : context.paleta.colorTextoSecundario,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirSeccionServicios(Profesional prof) {
    final listaServicios = prof.servicios
        .split(RegExp(r'[\n,;]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr(
              'Servicios psicológicos ofrecidos',
              'Psychological services offered',
            ),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: context.paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 8),
          if (listaServicios.isEmpty)
            Text(
              context.tr(
                'Los servicios específicos de consulta aún no han sido detallados por el profesional.',
                'Specific consultation services have not been detailed by the professional yet.',
              ),
              style: TextStyle(
                fontSize: 13.5,
                color: context.paleta.colorTextoSecundario,
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: listaServicios.map((servicio) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6.0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.check_circle_outline_rounded,
                        size: 18,
                        color: context.paleta.colorSecundario,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          servicio,
                          style: TextStyle(
                            fontSize: 14,
                            color: context.paleta.colorTexto,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _construirSeccionUbicacion(Profesional prof) {
    final direccion = prof.direccionConsultorio.trim();
    final tieneCoords = prof.tieneCoordenadasValidas;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                color: context.paleta.colorPrincipal,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                context.tr('Ubicación del consultorio', 'Office location'),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: context.paleta.colorTexto,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            direccion.isNotEmpty
                ? direccion
                : (prof.modalidad == 'Virtual'
                      ? context.tr(
                          'Atención en modalidad virtual (sin consultorio físico registrado).',
                          'Online care (no physical office registered).',
                        )
                      : context.tr(
                          'Dirección exacta aún no especificada por el profesional.',
                          'Exact address not yet provided by the professional.',
                        )),
            style: TextStyle(
              fontSize: 13.5,
              color: context.paleta.colorTextoSecundario,
              height: 1.35,
            ),
          ),
          if (tieneCoords) ...[
            const SizedBox(height: 8),
            Text(
              context.tr(
                'Coordenadas: ${prof.latitud.toStringAsFixed(5)}, ${prof.longitud.toStringAsFixed(5)}',
                'Coordinates: ${prof.latitud.toStringAsFixed(5)}, ${prof.longitud.toStringAsFixed(5)}',
              ),
              style: TextStyle(
                fontSize: 12,
                color: context.paleta.colorTextoSecundario,
              ),
            ),
            if (widget.mostrarMapaInteractivo) ...[
              const SizedBox(height: 12),
              MapaConsultorioRuta(
                altura: 200,
                marcadores: [
                  MarcadorConsultorioMapa(
                    id: prof.id,
                    titulo: prof.nombre,
                    subtitulo: direccion.isNotEmpty
                        ? direccion
                        : 'Consultorio en Riobamba',
                    latitud: prof.latitud,
                    longitud: prof.longitud,
                    seleccionado: true,
                  ),
                ],
                ubicacionPaciente: _controladorRuta.ubicacionPaciente,
                rutaActiva: _controladorRuta.ruta,
              ),
            ],
            const SizedBox(height: 12),
            PanelResultadoRutaConsultorio(
              controlador: _controladorRuta,
              alSolicitarRuta: () => unawaited(_calcularRutaConsultorio()),
            ),
          ] else ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.paleta.colorFondo,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.paleta.colorBorde),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.map_outlined,
                    size: 18,
                    color: context.paleta.colorTextoSecundario,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.tr(
                        'El profesional aún no ha registrado coordenadas en el mapa.',
                        'The professional has not registered map coordinates yet.',
                      ),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: context.paleta.colorTextoSecundario,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
