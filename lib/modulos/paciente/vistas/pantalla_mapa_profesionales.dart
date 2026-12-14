import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/paciente/componentes/barra_navegacion_paciente.dart';
import 'package:boom/modulos/paciente/componentes/mapa_consultorio_ruta.dart';
import 'package:boom/modulos/paciente/componentes/panel_profesionales_area_mapa.dart';
import 'package:boom/modulos/paciente/componentes/tarjeta_profesional.dart';
import 'package:boom/modulos/paciente/controladores/controlador_ruta_consultorio.dart';
import 'package:boom/modulos/paciente/controladores/gestor_favoritos.dart';
import 'package:boom/modulos/paciente/modelos/area_mapa_profesionales.dart';
import 'package:boom/modulos/paciente/modelos/ruta_consultorio.dart';
import 'package:boom/modulos/paciente/servicios/servicio_rutas_consultorio.dart';
import 'package:boom/modulos/profesional/servicios/servicio_ubicacion_consultorio.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/repositorios/repositorio_profesionales.dart';
import 'package:boom/repositorios/repositorio_profesionales_supabase.dart';

import 'pantalla_buscar_profesionales.dart';
import 'pantalla_inicio_paciente.dart';
import 'pantalla_mis_citas_paciente.dart';
import 'pantalla_perfil_paciente.dart';
import 'pantalla_perfil_publico_profesional.dart';

/// Pantalla 7 (preliminar): Mapa de profesionales para el rol paciente.
/// Presenta el encabezado institucional, el espacio reservado para la futura
/// integracion del mapa interactivo y el listado de profesionales aprobados
/// consultados desde Supabase con acceso a su perfil publico.
class PantallaMapaProfesionales extends StatefulWidget {
  final RepositorioProfesionales? repositorio;
  final PerfilUsuario? perfilInicial;
  final ServicioSesion servicioSesion;
  final ServicioUbicacionConsultorio servicioUbicacion;
  final ServicioRutasConsultorio servicioRutas;

  const PantallaMapaProfesionales({
    super.key,
    this.repositorio,
    this.perfilInicial,
    this.servicioSesion = const ServicioSesion(),
    this.servicioUbicacion = const ServicioUbicacionConsultorio(),
    this.servicioRutas = const ServicioRutasConsultorio(),
  });

  @override
  State<PantallaMapaProfesionales> createState() =>
      _PantallaMapaProfesionalesState();
}

class _PantallaMapaProfesionalesState extends State<PantallaMapaProfesionales> {
  static const double _zoomInicialPorDefecto = 15.0;

  List<Profesional> _profesionales = const <Profesional>[];
  List<UbicacionProfesionalesMapa> _ubicacionesFisicas =
      const <UbicacionProfesionalesMapa>[];
  List<AreaMapaProfesionales> _areasMapa = const <AreaMapaProfesionales>[];
  String? _idProfesionalSeleccionadoMapa;
  String? _idAreaSeleccionadaMapa;
  double _zoomActualMapa = _zoomInicialPorDefecto;
  CoordenadaMapa? _centroObjetivoCamara;
  CoordenadaMapa? _ubicacionPacienteOpcional;
  bool _ubicacionInicialConsultada = false;
  bool _estaCargando = true;
  bool _mapaAmpliado = false;
  String? _mensajeError;
  late final ControladorRutaConsultorio _controladorRuta;

  List<Profesional> get _profesionalesConUbicacion => _profesionales
      .where((profesional) => profesional.tieneCoordenadasValidas)
      .toList(growable: false);

  CoordenadaMapa? get _ubicacionPacienteActiva {
    final ubicacionRuta = _controladorRuta.ubicacionPaciente;
    if (ubicacionRuta != null && ubicacionRuta.esValida) {
      return ubicacionRuta;
    }
    final opcional = _ubicacionPacienteOpcional;
    if (opcional != null && opcional.esValida) {
      return opcional;
    }
    return null;
  }

  Profesional? get _profesionalSeleccionadoEnMapa {
    final conUbicacion = _profesionalesConUbicacion;
    if (conUbicacion.isEmpty) return null;
    for (final p in conUbicacion) {
      if (p.id == _idProfesionalSeleccionadoMapa) return p;
    }
    if (_areasMapa.isNotEmpty && _areasMapa.first.profesionales.isNotEmpty) {
      return _areasMapa.first.profesionales.first;
    }
    return conUbicacion.first;
  }

  AreaMapaProfesionales? get _areaDelProfesionalSeleccionado {
    if (_areasMapa.isEmpty) return null;
    final seleccionado = _profesionalSeleccionadoEnMapa;
    if (seleccionado != null) {
      for (final area in _areasMapa) {
        if (area.contieneProfesional(seleccionado.id)) {
          return area;
        }
      }
    }
    for (final area in _areasMapa) {
      if (area.id == _idAreaSeleccionadaMapa) {
        return area;
      }
    }
    return _areasMapa.first;
  }

  @override
  void initState() {
    super.initState();
    _controladorRuta = ControladorRutaConsultorio(
      servicioUbicacion: widget.servicioUbicacion,
      servicioRutas: widget.servicioRutas,
    )..addListener(_actualizarVistaRuta);
    unawaited(_cargarProfesionalesDisponibles());
    unawaited(_obtenerUbicacionPacienteOpcional());
    unawaited(GestorFavoritos.instancia.cargarFavoritos());
  }

  void _actualizarVistaRuta() {
    if (!mounted) return;
    final ubicacionRuta = _controladorRuta.ubicacionPaciente;
    if (ubicacionRuta != null &&
        ubicacionRuta.esValida &&
        (_ubicacionPacienteOpcional == null ||
            _ubicacionPacienteOpcional!.latitud != ubicacionRuta.latitud ||
            _ubicacionPacienteOpcional!.longitud != ubicacionRuta.longitud)) {
      _ubicacionPacienteOpcional = ubicacionRuta;
      _recalcularAgrupacionesSinSetState();
    }
    setState(() {});
  }

  @override
  void dispose() {
    _controladorRuta.removeListener(_actualizarVistaRuta);
    _controladorRuta.dispose();
    super.dispose();
  }

  Future<void> _obtenerUbicacionPacienteOpcional() async {
    if (_ubicacionInicialConsultada) return;
    _ubicacionInicialConsultada = true;
    try {
      final resultado = await widget.servicioUbicacion.obtenerUbicacionActual();
      if (!mounted) return;
      if (resultado.estado == EstadoUbicacionDispositivo.obtenida &&
          resultado.latitud != null &&
          resultado.longitud != null) {
        final coordenada = CoordenadaMapa(
          latitud: resultado.latitud!,
          longitud: resultado.longitud!,
        );
        if (coordenada.esValida) {
          setState(() {
            _ubicacionPacienteOpcional = coordenada;
            _recalcularAgrupacionesSinSetState();
          });
        }
      }
    } catch (_) {
      // Si la ubicacion no esta disponible, el mapa muestra todas las areas sin bloquearse.
    }
  }

  void _recalcularAgrupacionesSinSetState() {
    final conUbicacion = _profesionalesConUbicacion;
    _ubicacionesFisicas = AgrupadorMapaProfesionales.agruparPorMismaUbicacion(
      conUbicacion,
    );
    _areasMapa = AgrupadorMapaProfesionales.agrupar(
      profesionales: conUbicacion,
      zoomActual: _zoomActualMapa,
      ubicacionPaciente: _ubicacionPacienteActiva,
    );
    if (_areasMapa.isEmpty) {
      _idAreaSeleccionadaMapa = null;
      return;
    }
    final seleccionado = _idProfesionalSeleccionadoMapa;
    if (seleccionado == null ||
        !conUbicacion.any((p) => p.id == seleccionado)) {
      _idProfesionalSeleccionadoMapa = _areasMapa.first.profesionales.first.id;
    }
    final areaActiva = _areasMapa
        .where(
          (area) => area.contieneProfesional(_idProfesionalSeleccionadoMapa),
        )
        .firstOrNull;
    _idAreaSeleccionadaMapa = areaActiva?.id ?? _areasMapa.first.id;
  }

  void _actualizarZoomMapa(
    double nuevoZoom, {
    VoidCallback? alActualizarDialogo,
  }) {
    if (!mounted) return;
    final zoomAcotado = nuevoZoom.clamp(10.0, 19.0).toDouble();
    if ((zoomAcotado - _zoomActualMapa).abs() < 0.25) return;
    setState(() {
      _zoomActualMapa = zoomAcotado;
      _recalcularAgrupacionesSinSetState();
    });
    alActualizarDialogo?.call();
  }

  void _acercarAreaEnMapa(
    AreaMapaProfesionales area, {
    VoidCallback? alActualizarDialogo,
  }) {
    final zoomDestino = AgrupadorMapaProfesionales.zoomSeparacionUbicaciones
        .clamp(10.0, 19.0)
        .toDouble();
    setState(() {
      _zoomActualMapa = zoomDestino;
      _centroObjetivoCamara = CoordenadaMapa(
        latitud: area.latitud,
        longitud: area.longitud,
      );
      _recalcularAgrupacionesSinSetState();
    });
    alActualizarDialogo?.call();
  }

  void _seleccionarProfesionalEnMapa(
    String idProfesional, {
    bool limpiarCentroForzado = true,
  }) {
    final yaSeleccionado = _idProfesionalSeleccionadoMapa == idProfesional;
    setState(() {
      _idProfesionalSeleccionadoMapa = idProfesional;
      if (limpiarCentroForzado) {
        _centroObjetivoCamara = null;
      }
      final areaAsociada = _areasMapa
          .where((area) => area.contieneProfesional(idProfesional))
          .firstOrNull;
      if (areaAsociada != null) {
        _idAreaSeleccionadaMapa = areaAsociada.id;
      }
    });
    if (!yaSeleccionado) {
      _controladorRuta.limpiarRuta();
    }
  }

  void _gestionarSeleccionMarcador(
    String idMarcador, {
    BuildContext? contextoPanel,
    VoidCallback? alActualizarDialogo,
    bool cerrarDialogoAlAbrirPerfil = false,
  }) {
    final area = _areasMapa.where((a) => a.id == idMarcador).firstOrNull;
    if (area == null) {
      _seleccionarProfesionalEnMapa(idMarcador);
      alActualizarDialogo?.call();
      return;
    }

    if (area.esIndividual) {
      _seleccionarProfesionalEnMapa(area.profesionales.first.id);
      alActualizarDialogo?.call();
      return;
    }

    setState(() {
      _idAreaSeleccionadaMapa = area.id;
      if (!area.contieneProfesional(_idProfesionalSeleccionadoMapa)) {
        _idProfesionalSeleccionadoMapa = area.profesionales.first.id;
        _controladorRuta.limpiarRuta();
      }
      _centroObjetivoCamara = CoordenadaMapa(
        latitud: area.latitud,
        longitud: area.longitud,
      );
    });
    alActualizarDialogo?.call();

    _abrirPanelProfesionalesArea(
      area,
      contextoPanel: contextoPanel,
      alActualizarDialogo: alActualizarDialogo,
      cerrarDialogoAlAbrirPerfil: cerrarDialogoAlAbrirPerfil,
    );
  }

  void _abrirPanelProfesionalesArea(
    AreaMapaProfesionales area, {
    BuildContext? contextoPanel,
    VoidCallback? alActualizarDialogo,
    bool cerrarDialogoAlAbrirPerfil = false,
  }) {
    final contextoObjetivo = contextoPanel ?? context;
    unawaited(
      PanelProfesionalesAreaMapa.mostrar(
        context: contextoObjetivo,
        area: area,
        idProfesionalSeleccionado: _idProfesionalSeleccionadoMapa,
        alSeleccionarProfesional: (profesional) {
          _seleccionarProfesionalEnMapa(profesional.id);
          alActualizarDialogo?.call();
        },
        alVerPerfil: (profesional) {
          _seleccionarProfesionalEnMapa(profesional.id);
          if (cerrarDialogoAlAbrirPerfil &&
              contextoPanel != null &&
              Navigator.of(contextoPanel).canPop()) {
            Navigator.of(contextoPanel).pop();
          }
          _abrirPerfilPublico(profesional);
        },
        alComoLlegar: (profesional) {
          _seleccionarProfesionalEnMapa(profesional.id);
          alActualizarDialogo?.call();
          unawaited(_calcularRutaSeleccionada());
        },
        alAcercarArea: area.agrupaMultiplesUbicaciones
            ? () => _acercarAreaEnMapa(
                area,
                alActualizarDialogo: alActualizarDialogo,
              )
            : null,
      ),
    );
  }

  Future<void> _calcularRutaSeleccionada() async {
    final seleccionado = _profesionalSeleccionadoEnMapa;
    await _controladorRuta.calcularRutaHaciaConsultorio(
      destinoLatitud: seleccionado?.latitud,
      destinoLongitud: seleccionado?.longitud,
    );
  }

  Future<void> _cargarProfesionalesDisponibles() async {
    if (!mounted) return;
    setState(() {
      _estaCargando = true;
      _mensajeError = null;
    });

    if (widget.repositorio == null && !ConfiguracionSupabase.estaConfigurado) {
      if (!mounted) return;
      setState(() {
        _profesionales = const <Profesional>[];
        _recalcularAgrupacionesSinSetState();
        _estaCargando = false;
      });
      return;
    }

    try {
      final repositorio =
          widget.repositorio ?? RepositorioProfesionalesSupabase();
      final resultados = await repositorio.obtenerProfesionales();
      if (!mounted) return;
      setState(() {
        _profesionales = resultados;
        _recalcularAgrupacionesSinSetState();
        _estaCargando = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _estaCargando = false;
        _mensajeError =
            'No pudimos cargar los profesionales disponibles en este momento. '
            'Por favor, verifica tu conexión e inténtalo nuevamente.';
      });
    }
  }

  void _alternarFavorito(Profesional profesional) {
    unawaited(alternarFavoritoConAviso(context, profesional: profesional));
  }

  void _mostrarMensajeInformativo(String mensaje) {
    if (!mounted) return;
    AvisoTemporalBloom.mostrarInformacion(context, mensaje: mensaje);
  }

  void _gestionarCambioPestana(int nuevoIndice) {
    if (nuevoIndice == 2) return; // Ya estamos en Mapa

    switch (nuevoIndice) {
      case 0:
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (context) => PantallaInicioPaciente(
                perfilInicial: widget.perfilInicial,
                servicioSesion: widget.servicioSesion,
                repositorio: widget.repositorio,
              ),
            ),
          );
        }
        break;
      case 1:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (context) =>
                PantallaBuscarProfesionales(repositorio: widget.repositorio),
          ),
        );
        break;
      case 3:
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (context) => PantallaMisCitasPaciente(
              repositorio: widget.repositorio,
              perfilInicial: widget.perfilInicial,
              servicioSesion: widget.servicioSesion,
            ),
          ),
        );
        break;
      case 4:
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (context) => PantallaPerfilPaciente(
              perfilInicial: widget.perfilInicial,
              servicioSesion: widget.servicioSesion,
            ),
          ),
        );
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TemaPsicobloom.colorFondo,
      bottomNavigationBar: BarraNavegacionPaciente(
        indiceSeleccionado: 2,
        alCambiarPestana: _gestionarCambioPestana,
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: ContenedorRecargaBloom(
            alRecargar: _cargarProfesionalesDisponibles,
            child: SingleChildScrollView(
              physics: ContenedorRecargaBloom.fisicaDesplazamiento,
              padding: const EdgeInsets.symmetric(
                horizontal: 20.0,
                vertical: 16.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _construirCabeceraSuperior(),
                  const SizedBox(height: 18),
                  _construirEncabezadoPantalla(),
                  const SizedBox(height: 18),
                  _construirAreaPreliminarMapa(),
                  const SizedBox(height: 22),
                  _construirEncabezadoSeccionProfesionales(),
                  const SizedBox(height: 12),
                  _construirContenidoProfesionales(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Barra superior institucional con logo de PsicoBloom y campana de notificaciones.
  Widget _construirCabeceraSuperior() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: TemaPsicobloom.colorSuperficie,
                shape: BoxShape.circle,
                border: Border.all(
                  color: TemaPsicobloom.colorBorde,
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: TemaPsicobloom.colorPrincipal.withValues(
                      alpha: 0.08,
                    ),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/imagenes/icono_psicobloom.png',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.local_florist_rounded,
                    color: TemaPsicobloom.colorPrincipal,
                    size: 20,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'PsicoBloom',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: TemaPsicobloom.colorPrincipalOscuro,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
        Stack(
          children: [
            IconButton(
              icon: const Icon(
                Icons.notifications_none_rounded,
                color: TemaPsicobloom.colorTexto,
                size: 24,
              ),
              tooltip: 'Notificaciones',
              onPressed: () {
                _mostrarMensajeInformativo('No tienes nuevas notificaciones.');
              },
            ),
            Positioned(
              top: 10,
              right: 12,
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: TemaPsicobloom.colorPrincipal,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// A. Banner ilustrado con la mascota de PsicoBloom, mapa y paisaje de Riobamba.
  Widget _construirEncabezadoPantalla() {
    return Container(
      key: const Key('bannerMapaProfesionales'),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F1FC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: TemaPsicobloom.colorBorde.withValues(alpha: 0.8),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: TemaPsicobloom.colorPrincipal.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 150),
              child: AspectRatio(
                aspectRatio: 890 / 330,
                child: Image.asset(
                  'assets/imagenes/banner_mapa_profesionales.jpg',
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14.0, vertical: 9.0),
              child: Text(
                'Encuentra atención cerca de ti',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: TemaPsicobloom.colorPrincipalOscuro,
                  letterSpacing: -0.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _abrirPerfilPublico(Profesional profesional) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PantallaPerfilPublicoProfesional(
          profesional: profesional,
          servicioUbicacion: widget.servicioUbicacion,
          servicioRutas: widget.servicioRutas,
        ),
      ),
    );
  }

  List<MarcadorConsultorioMapa> _construirMarcadoresMapa() {
    final seleccionado = _profesionalSeleccionadoEnMapa;
    return _areasMapa
        .map((area) {
          if (area.esIndividual) {
            final prof = area.profesionales.first;
            return MarcadorConsultorioMapa(
              id: area.id,
              titulo: prof.nombre,
              subtitulo: prof.direccionConsultorio.trim().isNotEmpty
                  ? prof.direccionConsultorio.trim()
                  : prof.especialidad,
              latitud: prof.latitud,
              longitud: prof.longitud,
              fotoUrl: prof.fotoUrl,
              seleccionado: prof.id == seleccionado?.id,
              cantidadProfesionales: 1,
              cantidadUbicaciones: 1,
              agrupaMultiplesUbicaciones: false,
            );
          }

          final estaSeleccionada =
              area.id == _idAreaSeleccionadaMapa ||
              area.contieneProfesional(seleccionado?.id);
          return MarcadorConsultorioMapa(
            id: area.id,
            titulo: area.titulo,
            subtitulo: area.resumenConteo,
            latitud: area.latitud,
            longitud: area.longitud,
            seleccionado: estaSeleccionada,
            cantidadProfesionales: area.cantidadProfesionales,
            cantidadUbicaciones: area.cantidadUbicaciones,
            agrupaMultiplesUbicaciones: area.agrupaMultiplesUbicaciones,
          );
        })
        .toList(growable: false);
  }

  Future<void> _abrirMapaAmpliado() async {
    if (_mapaAmpliado) return;
    setState(() {
      _mapaAmpliado = true;
    });

    try {
      await showDialog<void>(
        context: context,
        useSafeArea: true,
        barrierDismissible: true,
        builder: (dialogContext) => Dialog.fullscreen(
          key: const Key('vistaMapaAmpliado'),
          child: StatefulBuilder(
            builder: (context, setStateDialog) {
              return ListenableBuilder(
                listenable: _controladorRuta,
                builder: (context, _) {
                  final seleccionado = _profesionalSeleccionadoEnMapa;
                  final ruta = _controladorRuta.ruta;
                  final mensajeRuta = _controladorRuta.mensajeEstado;
                  final mostrarBarraRuta =
                      _controladorRuta.estaCalculando ||
                      (ruta != null &&
                          _controladorRuta.estado ==
                              EstadoCalculoRuta.rutaObtenida) ||
                      (mensajeRuta != null && mensajeRuta.isNotEmpty);

                  return Scaffold(
                    backgroundColor: TemaPsicobloom.colorFondo,
                    body: SafeArea(
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: const BoxDecoration(
                              color: TemaPsicobloom.colorSuperficie,
                              border: Border(
                                bottom: BorderSide(
                                  color: TemaPsicobloom.colorBorde,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.map_outlined,
                                  color: TemaPsicobloom.colorPrincipal,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Mapa de consultorios',
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.bold,
                                          color: TemaPsicobloom.colorTexto,
                                        ),
                                      ),
                                      if (seleccionado != null)
                                        Text(
                                          seleccionado.nombre,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: TemaPsicobloom
                                                .colorTextoSecundario,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                TextButton.icon(
                                  key: const Key('botonCerrarMapaAmpliado'),
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(),
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Cerrar'),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: LayoutBuilder(
                                builder: (_, restricciones) =>
                                    MapaConsultorioRuta(
                                      altura: restricciones.maxHeight,
                                      zoomInicial: _zoomActualMapa,
                                      centroInicial: _centroObjetivoCamara,
                                      marcadores: _construirMarcadoresMapa(),
                                      ubicacionPaciente:
                                          _ubicacionPacienteActiva,
                                      rutaActiva: ruta,
                                      alCambiarZoom: (nuevoZoom) =>
                                          _actualizarZoomMapa(
                                            nuevoZoom,
                                            alActualizarDialogo: () =>
                                                setStateDialog(() {}),
                                          ),
                                      alSeleccionarMarcador: (id) {
                                        _gestionarSeleccionMarcador(
                                          id,
                                          contextoPanel: dialogContext,
                                          alActualizarDialogo: () =>
                                              setStateDialog(() {}),
                                          cerrarDialogoAlAbrirPerfil: true,
                                        );
                                      },
                                    ),
                              ),
                            ),
                          ),
                          if (mostrarBarraRuta)
                            _construirBarraRutaMapaAmpliado(
                              ruta: ruta,
                              mensajeRuta: mensajeRuta,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _mapaAmpliado = false;
        });
      }
    }
  }

  Widget _construirBarraRutaMapaAmpliado({
    required RutaConsultorio? ruta,
    required String? mensajeRuta,
  }) {
    return Container(
      key: const Key('panelRutaMapaAmpliado'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: const BoxDecoration(
        color: TemaPsicobloom.colorSuperficie,
        border: Border(top: BorderSide(color: TemaPsicobloom.colorBorde)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final medio in MedioTransporte.values)
                ChoiceChip(
                  key: Key('transporteAmpliado_${medio.valorApi}'),
                  selectedColor: TemaPsicobloom.colorPrincipal,
                  backgroundColor: medio == MedioTransporte.auto
                      ? TemaPsicobloom.colorMenta.withValues(alpha: 0.6)
                      : TemaPsicobloom.colorLavanda.withValues(alpha: 0.6),
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _controladorRuta.medioTransporte == medio
                        ? Colors.white
                        : TemaPsicobloom.colorTexto,
                  ),
                  avatar: Icon(
                    medio == MedioTransporte.auto
                        ? Icons.directions_car_outlined
                        : Icons.directions_walk,
                    size: 16,
                    color: _controladorRuta.medioTransporte == medio
                        ? Colors.white
                        : TemaPsicobloom.colorTexto,
                  ),
                  label: Text(medio.etiqueta),
                  selected: _controladorRuta.medioTransporte == medio,
                  onSelected: _controladorRuta.estaCalculando
                      ? null
                      : (_) {
                          if (_controladorRuta.cambiarMedioTransporte(medio)) {
                            unawaited(_calcularRutaSeleccionada());
                          }
                        },
                ),
            ],
          ),
          if (_controladorRuta.estaCalculando) ...[
            const SizedBox(height: 8),
            const Row(
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: TemaPsicobloom.colorPrincipal,
                  ),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Calculando ruta hacia el consultorio...',
                    style: TextStyle(
                      fontSize: 13,
                      color: TemaPsicobloom.colorTextoSecundario,
                    ),
                  ),
                ),
              ],
            ),
          ] else if (ruta != null &&
              _controladorRuta.estado == EstadoCalculoRuta.rutaObtenida) ...[
            const SizedBox(height: 8),
            Container(
              key: const Key('resumenRutaMapaAmpliado'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: TemaPsicobloom.colorLavanda.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: TemaPsicobloom.colorPrincipal.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    ruta.medioTransporte == MedioTransporte.auto
                        ? Icons.directions_car_rounded
                        : Icons.directions_walk_rounded,
                    color: TemaPsicobloom.colorPrincipal,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${ruta.medioTransporte.etiqueta} · ${ruta.tiempoEstimadoTexto}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: TemaPsicobloom.colorTexto,
                          ),
                        ),
                        Text(
                          'Recorrido: ${ruta.distanciaTexto}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: TemaPsicobloom.colorTextoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ] else if (mensajeRuta != null && mensajeRuta.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              key: const Key('avisoErrorRutaMapaAmpliado'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: TemaPsicobloom.colorFondoAdvertencia,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: TemaPsicobloom.colorAdvertencia.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                mensajeRuta,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: TemaPsicobloom.colorTexto,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// B. Mapa de consultorios de profesionales en Riobamba con agrupacion por areas y calculo de ruta vial.
  Widget _construirAreaPreliminarMapa() {
    final conUbicacion = _profesionalesConUbicacion;
    final areas = _areasMapa;
    final seleccionado = _profesionalSeleccionadoEnMapa;
    final areaSeleccionada = _areaDelProfesionalSeleccionado;
    final marcadores = _construirMarcadoresMapa();
    final tamanoPantalla = MediaQuery.sizeOf(context);
    final alturaMapa = (tamanoPantalla.height * 0.36).clamp(250.0, 360.0);
    final escalaTexto = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 1.35);
    final alturaTarjetasSelector = (82.0 * escalaTexto).clamp(82.0, 112.0);
    final anchoMaximoTarjetaArea = (tamanoPantalla.width - 84.0).clamp(
      220.0,
      286.0,
    );
    final anchoMaximoTarjetaIndividual = (tamanoPantalla.width - 104.0).clamp(
      185.0,
      236.0,
    );
    final totalUbicaciones = _ubicacionesFisicas.length;
    final textoConteoMapa = conUbicacion.isEmpty
        ? 'Sin ubicaciones registradas aún'
        : '${conUbicacion.length} ${conUbicacion.length == 1 ? "profesional" : "profesionales"} · '
              '$totalUbicaciones ${totalUbicaciones == 1 ? "ubicación" : "ubicaciones"}';

    return Container(
      key: const Key('areaPreliminarMapa'),
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 14.0),
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorSuperficie,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: TemaPsicobloom.colorBorde, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: TemaPsicobloom.colorPrincipal.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: TemaPsicobloom.colorMenta,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Riobamba, Ecuador',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: TemaPsicobloom.colorSecundario,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  textoConteoMapa,
                  key: const Key('textoConteoUbicacionesMapa'),
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: TemaPsicobloom.colorTextoSecundario,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_mapaAmpliado)
            SizedBox(height: alturaMapa)
          else
            MapaConsultorioRuta(
              altura: alturaMapa,
              zoomInicial: _zoomActualMapa,
              centroInicial: _centroObjetivoCamara,
              marcadores: marcadores,
              ubicacionPaciente: _ubicacionPacienteActiva,
              rutaActiva: _controladorRuta.ruta,
              alCambiarZoom: _actualizarZoomMapa,
              alSeleccionarMarcador: _gestionarSeleccionMarcador,
              alAmpliar: () => unawaited(_abrirMapaAmpliado()),
            ),
          if (areas.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              areas.any((a) => a.esAgrupada)
                  ? 'Áreas y consultorios en el mapa'
                  : 'Selecciona un profesional',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: TemaPsicobloom.colorTextoSecundario,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: alturaTarjetasSelector,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: areas.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, indice) {
                  final area = areas[indice];
                  if (area.esIndividual) {
                    final prof = area.profesionales.first;
                    final activo = prof.id == seleccionado?.id;
                    return _construirTarjetaSelectorIndividual(
                      profesional: prof,
                      distanciaTexto: area.distanciaAproximadaTexto,
                      activo: activo,
                      anchoMaximo: anchoMaximoTarjetaIndividual,
                    );
                  }
                  final activa = area.id == areaSeleccionada?.id;
                  return _construirTarjetaSelectorArea(
                    area: area,
                    activa: activa,
                    anchoMaximo: anchoMaximoTarjetaArea,
                  );
                },
              ),
            ),
          ],
          if (seleccionado != null) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('tarjetaProfesionalSeleccionadoMapa'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: TemaPsicobloom.colorFondo,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TemaPsicobloom.colorBorde),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AvatarFotoProfesional(
                        nombre: seleccionado.nombre,
                        fotoUrl: seleccionado.fotoUrl,
                        diametro: 52,
                        colorBorde: TemaPsicobloom.colorPrincipal,
                        anchoBorde: 2.0,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              seleccionado.nombre,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.bold,
                                color: TemaPsicobloom.colorTexto,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              seleccionado.especialidades.isNotEmpty
                                  ? seleccionado.especialidades.join(', ')
                                  : seleccionado.especialidad,
                              style: const TextStyle(
                                fontSize: 13,
                                color: TemaPsicobloom.colorTextoSecundario,
                              ),
                            ),
                            if (seleccionado.direccionConsultorio
                                .trim()
                                .isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(top: 2),
                                    child: Icon(
                                      Icons.location_on_outlined,
                                      size: 14,
                                      color: TemaPsicobloom.colorPrincipal,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      seleccionado.direccionConsultorio.trim(),
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color:
                                            TemaPsicobloom.colorTextoSecundario,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (areaSeleccionada != null &&
                      areaSeleccionada.esAgrupada) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const Key('botonVerTodosProfesionalesArea'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () =>
                            _abrirPanelProfesionalesArea(areaSeleccionada),
                        icon: const Icon(Icons.groups_2_outlined, size: 17),
                        label: Text(
                          'Ver los ${areaSeleccionada.cantidadProfesionales} profesionales de esta área',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  PanelResultadoRutaConsultorio(
                    claveBotonCalcular: const Key('botonCalcularRutaMapa'),
                    controlador: _controladorRuta,
                    alSolicitarRuta: () =>
                        unawaited(_calcularRutaSeleccionada()),
                    alVerPerfil: () => _abrirPerfilPublico(seleccionado),
                  ),
                ],
              ),
            ),
          ] else ...[
            const SizedBox(height: 10),
            const Text(
              'Cuando los profesionales aprobados registren las coordenadas de su consultorio, podrás seleccionarlos en el mapa y calcular cómo llegar.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: TemaPsicobloom.colorTextoSecundario,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirTarjetaSelectorIndividual({
    required Profesional profesional,
    required String? distanciaTexto,
    required bool activo,
    required double anchoMaximo,
  }) {
    return InkWell(
      key: Key('tarjetaSelectorMapa_${profesional.id}'),
      borderRadius: BorderRadius.circular(14),
      onTap: () => _seleccionarProfesionalEnMapa(profesional.id),
      child: Container(
        constraints: BoxConstraints(minWidth: 168, maxWidth: anchoMaximo),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: activo
              ? TemaPsicobloom.colorLavanda.withValues(alpha: 0.55)
              : TemaPsicobloom.colorFondo,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: activo
                ? TemaPsicobloom.colorPrincipal
                : TemaPsicobloom.colorBorde,
            width: activo ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          children: [
            AvatarFotoProfesional(
              nombre: profesional.nombre,
              fotoUrl: profesional.fotoUrl,
              diametro: 38,
              colorBorde: activo
                  ? TemaPsicobloom.colorPrincipal
                  : TemaPsicobloom.colorBorde,
              anchoBorde: activo ? 2.0 : 1.2,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profesional.nombre,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: activo ? FontWeight.bold : FontWeight.w600,
                      color: TemaPsicobloom.colorTexto,
                      height: 1.2,
                    ),
                  ),
                  if (distanciaTexto != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      distanciaTexto,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        height: 1.2,
                        color: TemaPsicobloom.colorTextoSecundario,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _construirTarjetaSelectorArea({
    required AreaMapaProfesionales area,
    required bool activa,
    required double anchoMaximo,
  }) {
    final distancia = area.distanciaAproximadaTexto;
    final subtitulo = distancia != null
        ? '${area.resumenConteo} · $distancia'
        : area.resumenConteo;

    return InkWell(
      key: Key('tarjetaSelectorAreaMapa_${area.id}'),
      borderRadius: BorderRadius.circular(14),
      onTap: () => _gestionarSeleccionMarcador(area.id),
      child: Container(
        constraints: BoxConstraints(minWidth: 195, maxWidth: anchoMaximo),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: activa
              ? TemaPsicobloom.colorLavanda.withValues(alpha: 0.6)
              : TemaPsicobloom.colorFondo,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: activa
                ? TemaPsicobloom.colorPrincipal
                : TemaPsicobloom.colorBorde,
            width: activa ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: area.agrupaMultiplesUbicaciones
                    ? TemaPsicobloom.colorPrincipalOscuro
                    : TemaPsicobloom.colorPrincipal,
              ),
              child: Text(
                '${area.cantidadProfesionales}',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    area.titulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: activa ? FontWeight.bold : FontWeight.w600,
                      color: TemaPsicobloom.colorTexto,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      height: 1.2,
                      color: TemaPsicobloom.colorTextoSecundario,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// C. Encabezado de la seccion de profesionales disponibles.
  Widget _construirEncabezadoSeccionProfesionales() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Expanded(
          child: Text(
            'Profesionales disponibles',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: TemaPsicobloom.colorTexto,
              letterSpacing: -0.2,
            ),
          ),
        ),
        if (!_estaCargando && _mensajeError == null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: TemaPsicobloom.colorLavanda,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${_profesionales.length}',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: TemaPsicobloom.colorPrincipalOscuro,
              ),
            ),
          ),
      ],
    );
  }

  /// Contenido dinamico segun el estado de la consulta a Supabase.
  Widget _construirContenidoProfesionales() {
    if (_estaCargando) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 18),
        decoration: BoxDecoration(
          color: TemaPsicobloom.colorSuperficie,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: TemaPsicobloom.colorBorde),
        ),
        child: const Column(
          children: [
            CircularProgressIndicator(color: TemaPsicobloom.colorPrincipal),
            SizedBox(height: 14),
            Text(
              'Cargando profesionales disponibles en Riobamba...',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: TemaPsicobloom.colorTextoSecundario,
              ),
            ),
          ],
        ),
      );
    }

    if (_mensajeError != null) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: TemaPsicobloom.colorFondoError,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: TemaPsicobloom.colorError.withValues(alpha: 0.3),
          ),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: TemaPsicobloom.colorError,
              size: 28,
            ),
            const SizedBox(height: 8),
            Text(
              _mensajeError!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                color: TemaPsicobloom.colorError,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _cargarProfesionalesDisponibles,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }

    if (_profesionales.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        decoration: BoxDecoration(
          color: TemaPsicobloom.colorSuperficie,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: TemaPsicobloom.colorBorde),
        ),
        child: const Column(
          children: [
            Icon(
              Icons.person_search_outlined,
              color: TemaPsicobloom.colorPrincipal,
              size: 34,
            ),
            SizedBox(height: 10),
            Text(
              'No hay profesionales aprobados disponibles',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: TemaPsicobloom.colorTexto,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'En cuanto se habiliten perfiles profesionales y sus consultorios en Riobamba, aparecerán listados en esta sección.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: TemaPsicobloom.colorTextoSecundario,
                height: 1.35,
              ),
            ),
          ],
        ),
      );
    }

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        GestorFavoritos.instancia.favoritos,
        GestorFavoritos.instancia.enProceso,
      ]),
      builder: (context, child) {
        return Column(
          children: _profesionales.map((profesional) {
            final esFavorito = GestorFavoritos.instancia.esFavoritoProfesional(
              profesional,
            );
            final estaProcesando = GestorFavoritos.instancia.estaProcesando(
              profesional.id,
              idAlterno: profesional.idProfesionalEfectivo,
            );

            return Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: TarjetaProfesional(
                profesional: profesional,
                esFavorito: esFavorito,
                estaProcesandoFavorito: estaProcesando,
                mostrarDireccionConsultorio: true,
                mostrarEtiquetaDisponibilidad: false,
                disenoCompactoInicio: true,
                alAlternarFavorito: () => _alternarFavorito(profesional),
                alVerPerfil: () => _abrirPerfilPublico(profesional),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
