import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/paciente/componentes/barra_navegacion_paciente.dart';
import 'package:boom/modulos/paciente/componentes/mapa_consultorio_ruta.dart';
import 'package:boom/modulos/paciente/componentes/panel_profesionales_area_mapa.dart';
import 'package:boom/modulos/paciente/componentes/resumen_calificacion_profesional.dart';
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
import 'package:boom/nucleo/servicios/servicio_geoapify.dart';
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
  final ServicioGeoapify servicioGeoapify;
  final TileProvider? proveedorTeselas;

  const PantallaMapaProfesionales({
    super.key,
    this.repositorio,
    this.perfilInicial,
    this.servicioSesion = const ServicioSesion(),
    this.servicioUbicacion = const ServicioUbicacionConsultorio(),
    this.servicioRutas = const ServicioRutasConsultorio(),
    this.servicioGeoapify = const ServicioGeoapify(),
    this.proveedorTeselas,
  });

  @override
  State<PantallaMapaProfesionales> createState() =>
      _PantallaMapaProfesionalesState();
}

enum _OpcionAccionMapa { cercaDeMi, seleccionarEnMapa, verTodos }

class _PantallaMapaProfesionalesState extends State<PantallaMapaProfesionales> {
  static const double _zoomInicialPorDefecto = 15.0;
  static const CoordenadaMapa _centroRiobamba = CoordenadaMapa(
    latitud: ServicioUbicacionConsultorio.latitudReferenciaRiobamba,
    longitud: ServicioUbicacionConsultorio.longitudReferenciaRiobamba,
  );

  List<Profesional> _profesionales = const <Profesional>[];
  List<AreaMapaProfesionales> _areasMapa = const <AreaMapaProfesionales>[];
  String? _idProfesionalSeleccionadoMapa;
  String? _idAreaSeleccionadaMapa;
  double _zoomActualMapa = _zoomInicialPorDefecto;
  CoordenadaMapa? _centroObjetivoCamara = _centroRiobamba;
  int _versionEncuadreCamara = 0;
  CoordenadaMapa? _ultimoCentroAcercado;
  CoordenadaMapa? _ubicacionPacienteOpcional;
  EstadoUbicacionDispositivo? _estadoPermisoUbicacion;
  CoordenadaMapa? _puntoBusqueda;
  String? _etiquetaPuntoBusqueda;
  LimitesZonaMapa? _limitesVisiblesActuales;
  CoordenadaMapa? _centroBusquedaRadioActivo;
  ResultadoBusquedaRadioMapa? _resultadoBusquedaRadio;
  bool _elegirPuntoEnMapa = false;
  bool _zonaPendienteAplicar = false;
  bool _usuarioInteractuoMapa = false;
  bool _centradoInicialAutomaticoAplicado = false;
  bool _obteniendoUbicacionInicial = true;
  bool _solicitoCentrarCercaDeMiPendiente = false;
  bool _ubicacionInicialConsultada = false;
  bool _esBusquedaCercaDeMi = false;
  bool _mostrarFranjaResultados = false;
  bool _encuadrarTodosAlVerTodos = false;
  _OpcionAccionMapa? _opcionSeleccionadaMapa;
  VoidCallback? _refrescarDialogoAbierto;
  bool _estaCargando = true;
  bool _mapaAmpliado = false;
  String? _mensajeError;
  late final ControladorRutaConsultorio _controladorRuta;
  late final TextEditingController _controladorDireccion;
  Timer? _temporizadorDebounceDireccion;
  int _consultaDireccionSeq = 0;
  bool _buscandoDireccion = false;
  String? _errorBusquedaDireccion;
  bool _sinResultadosDireccion = false;
  List<DireccionGeoapify> _sugerenciasDireccion = const <DireccionGeoapify>[];

  bool get _modoBusquedaPorRadio => _centroBusquedaRadioActivo != null;

  bool get _mostrandoAlternativaExterior =>
      _resultadoBusquedaRadio?.esAlternativaExterior == true;

  List<Profesional> get _profesionalesConUbicacion => _profesionales
      .where(
        (profesional) =>
            profesional.estaDisponible &&
            profesional.tieneCoordenadasValidas &&
            AgrupadorMapaProfesionales.estaDentroDeRiobamba(
              profesional.latitud,
              profesional.longitud,
            ),
      )
      .toList(growable: false);

  List<Profesional> get _profesionalesVisiblesEnMapa {
    final resultadoRadio = _resultadoBusquedaRadio;
    if (_modoBusquedaPorRadio && resultadoRadio != null) {
      return resultadoRadio.profesionales;
    }
    return _profesionalesConUbicacion;
  }

  CoordenadaMapa? get _puntoBusquedaVisibleEnMapa {
    if (_puntoBusqueda != null && _puntoBusqueda!.esValida) {
      return _puntoBusqueda;
    }
    final centroRadio = _centroBusquedaRadioActivo;
    if (centroRadio != null && centroRadio.esValida) {
      final gps = _ubicacionPacienteActiva;
      final coincideConGps =
          gps != null &&
          (centroRadio.latitud - gps.latitud).abs() < 1e-6 &&
          (centroRadio.longitud - gps.longitud).abs() < 1e-6;
      if (!coincideConGps) {
        return centroRadio;
      }
    }
    return null;
  }

  CoordenadaMapa? get _centroCirculoRadioVisible {
    final resultado = _resultadoBusquedaRadio;
    if (resultado == null || resultado.radioEfectivoMetros == null) {
      return null;
    }
    return resultado.puntoReferencia.esValida
        ? resultado.puntoReferencia
        : null;
  }

  double? get _radioCirculoVisibleMetros =>
      _resultadoBusquedaRadio?.radioEfectivoMetros;

  List<CoordenadaMapa> get _puntosEncuadreAlternativa {
    final resultado = _resultadoBusquedaRadio;
    if (resultado != null &&
        resultado.esAlternativaExterior &&
        resultado.resultados.isNotEmpty &&
        resultado.puntoReferencia.esValida) {
      return <CoordenadaMapa>[
        resultado.puntoReferencia,
        for (final cercano in resultado.resultados)
          CoordenadaMapa(
            latitud: cercano.profesional.latitud,
            longitud: cercano.profesional.longitud,
          ),
      ];
    }
    if (_encuadrarTodosAlVerTodos &&
        !_modoBusquedaPorRadio &&
        _areasMapa.length >= 2) {
      return <CoordenadaMapa>[
        for (final area in _areasMapa)
          CoordenadaMapa(latitud: area.latitud, longitud: area.longitud),
      ];
    }
    return const <CoordenadaMapa>[];
  }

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
    final buscado = _idProfesionalSeleccionadoMapa;
    if (buscado == null || buscado.isEmpty) return null;
    for (final p in _profesionalesVisiblesEnMapa) {
      if (p.id == buscado) return p;
    }
    return null;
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
    if (_idAreaSeleccionadaMapa != null) {
      for (final area in _areasMapa) {
        if (area.id == _idAreaSeleccionadaMapa) {
          return area;
        }
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _controladorDireccion = TextEditingController();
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
      _estadoPermisoUbicacion = EstadoUbicacionDispositivo.obtenida;
      _centradoInicialAutomaticoAplicado = true;
      _recalcularAgrupacionesSinSetState();
    }
    setState(() {});
  }

  void _marcarInteraccionUsuario() {
    _usuarioInteractuoMapa = true;
    _solicitoCentrarCercaDeMiPendiente = false;
  }

  @override
  void dispose() {
    _refrescarDialogoAbierto = null;
    _temporizadorDebounceDireccion?.cancel();
    _controladorDireccion.dispose();
    _controladorRuta.removeListener(_actualizarVistaRuta);
    _controladorRuta.dispose();
    super.dispose();
  }

  Future<void> _obtenerUbicacionPacienteOpcional() async {
    if (_ubicacionInicialConsultada) return;
    _ubicacionInicialConsultada = true;
    if (!_obteniendoUbicacionInicial) {
      setState(() {
        _obteniendoUbicacionInicial = true;
      });
    }
    try {
      final resultado = await widget.servicioUbicacion.obtenerUbicacionActual();
      if (!mounted) return;
      _estadoPermisoUbicacion = resultado.estado;
      CoordenadaMapa? coordenadaValida;
      if (resultado.estado == EstadoUbicacionDispositivo.obtenida &&
          resultado.latitud != null &&
          resultado.longitud != null) {
        final coordenada = CoordenadaMapa(
          latitud: resultado.latitud!,
          longitud: resultado.longitud!,
        );
        if (coordenada.esValida) {
          coordenadaValida = coordenada;
        }
      }
      setState(() {
        _obteniendoUbicacionInicial = false;
        if (coordenadaValida != null) {
          _ubicacionPacienteOpcional = coordenadaValida;
          final solicitabaCercaDeMi = _solicitoCentrarCercaDeMiPendiente;
          final puedeCentrarAutomaticamente =
              !_centradoInicialAutomaticoAplicado &&
              !_usuarioInteractuoMapa &&
              _puntoBusqueda == null &&
              _centroBusquedaRadioActivo == null &&
              _idProfesionalSeleccionadoMapa == null &&
              _idAreaSeleccionadaMapa == null &&
              !_elegirPuntoEnMapa;
          if (solicitabaCercaDeMi) {
            _centradoInicialAutomaticoAplicado = true;
            _solicitoCentrarCercaDeMiPendiente = false;
            _esBusquedaCercaDeMi = true;
            _mostrarFranjaResultados = true;
            _opcionSeleccionadaMapa = _OpcionAccionMapa.cercaDeMi;
            _marcarInteraccionUsuario();
            _aplicarBusquedaPorRadioSinSetState(
              referencia: coordenadaValida,
              actualizarPuntoBusqueda: false,
            );
          } else if (puedeCentrarAutomaticamente) {
            _centradoInicialAutomaticoAplicado = true;
            _centroObjetivoCamara = coordenadaValida;
            _versionEncuadreCamara++;
            _recalcularAgrupacionesSinSetState();
          } else {
            _recalcularAgrupacionesSinSetState();
          }
        } else if (_solicitoCentrarCercaDeMiPendiente) {
          _solicitoCentrarCercaDeMiPendiente = false;
          _mostrarFranjaResultados = false;
          _opcionSeleccionadaMapa = null;
          _limpiarFiltroSinSeleccion();
        }
      });
      _refrescarDialogoAbierto?.call();
    } catch (_) {
      if (!mounted) return;
      final habiaSolicitudCercaDeMi = _solicitoCentrarCercaDeMiPendiente;
      setState(() {
        _estadoPermisoUbicacion = EstadoUbicacionDispositivo.errorLectura;
        _obteniendoUbicacionInicial = false;
        if (habiaSolicitudCercaDeMi) {
          _solicitoCentrarCercaDeMiPendiente = false;
          _mostrarFranjaResultados = false;
          _opcionSeleccionadaMapa = null;
          _limpiarFiltroSinSeleccion();
        }
      });
      _refrescarDialogoAbierto?.call();
    }
  }

  void _limpiarFiltroSinSeleccion() {
    _puntoBusqueda = null;
    _etiquetaPuntoBusqueda = null;
    _centroBusquedaRadioActivo = null;
    _resultadoBusquedaRadio = null;
    _esBusquedaCercaDeMi = false;
    _elegirPuntoEnMapa = false;
    _zonaPendienteAplicar = false;
    _recalcularAgrupacionesSinSetState();
  }

  void _alPulsarCercaDeMi({VoidCallback? alActualizarDialogo}) {
    final ubicacion = _ubicacionPacienteActiva;
    if (ubicacion == null) {
      if (_obteniendoUbicacionInicial) {
        _solicitoCentrarCercaDeMiPendiente = true;
        setState(() {
          _opcionSeleccionadaMapa = _OpcionAccionMapa.cercaDeMi;
        });
        alActualizarDialogo?.call();
        AvisoTemporalBloom.mostrarInformacion(
          context,
          mensaje: 'Buscando tu ubicación…',
        );
        return;
      }
      setState(() {
        _mostrarFranjaResultados = false;
        _opcionSeleccionadaMapa = null;
        _limpiarFiltroSinSeleccion();
      });
      alActualizarDialogo?.call();
      final mensaje = switch (_estadoPermisoUbicacion) {
        EstadoUbicacionDispositivo.permisoRechazado ||
        EstadoUbicacionDispositivo.permisoRechazadoPermanente => 'No tenemos permiso de ubicación. Busca por dirección o elige una zona en el mapa.',
        EstadoUbicacionDispositivo.servicioDesactivado => 'El GPS está desactivado. Puedes buscar por dirección o elegir una zona en el mapa.',
        _ => 'No pudimos obtener tu ubicación actual. Busca por dirección o elige una zona en el mapa.',
      };
      AvisoTemporalBloom.mostrarInformacion(context, mensaje: mensaje);
      return;
    }

    _temporizadorDebounceDireccion?.cancel();
    _consultaDireccionSeq++;
    _controladorDireccion.clear();
    _marcarInteraccionUsuario();
    _centradoInicialAutomaticoAplicado = true;
    setState(() {
      _mostrarFranjaResultados = true;
      _opcionSeleccionadaMapa = _OpcionAccionMapa.cercaDeMi;
      _sugerenciasDireccion = const <DireccionGeoapify>[];
      _errorBusquedaDireccion = null;
      _sinResultadosDireccion = false;
      _buscandoDireccion = false;
      _aplicarBusquedaPorRadioSinSetState(
        referencia: ubicacion,
        actualizarPuntoBusqueda: false,
      );
    });
    alActualizarDialogo?.call();
  }

  void _alCambiarTextoDireccion(String valor) {
    _temporizadorDebounceDireccion?.cancel();
    _consultaDireccionSeq++;
    final texto = valor.trim();
    if (texto.isNotEmpty) {
      _marcarInteraccionUsuario();
    }
    if (texto.isEmpty) {
      setState(() {
        _sugerenciasDireccion = const <DireccionGeoapify>[];
        _errorBusquedaDireccion = null;
        _sinResultadosDireccion = false;
        _buscandoDireccion = false;
      });
      return;
    }
    if (!ServicioGeoapify.esConsultaAutocompletadoValida(texto)) {
      setState(() {
        _sugerenciasDireccion = const <DireccionGeoapify>[];
        _errorBusquedaDireccion = null;
        _sinResultadosDireccion = false;
        _buscandoDireccion = false;
      });
      return;
    }
    _temporizadorDebounceDireccion = Timer(
      const Duration(milliseconds: 420),
      () => unawaited(_consultarSugerenciasDireccion(texto)),
    );
  }

  void _enviarBusquedaDireccion() {
    _marcarInteraccionUsuario();
    _temporizadorDebounceDireccion?.cancel();
    final texto = _controladorDireccion.text.trim();
    if (!ServicioGeoapify.esConsultaAutocompletadoValida(texto)) {
      _consultaDireccionSeq++;
      setState(() {
        _sugerenciasDireccion = const <DireccionGeoapify>[];
        _sinResultadosDireccion = false;
        _buscandoDireccion = false;
        _errorBusquedaDireccion =
            'Escribe al menos 3 letras o números para buscar en Riobamba.';
      });
      return;
    }
    unawaited(_consultarSugerenciasDireccion(texto));
  }

  Future<void> _consultarSugerenciasDireccion(String consulta) async {
    final ticket = ++_consultaDireccionSeq;
    setState(() {
      _buscandoDireccion = true;
      _errorBusquedaDireccion = null;
      _sinResultadosDireccion = false;
    });

    try {
      final resultados = await widget.servicioGeoapify.autocompletarDireccion(
        consulta,
      );
      if (!mounted || ticket != _consultaDireccionSeq) return;
      final limitados = resultados.take(5).toList(growable: false);
      setState(() {
        _sugerenciasDireccion = limitados;
        _sinResultadosDireccion = limitados.isEmpty;
      });
    } on ErrorGeoapify catch (error) {
      if (!mounted || ticket != _consultaDireccionSeq) return;
      setState(() {
        _sugerenciasDireccion = const <DireccionGeoapify>[];
        _sinResultadosDireccion = false;
        _errorBusquedaDireccion = error.mensaje;
      });
    } catch (_) {
      if (!mounted || ticket != _consultaDireccionSeq) return;
      setState(() {
        _sugerenciasDireccion = const <DireccionGeoapify>[];
        _sinResultadosDireccion = false;
        _errorBusquedaDireccion =
            'No se pudo buscar la dirección. Comprueba tu conexión.';
      });
    } finally {
      if (mounted && ticket == _consultaDireccionSeq) {
        setState(() {
          _buscandoDireccion = false;
        });
      }
    }
  }

  void _seleccionarSugerenciaDireccion(DireccionGeoapify sugerencia) {
    _marcarInteraccionUsuario();
    _temporizadorDebounceDireccion?.cancel();
    _consultaDireccionSeq++;
    final etiqueta = sugerencia.etiquetaCompleta;
    _controladorDireccion.text = etiqueta;
    final punto = CoordenadaMapa(
      latitud: sugerencia.latitud,
      longitud: sugerencia.longitud,
    );
    setState(() {
      _mostrarFranjaResultados = true;
      _opcionSeleccionadaMapa = null;
      _buscandoDireccion = false;
      _errorBusquedaDireccion = null;
      _sinResultadosDireccion = false;
      _sugerenciasDireccion = const <DireccionGeoapify>[];
      _aplicarBusquedaPorRadioSinSetState(
        referencia: punto,
        etiquetaBusqueda: etiqueta,
        actualizarPuntoBusqueda: true,
      );
    });
  }

  void _activarElegirEnMapaDesdeSinResultados() {
    _marcarInteraccionUsuario();
    FocusScope.of(context).unfocus();
    setState(() {
      _elegirPuntoEnMapa = true;
      _opcionSeleccionadaMapa = _OpcionAccionMapa.seleccionarEnMapa;
      _sinResultadosDireccion = false;
      _errorBusquedaDireccion = null;
      _sugerenciasDireccion = const <DireccionGeoapify>[];
    });
  }

  void _limpiarCampoDireccion() {
    _temporizadorDebounceDireccion?.cancel();
    _consultaDireccionSeq++;
    _controladorDireccion.clear();
    setState(() {
      _buscandoDireccion = false;
      _errorBusquedaDireccion = null;
      _sinResultadosDireccion = false;
      _sugerenciasDireccion = const <DireccionGeoapify>[];
    });
  }

  void _alternarModoElegirEnMapa({VoidCallback? alActualizarDialogo}) {
    _marcarInteraccionUsuario();
    setState(() {
      _elegirPuntoEnMapa = !_elegirPuntoEnMapa;
      if (_elegirPuntoEnMapa) {
        _opcionSeleccionadaMapa = _OpcionAccionMapa.seleccionarEnMapa;
      } else if (_opcionSeleccionadaMapa ==
              _OpcionAccionMapa.seleccionarEnMapa &&
          _puntoBusqueda == null &&
          _centroBusquedaRadioActivo == null) {
        _opcionSeleccionadaMapa = null;
      }
      _sugerenciasDireccion = const <DireccionGeoapify>[];
    });
    alActualizarDialogo?.call();
  }

  void _alTocarMapaParaBuscar(
    LatLng punto, {
    VoidCallback? alActualizarDialogo,
  }) {
    if (!_elegirPuntoEnMapa) return;
    final coordenada = CoordenadaMapa(
      latitud: punto.latitude,
      longitud: punto.longitude,
    );
    if (!coordenada.esValida) return;
    _marcarInteraccionUsuario();
    setState(() {
      _puntoBusqueda = coordenada;
      _etiquetaPuntoBusqueda = 'Punto elegido en el mapa';
      _centroBusquedaRadioActivo = null;
      _resultadoBusquedaRadio = null;
      _centroObjetivoCamara = coordenada;
      _versionEncuadreCamara++;
      _zonaPendienteAplicar = true;
      _recalcularAgrupacionesSinSetState();
    });
    alActualizarDialogo?.call();
  }

  void _alCambiarZonaVisible(
    LatLngBounds limites,
    bool porUsuario, {
    VoidCallback? alActualizarDialogo,
  }) {
    if (!mounted) return;
    final nuevosLimites = LimitesZonaMapa(
      latitudSur: limites.south,
      latitudNorte: limites.north,
      longitudOeste: limites.west,
      longitudEste: limites.east,
    );
    if (!nuevosLimites.esValida) return;
    _limitesVisiblesActuales = nuevosLimites;
    if (porUsuario) {
      _marcarInteraccionUsuario();
      if (!_zonaPendienteAplicar) {
        setState(() {
          _zonaPendienteAplicar = true;
        });
        alActualizarDialogo?.call();
      }
    }
  }

  LimitesZonaMapa _limitesZonaParaFiltrar() {
    final actuales = _limitesVisiblesActuales;
    if (actuales != null && actuales.esValida) {
      return actuales;
    }
    final centro =
        _centroObjetivoCamara ??
        _puntoBusqueda ??
        _ubicacionPacienteActiva ??
        _centroRiobamba;
    final factorZoom = math.pow(2.0, 15.0 - _zoomActualMapa).toDouble();
    final radio = (0.012 * factorZoom).clamp(0.004, 0.25);
    return LimitesZonaMapa(
      latitudSur: centro.latitud - radio,
      latitudNorte: centro.latitud + radio,
      longitudOeste: centro.longitud - radio,
      longitudEste: centro.longitud + radio,
    );
  }

  double _zoomParaRadioKm(int radioKm) {
    switch (radioKm) {
      case 1:
        return 14.4;
      case 3:
        return 12.4;
      case 5:
        return 11.7;
      case 10:
        return 10.7;
      default:
        return _zoomInicialPorDefecto;
    }
  }

  CoordenadaMapa _resolverPuntoReferenciaZona(LimitesZonaMapa limites) {
    final buscado = _puntoBusqueda;
    if (buscado != null &&
        buscado.esValida &&
        limites.contiene(buscado.latitud, buscado.longitud)) {
      return buscado;
    }
    return limites.centro;
  }

  void _aplicarBusquedaPorRadioSinSetState({
    required CoordenadaMapa referencia,
    String? etiquetaBusqueda,
    bool actualizarPuntoBusqueda = true,
  }) {
    final resultado = AgrupadorMapaProfesionales.buscarPorRadioProgresivo(
      profesionales: _profesionales,
      puntoReferencia: referencia,
    );
    _esBusquedaCercaDeMi = !actualizarPuntoBusqueda;
    _encuadrarTodosAlVerTodos = false;
    _centroBusquedaRadioActivo = referencia;
    _resultadoBusquedaRadio = resultado;
    _zonaPendienteAplicar = false;
    _elegirPuntoEnMapa = false;
    if (actualizarPuntoBusqueda) {
      _puntoBusqueda = referencia;
      if (etiquetaBusqueda != null) {
        _etiquetaPuntoBusqueda = etiquetaBusqueda;
      }
    } else {
      _puntoBusqueda = null;
      _etiquetaPuntoBusqueda = null;
    }
    _centroObjetivoCamara = referencia;
    if (resultado.radioEfectivoKm != null) {
      _zoomActualMapa = _zoomParaRadioKm(resultado.radioEfectivoKm!);
    }
    _versionEncuadreCamara++;
    _recalcularAgrupacionesSinSetState();
  }

  void _aplicarBusquedaEnZonaVisible({VoidCallback? alActualizarDialogo}) {
    _marcarInteraccionUsuario();
    final limites = _limitesZonaParaFiltrar();
    final puntoManualContenido =
        _puntoBusqueda != null &&
        _puntoBusqueda!.esValida &&
        limites.contiene(_puntoBusqueda!.latitud, _puntoBusqueda!.longitud);
    final referencia = _resolverPuntoReferenciaZona(limites);
    setState(() {
      _mostrarFranjaResultados = true;
      _opcionSeleccionadaMapa = _OpcionAccionMapa.seleccionarEnMapa;
      _aplicarBusquedaPorRadioSinSetState(
        referencia: referencia,
        etiquetaBusqueda: puntoManualContenido
            ? (_etiquetaPuntoBusqueda ?? 'Punto elegido en el mapa')
            : 'Zona seleccionada en el mapa',
        actualizarPuntoBusqueda: true,
      );
    });
    alActualizarDialogo?.call();
  }

  void _limpiarBusquedaZona({VoidCallback? alActualizarDialogo}) {
    _marcarInteraccionUsuario();
    _centradoInicialAutomaticoAplicado = true;
    _temporizadorDebounceDireccion?.cancel();
    _consultaDireccionSeq++;
    _controladorDireccion.clear();
    setState(() {
      _mostrarFranjaResultados = true;
      _encuadrarTodosAlVerTodos = true;
      _opcionSeleccionadaMapa = _OpcionAccionMapa.verTodos;
      _puntoBusqueda = null;
      _etiquetaPuntoBusqueda = null;
      _centroBusquedaRadioActivo = null;
      _resultadoBusquedaRadio = null;
      _esBusquedaCercaDeMi = false;
      _zonaPendienteAplicar = false;
      _elegirPuntoEnMapa = false;
      _buscandoDireccion = false;
      _errorBusquedaDireccion = null;
      _sinResultadosDireccion = false;
      _sugerenciasDireccion = const <DireccionGeoapify>[];
      _recalcularAgrupacionesSinSetState();
      _zoomActualMapa = _zoomInicialPorDefecto;
      if (_areasMapa.isNotEmpty) {
        final latPromedio =
            _areasMapa.fold<double>(0.0, (acc, a) => acc + a.latitud) /
            _areasMapa.length;
        final lngPromedio =
            _areasMapa.fold<double>(0.0, (acc, a) => acc + a.longitud) /
            _areasMapa.length;
        _centroObjetivoCamara = CoordenadaMapa(
          latitud: latPromedio,
          longitud: lngPromedio,
        );
      } else {
        _centroObjetivoCamara = _ubicacionPacienteActiva ?? _centroRiobamba;
      }
      _versionEncuadreCamara++;
    });
    alActualizarDialogo?.call();
  }

  void _recalcularAgrupacionesSinSetState() {
    final referenciaActiva = _centroBusquedaRadioActivo;
    if (referenciaActiva != null && referenciaActiva.esValida) {
      _resultadoBusquedaRadio =
          AgrupadorMapaProfesionales.buscarPorRadioProgresivo(
            profesionales: _profesionales,
            puntoReferencia: referenciaActiva,
          );
    } else {
      _resultadoBusquedaRadio = null;
    }

    final visibles = _profesionalesVisiblesEnMapa;
    _areasMapa = AgrupadorMapaProfesionales.agrupar(
      profesionales: visibles,
      zoomActual: _zoomActualMapa,
      ubicacionPaciente: _ubicacionPacienteActiva,
    );
    if (_areasMapa.isEmpty) {
      if (_idProfesionalSeleccionadoMapa != null) {
        _idProfesionalSeleccionadoMapa = null;
        _controladorRuta.limpiarRuta();
      }
      _idAreaSeleccionadaMapa = null;
      return;
    }

    final seleccionado = _idProfesionalSeleccionadoMapa;
    if (seleccionado != null) {
      final sigueDisponible = visibles.any((p) => p.id == seleccionado);
      if (!sigueDisponible) {
        _idProfesionalSeleccionadoMapa = null;
        _idAreaSeleccionadaMapa = null;
        _controladorRuta.limpiarRuta();
      } else {
        final areaActiva = _areasMapa
            .where((area) => area.contieneProfesional(seleccionado))
            .firstOrNull;
        _idAreaSeleccionadaMapa = areaActiva?.id;
      }
    } else if (_idAreaSeleccionadaMapa != null &&
        !_areasMapa.any((area) => area.id == _idAreaSeleccionadaMapa)) {
      _idAreaSeleccionadaMapa = null;
    }
  }

  void _actualizarZoomMapa(
    double nuevoZoom, {
    VoidCallback? alActualizarDialogo,
  }) {
    if (!mounted) return;
    final zoomAcotado = nuevoZoom.clamp(10.0, 19.0).toDouble();
    if ((zoomAcotado - _zoomActualMapa).abs() < 0.25) return;
    if (zoomAcotado < _zoomActualMapa) {
      _ultimoCentroAcercado = null;
    }
    setState(() {
      _zoomActualMapa = zoomAcotado;
      _recalcularAgrupacionesSinSetState();
    });
    alActualizarDialogo?.call();
  }

  bool _puedeAcercarArea(AreaMapaProfesionales area) {
    if (!area.agrupaMultiplesUbicaciones) return false;
    final zoomObjetivo = math
        .max(
          _zoomActualMapa + 2.0,
          AgrupadorMapaProfesionales.zoomSeparacionUbicaciones,
        )
        .clamp(10.0, 19.0)
        .toDouble();
    if ((zoomObjetivo - _zoomActualMapa).abs() >= 0.25) {
      return true;
    }
    final areasSiguientes = AgrupadorMapaProfesionales.agrupar(
      profesionales: _profesionalesVisiblesEnMapa,
      zoomActual: zoomObjetivo,
      ubicacionPaciente: _ubicacionPacienteActiva,
    );
    return areasSiguientes.length != _areasMapa.length ||
        areasSiguientes.any((a) => a.id != area.id);
  }

  bool _acercarAreaEnMapa(
    AreaMapaProfesionales area, {
    VoidCallback? alActualizarDialogo,
  }) {
    if (!area.agrupaMultiplesUbicaciones) return false;
    final zoomObjetivo = math
        .max(
          _zoomActualMapa + 2.0,
          AgrupadorMapaProfesionales.zoomSeparacionUbicaciones,
        )
        .clamp(10.0, 19.0)
        .toDouble();
    final cambioZoom = (zoomObjetivo - _zoomActualMapa).abs() >= 0.25;
    final areasSiguientes = AgrupadorMapaProfesionales.agrupar(
      profesionales: _profesionalesVisiblesEnMapa,
      zoomActual: zoomObjetivo,
      ubicacionPaciente: _ubicacionPacienteActiva,
    );
    final cambiaAgrupacion =
        areasSiguientes.length != _areasMapa.length ||
        areasSiguientes.any((a) => a.id != area.id);
    final ultimo = _ultimoCentroAcercado;
    final mismoCentro =
        ultimo != null &&
        (ultimo.latitud - area.latitud).abs() < 1e-5 &&
        (ultimo.longitud - area.longitud).abs() < 1e-5;

    if ((!cambioZoom && !cambiaAgrupacion) || (!cambioZoom && mismoCentro)) {
      return false;
    }

    final centro = CoordenadaMapa(
      latitud: area.latitud,
      longitud: area.longitud,
    );
    _marcarInteraccionUsuario();
    _ultimoCentroAcercado = centro;
    setState(() {
      _zoomActualMapa = zoomObjetivo;
      _centroObjetivoCamara = centro;
      _versionEncuadreCamara++;
      _recalcularAgrupacionesSinSetState();
    });
    alActualizarDialogo?.call();
    return true;
  }

  void _seleccionarProfesionalEnMapa(String idProfesional) {
    final yaSeleccionado = _idProfesionalSeleccionadoMapa == idProfesional;
    _marcarInteraccionUsuario();
    setState(() {
      _idProfesionalSeleccionadoMapa = idProfesional;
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
    if (area == null) return;

    if (area.agrupaMultiplesUbicaciones &&
        _acercarAreaEnMapa(area, alActualizarDialogo: alActualizarDialogo)) {
      return;
    }

    _marcarInteraccionUsuario();
    setState(() {
      _idAreaSeleccionadaMapa = area.id;
      _centroObjetivoCamara = CoordenadaMapa(
        latitud: area.latitud,
        longitud: area.longitud,
      );
      _versionEncuadreCamara++;
    });
    alActualizarDialogo?.call();

    _abrirPanelProfesionalesArea(
      area,
      contextoPanel: contextoPanel,
      alActualizarDialogo: alActualizarDialogo,
      cerrarDialogoAlAbrirPerfil: cerrarDialogoAlAbrirPerfil,
    );
  }

  void _abrirUbicacionCercanaEnPanel(
    UbicacionProfesionalesMapa ubicacion, {
    BuildContext? contextoPanel,
    VoidCallback? alActualizarDialogo,
    bool cerrarDialogoAlAbrirPerfil = false,
  }) {
    final areaExistente = _areasMapa
        .where(
          (a) =>
              a.ubicaciones.length == 1 &&
              a.ubicaciones.first.id == ubicacion.id,
        )
        .firstOrNull;
    final area =
        areaExistente ??
        AgrupadorMapaProfesionales.crearAreaDesdeUbicacion(
          ubicacion: ubicacion,
          ubicacionPaciente: _ubicacionPacienteActiva,
        );

    _marcarInteraccionUsuario();
    setState(() {
      _idAreaSeleccionadaMapa = area.id;
      _centroObjetivoCamara = CoordenadaMapa(
        latitud: area.latitud,
        longitud: area.longitud,
      );
      _versionEncuadreCamara++;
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
        alAcercarArea: _puedeAcercarArea(area)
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
            'No pudimos cargar los profesionales. Inténtalo otra vez.';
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

  String _etiquetaVerProfesionalesArea(AreaMapaProfesionales area) {
    if (area.agrupaMultiplesUbicaciones) {
      return 'Ver los ${area.cantidadProfesionales} profesionales en ${area.cantidadUbicaciones} ubicaciones';
    }
    return 'Ver los ${area.cantidadProfesionales} profesionales de esta ubicación';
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
              seleccionado:
                  (seleccionado != null && prof.id == seleccionado.id) ||
                  area.id == _idAreaSeleccionadaMapa,
              cantidadProfesionales: 1,
              cantidadUbicaciones: 1,
              agrupaMultiplesUbicaciones: false,
            );
          }

          final estaSeleccionada =
              area.id == _idAreaSeleccionadaMapa ||
              (seleccionado != null &&
                  area.contieneProfesional(seleccionado.id));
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
    _marcarInteraccionUsuario();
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
              _refrescarDialogoAbierto = () {
                if (dialogContext.mounted) {
                  setStateDialog(() {});
                }
              };
              return ListenableBuilder(
                listenable: Listenable.merge(<Listenable>[
                  _controladorRuta,
                  GestorFavoritos.instancia.favoritos,
                  GestorFavoritos.instancia.enProceso,
                ]),
                builder: (context, _) {
                  final seleccionado = _profesionalSeleccionadoEnMapa;
                  final areaSeleccionada = _areaDelProfesionalSeleccionado;
                  final ruta = _controladorRuta.ruta;
                  final mensajeRuta = _controladorRuta.mensajeEstado;

                  return Scaffold(
                    backgroundColor: TemaPsicobloom.colorFondo,
                    body: SafeArea(
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                            decoration: const BoxDecoration(
                              color: TemaPsicobloom.colorSuperficie,
                              border: Border(
                                bottom: BorderSide(
                                  color: TemaPsicobloom.colorBorde,
                                ),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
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
                                          Text(
                                            seleccionado != null
                                                ? seleccionado.nombre
                                                : _elegirPuntoEnMapa
                                                ? 'Toca el mapa para elegir dónde buscar.'
                                                : 'Toca un punto del mapa para ver quién atiende ahí.',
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
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    _construirBotonOpcionMapa(
                                      clave: const Key(
                                        'botonCercaDeMiMapaAmpliado',
                                      ),
                                      etiqueta: 'Cerca de mí',
                                      icono: Icons.my_location_rounded,
                                      seleccionado:
                                          _opcionSeleccionadaMapa ==
                                          _OpcionAccionMapa.cercaDeMi,
                                      compacto: true,
                                      alPulsar: () => _alPulsarCercaDeMi(
                                        alActualizarDialogo: () =>
                                            setStateDialog(() {}),
                                      ),
                                    ),
                                    _construirBotonOpcionMapa(
                                      clave: const Key(
                                        'botonElegirEnMapaAmpliado',
                                      ),
                                      etiqueta: 'Seleccionar en el mapa',
                                      icono: Icons.add_location_alt_outlined,
                                      seleccionado:
                                          _opcionSeleccionadaMapa ==
                                          _OpcionAccionMapa.seleccionarEnMapa,
                                      compacto: true,
                                      alPulsar: () => _alternarModoElegirEnMapa(
                                        alActualizarDialogo: () =>
                                            setStateDialog(() {}),
                                      ),
                                    ),
                                    _construirBotonOpcionMapa(
                                      clave: const Key(
                                        'botonVerTodoRiobambaAmpliado',
                                      ),
                                      etiqueta: 'Ver todos',
                                      icono: Icons.public_rounded,
                                      seleccionado:
                                          _opcionSeleccionadaMapa ==
                                          _OpcionAccionMapa.verTodos,
                                      compacto: true,
                                      alPulsar: () => _limpiarBusquedaZona(
                                        alActualizarDialogo: () =>
                                            setStateDialog(() {}),
                                      ),
                                    ),
                                    if (_zonaPendienteAplicar)
                                      ElevatedButton.icon(
                                        key: const Key(
                                          'botonBuscarEnEstaZonaAmpliado',
                                        ),
                                        onPressed: () =>
                                            _aplicarBusquedaEnZonaVisible(
                                              alActualizarDialogo: () =>
                                                  setStateDialog(() {}),
                                            ),
                                        style: ElevatedButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          minimumSize: const Size(0, 32),
                                        ),
                                        icon: const Icon(
                                          Icons.manage_search_rounded,
                                          size: 15,
                                        ),
                                        label: const Text(
                                          'Buscar aquí',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                  ],
                                ),
                                if (_obteniendoUbicacionInicial) ...[
                                  const SizedBox(height: 6),
                                  _construirIndicadorUbicacionInicial(
                                    margenInferior: 0,
                                  ),
                                ],
                                _construirFranjaResultadosMapa(compacto: true),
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
                                      versionEncuadre: _versionEncuadreCamara,
                                      marcadores: _construirMarcadoresMapa(),
                                      ubicacionPaciente:
                                          _ubicacionPacienteActiva,
                                      puntoBusqueda:
                                          _puntoBusquedaVisibleEnMapa,
                                      rutaActiva: ruta,
                                      puntosEncuadre:
                                          _puntosEncuadreAlternativa,
                                      centroCirculoRadio:
                                          _centroCirculoRadioVisible,
                                      radioCirculoMetros:
                                          _radioCirculoVisibleMetros,
                                      movimientoInicialHabilitado: true,
                                      permitirTocarSinAcceso:
                                          _elegirPuntoEnMapa,
                                      proveedorTeselas: widget.proveedorTeselas,
                                      alTocarMapa: (punto) =>
                                          _alTocarMapaParaBuscar(
                                            punto,
                                            alActualizarDialogo: () =>
                                                setStateDialog(() {}),
                                          ),
                                      alCambiarZonaVisible:
                                          (limites, porUsuario) =>
                                              _alCambiarZonaVisible(
                                                limites,
                                                porUsuario,
                                                alActualizarDialogo: () =>
                                                    setStateDialog(() {}),
                                              ),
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
                          if (seleccionado != null)
                            _construirBarraRutaMapaAmpliado(
                              dialogContext: dialogContext,
                              seleccionado: seleccionado,
                              areaSeleccionada: areaSeleccionada,
                              ruta: ruta,
                              mensajeRuta: mensajeRuta,
                              alActualizarDialogo: () => setStateDialog(() {}),
                            )
                          else if (_mostrandoAlternativaExterior)
                            _construirPanelAlternativaExterior(
                              compacto: true,
                              contextoPanel: dialogContext,
                              alActualizarDialogo: () => setStateDialog(() {}),
                              cerrarDialogoAlAbrirPerfil: true,
                            )
                          else if (_modoBusquedaPorRadio &&
                              _resultadoBusquedaRadio?.radioEfectivoKm != null)
                            _construirBannerRadioAmpliado(
                              resultado: _resultadoBusquedaRadio!,
                              alActualizarDialogo: () => setStateDialog(() {}),
                            )
                          else if (_profesionalesConUbicacion.isNotEmpty &&
                              _profesionalesVisiblesEnMapa.isEmpty)
                            Container(
                              key: const Key('estadoVacioZonaMapaAmpliado'),
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: const BoxDecoration(
                                color: TemaPsicobloom.colorSuperficie,
                                border: Border(
                                  top: BorderSide(
                                    color: TemaPsicobloom.colorBorde,
                                  ),
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'Por ahora no hay profesionales disponibles para mostrar.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.bold,
                                      color: TemaPsicobloom.colorTexto,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  OutlinedButton.icon(
                                    key: const Key(
                                      'botonLimpiarZonaVaciaAmpliado',
                                    ),
                                    onPressed: () => _limpiarBusquedaZona(
                                      alActualizarDialogo: () =>
                                          setStateDialog(() {}),
                                    ),
                                    icon: const Icon(
                                      Icons.restart_alt_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Ver todos'),
                                  ),
                                ],
                              ),
                            )
                          else if (_profesionalesVisiblesEnMapa.isNotEmpty)
                            Container(
                              key: const Key('avisoSeleccionMapaAmpliado'),
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              color: TemaPsicobloom.colorSuperficie,
                              child: const Text(
                                'Toca un punto del mapa para ver quién atiende ahí.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: TemaPsicobloom.colorTextoSecundario,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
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
      _refrescarDialogoAbierto = null;
      if (mounted) {
        setState(() {
          _mapaAmpliado = false;
        });
      }
    }
  }

  Widget _construirBarraRutaMapaAmpliado({
    required BuildContext dialogContext,
    required Profesional seleccionado,
    required AreaMapaProfesionales? areaSeleccionada,
    required RutaConsultorio? ruta,
    required String? mensajeRuta,
    required VoidCallback alActualizarDialogo,
  }) {
    final esFavorito = GestorFavoritos.instancia.esFavoritoProfesional(
      seleccionado,
    );
    final estaProcesandoFavorito = GestorFavoritos.instancia.estaProcesando(
      seleccionado.id,
      idAlterno: seleccionado.idProfesionalEfectivo,
    );

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.44,
      ),
      child: SingleChildScrollView(
        child: Container(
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
              Row(
                children: [
                  AvatarFotoProfesional(
                    nombre: seleccionado.nombre,
                    fotoUrl: seleccionado.fotoUrl,
                    diametro: 40,
                    colorBorde: TemaPsicobloom.colorPrincipal,
                    anchoBorde: 1.8,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          seleccionado.nombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: TemaPsicobloom.colorTexto,
                          ),
                        ),
                        Text(
                          seleccionado.especialidades.isNotEmpty
                              ? seleccionado.especialidades.join(', ')
                              : seleccionado.especialidad,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: TemaPsicobloom.colorTextoSecundario,
                          ),
                        ),
                        const SizedBox(height: 3),
                        ResumenCalificacionProfesional(
                          promedio: seleccionado.calificacion,
                          cantidad: seleccionado.cantidadCalificaciones,
                          compacto: true,
                        ),
                      ],
                    ),
                  ),
                  BotonFavoritoProfesional(
                    claveBoton: Key('botonFavoritoAmpliado_${seleccionado.id}'),
                    profesional: seleccionado,
                    esFavorito: esFavorito,
                    estaProcesando: estaProcesandoFavorito,
                    alAlternar: () => _alternarFavorito(seleccionado),
                    tamanoIcono: 21,
                    compacto: true,
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton(
                    key: const Key('botonVerPerfilMapaAmpliado'),
                    onPressed: () {
                      if (Navigator.of(dialogContext).canPop()) {
                        Navigator.of(dialogContext).pop();
                      }
                      _abrirPerfilPublico(seleccionado);
                    },
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: const Text(
                      'Ver perfil',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
              if (areaSeleccionada != null && areaSeleccionada.esAgrupada) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('botonVerTodosProfesionalesMapaAmpliado'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => _abrirPanelProfesionalesArea(
                      areaSeleccionada,
                      contextoPanel: dialogContext,
                      alActualizarDialogo: alActualizarDialogo,
                      cerrarDialogoAlAbrirPerfil: true,
                    ),
                    icon: const Icon(Icons.groups_2_outlined, size: 16),
                    label: Text(
                      _etiquetaVerProfesionalesArea(areaSeleccionada),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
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
                              if (_controladorRuta.cambiarMedioTransporte(
                                medio,
                              )) {
                                unawaited(_calcularRutaSeleccionada());
                              }
                            },
                    ),
                  ElevatedButton.icon(
                    key: const Key('botonCalcularRutaMapaAmpliado'),
                    onPressed: _controladorRuta.estaCalculando
                        ? null
                        : () => unawaited(_calcularRutaSeleccionada()),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    icon: const Icon(Icons.directions_outlined, size: 16),
                    label: Text(
                      _controladorRuta.estaCalculando
                          ? 'Calculando...'
                          : ruta != null
                          ? 'Actualizar ruta'
                          : 'Cómo llegar',
                      style: const TextStyle(fontSize: 12.5),
                    ),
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
                  _controladorRuta.estado ==
                      EstadoCalculoRuta.rutaObtenida) ...[
                const SizedBox(height: 8),
                Container(
                  key: const Key('resumenRutaMapaAmpliado'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: TemaPsicobloom.colorLavanda.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: TemaPsicobloom.colorPrincipal.withValues(
                        alpha: 0.25,
                      ),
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
                      color: TemaPsicobloom.colorAdvertencia.withValues(
                        alpha: 0.4,
                      ),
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
        ),
      ),
    );
  }

  /// B. Mapa de consultorios de profesionales en Riobamba con agrupacion por areas y calculo de ruta vial.
  Widget _construirAreaPreliminarMapa() {
    final conUbicacion = _profesionalesConUbicacion;
    final visibles = _profesionalesVisiblesEnMapa;
    final seleccionado = _profesionalSeleccionadoEnMapa;
    final areaSeleccionada = _areaDelProfesionalSeleccionado;
    final marcadores = _construirMarcadoresMapa();
    final tamanoPantalla = MediaQuery.sizeOf(context);
    final alturaMapa = (tamanoPantalla.height * 0.40).clamp(240.0, 390.0);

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
          _construirEncabezadoBusquedaUbicacion(),
          _construirFranjaResultadosMapa(compacto: false),
          const SizedBox(height: 10),
          _construirIndicadorUbicacionInicial(),
          if (_mapaAmpliado)
            SizedBox(height: alturaMapa)
          else
            MapaConsultorioRuta(
              altura: alturaMapa,
              zoomInicial: _zoomActualMapa,
              centroInicial: _centroObjetivoCamara,
              versionEncuadre: _versionEncuadreCamara,
              marcadores: marcadores,
              ubicacionPaciente: _ubicacionPacienteActiva,
              puntoBusqueda: _puntoBusquedaVisibleEnMapa,
              rutaActiva: _controladorRuta.ruta,
              puntosEncuadre: _puntosEncuadreAlternativa,
              centroCirculoRadio: _centroCirculoRadioVisible,
              radioCirculoMetros: _radioCirculoVisibleMetros,
              movimientoInicialHabilitado: _elegirPuntoEnMapa,
              permitirTocarSinAcceso: _elegirPuntoEnMapa,
              proveedorTeselas: widget.proveedorTeselas,
              alTocarMapa: _alTocarMapaParaBuscar,
              alCambiarZonaVisible: _alCambiarZonaVisible,
              alCambiarZoom: _actualizarZoomMapa,
              alSeleccionarMarcador: _gestionarSeleccionMarcador,
              alAmpliar: () => unawaited(_abrirMapaAmpliado()),
            ),
          if (_zonaPendienteAplicar) ...[
            const SizedBox(height: 10),
            ElevatedButton.icon(
              key: const Key('botonBuscarEnEstaZona'),
              onPressed: _aplicarBusquedaEnZonaVisible,
              icon: const Icon(Icons.manage_search_rounded, size: 18),
              label: const Text('Buscar aquí'),
            ),
          ],
          if (_etiquetaPuntoBusqueda != null && !_elegirPuntoEnMapa) ...[
            const SizedBox(height: 6),
            Text(
              'Referencia de búsqueda: $_etiquetaPuntoBusqueda',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: TemaPsicobloom.colorTextoSecundario,
              ),
            ),
          ],
          const SizedBox(height: 12),
          _construirPanelEstadoMapa(
            conUbicacion: conUbicacion,
            visibles: visibles,
            seleccionado: seleccionado,
            areaSeleccionada: areaSeleccionada,
          ),
        ],
      ),
    );
  }

  Widget _construirBotonOpcionMapa({
    required Key clave,
    required String etiqueta,
    required IconData icono,
    required bool seleccionado,
    required VoidCallback alPulsar,
    bool compacto = false,
  }) {
    return MergeSemantics(
      child: Semantics(
        selected: seleccionado,
        child: OutlinedButton.icon(
          key: clave,
          onPressed: alPulsar,
          style: OutlinedButton.styleFrom(
            visualDensity: VisualDensity.compact,
            minimumSize: Size(0, compacto ? 32 : 34),
            padding: EdgeInsets.symmetric(
              horizontal: compacto ? 8 : 10,
              vertical: compacto ? 4 : 6,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            backgroundColor: seleccionado
                ? TemaPsicobloom.colorPrincipal
                : TemaPsicobloom.colorSuperficie,
            foregroundColor: seleccionado
                ? Colors.white
                : TemaPsicobloom.colorPrincipal,
            side: BorderSide(
              color: seleccionado
                  ? TemaPsicobloom.colorPrincipal
                  : TemaPsicobloom.colorBorde,
            ),
          ),
          icon: Icon(icono, size: compacto ? 15 : 16),
          label: Text(
            etiqueta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }

  Widget _construirFranjaResultadosMapa({required bool compacto}) {
    if (!_mostrarFranjaResultados ||
        _mensajeError != null ||
        (!_estaCargando && _profesionalesConUbicacion.isEmpty)) {
      return const SizedBox.shrink();
    }

    final Widget contenidoTexto;
    if (_estaCargando) {
      contenidoTexto = Text(
        'Buscando profesionales…',
        key: Key(
          compacto
              ? 'textoConteoUbicacionesMapaAmpliado'
              : 'textoConteoUbicacionesMapa',
        ),
        style: TextStyle(
          fontSize: compacto ? 12.5 : 13,
          fontWeight: FontWeight.w600,
          color: TemaPsicobloom.colorSecundario,
        ),
      );
    } else {
      final cantidad = _areasMapa.fold<int>(
        0,
        (total, area) => total + area.cantidadProfesionales,
      );
      final esUno = cantidad == 1;
      final resultado = _resultadoBusquedaRadio;
      final String prefijo;
      final String sufijo;

      if (!_modoBusquedaPorRadio || resultado == null) {
        prefijo = '';
        sufijo = esUno
            ? ' profesional encontrado en Riobamba'
            : ' profesionales encontrados en Riobamba';
      } else if (resultado.fueAmpliada || resultado.esAlternativaExterior) {
        prefijo = 'Encontramos ';
        sufijo = esUno
            ? ' profesional un poco más lejos'
            : ' profesionales un poco más lejos';
      } else if (_esBusquedaCercaDeMi) {
        prefijo = '';
        sufijo = esUno
            ? ' profesional encontrado cerca de ti'
            : ' profesionales encontrados cerca de ti';
      } else {
        prefijo = '';
        sufijo = esUno
            ? ' profesional encontrado cerca de este lugar'
            : ' profesionales encontrados cerca de este lugar';
      }

      final estiloBase = TextStyle(
        fontSize: compacto ? 12.5 : 13,
        fontWeight: FontWeight.w500,
        color: TemaPsicobloom.colorSecundario,
        height: 1.25,
      );

      contenidoTexto = Text.rich(
        TextSpan(
          style: estiloBase,
          children: [
            if (prefijo.isNotEmpty) TextSpan(text: prefijo),
            TextSpan(
              text: '$cantidad',
              style: estiloBase.copyWith(fontWeight: FontWeight.bold),
            ),
            TextSpan(text: sufijo),
          ],
        ),
        key: Key(
          compacto
              ? 'textoConteoUbicacionesMapaAmpliado'
              : 'textoConteoUbicacionesMapa',
        ),
        softWrap: true,
      );
    }

    return Padding(
      padding: EdgeInsets.only(top: compacto ? 6 : 10),
      child: Container(
        key: Key(
          compacto ? 'franjaResultadosMapaAmpliado' : 'franjaResultadosMapa',
        ),
        padding: EdgeInsets.symmetric(
          horizontal: compacto ? 10 : 12,
          vertical: compacto ? 7 : 9,
        ),
        decoration: BoxDecoration(
          color: TemaPsicobloom.colorMenta.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: TemaPsicobloom.colorSecundario.withValues(alpha: 0.22),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(
              Icons.people_alt_rounded,
              size: compacto ? 17 : 18,
              color: TemaPsicobloom.colorSecundario,
            ),
            const SizedBox(width: 8),
            Expanded(child: contenidoTexto),
          ],
        ),
      ),
    );
  }

  Widget _construirIndicadorUbicacionInicial({double margenInferior = 8}) {
    if (!_obteniendoUbicacionInicial) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: EdgeInsets.only(bottom: margenInferior),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          key: const Key('indicadorObteniendoUbicacionMapa'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: TemaPsicobloom.colorLavanda.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.gps_fixed_rounded,
                size: 13,
                color: TemaPsicobloom.colorPrincipal,
              ),
              SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Buscando tu ubicación…',
                  style: TextStyle(
                    fontSize: 12,
                    color: TemaPsicobloom.colorPrincipalOscuro,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirEncabezadoBusquedaUbicacion() {
    return Column(
      key: const Key('encabezadoBusquedaUbicacionMapa'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '¿Dónde te gustaría recibir atención?',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: TemaPsicobloom.colorTexto,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('campoBuscarDireccionMapa'),
          controller: _controladorDireccion,
          textInputAction: TextInputAction.search,
          onChanged: _alCambiarTextoDireccion,
          onSubmitted: (_) => _enviarBusquedaDireccion(),
          style: const TextStyle(
            fontSize: 13.5,
            color: TemaPsicobloom.colorTexto,
          ),
          decoration: InputDecoration(
            hintText: 'Escribe una calle o dirección',
            hintStyle: const TextStyle(
              fontSize: 13,
              color: TemaPsicobloom.colorTextoSecundario,
            ),
            isDense: true,
            filled: true,
            fillColor: TemaPsicobloom.colorFondo,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            prefixIcon: const Icon(
              Icons.search_rounded,
              size: 19,
              color: TemaPsicobloom.colorPrincipal,
            ),
            suffixIcon: _buscandoDireccion
                ? const Padding(
                    padding: EdgeInsets.all(11),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: TemaPsicobloom.colorPrincipal,
                      ),
                    ),
                  )
                : _controladorDireccion.text.isNotEmpty
                ? IconButton(
                    key: const Key('botonLimpiarDireccionMapa'),
                    tooltip: 'Limpiar dirección',
                    onPressed: _limpiarCampoDireccion,
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: TemaPsicobloom.colorTextoSecundario,
                    ),
                  )
                : null,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: TemaPsicobloom.colorBorde),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: TemaPsicobloom.colorBorde),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: TemaPsicobloom.colorPrincipal,
                width: 1.4,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _construirBotonOpcionMapa(
              clave: const Key('botonCercaDeMiMapa'),
              etiqueta: 'Cerca de mí',
              icono: Icons.my_location_rounded,
              seleccionado:
                  _opcionSeleccionadaMapa == _OpcionAccionMapa.cercaDeMi,
              alPulsar: _alPulsarCercaDeMi,
            ),
            _construirBotonOpcionMapa(
              clave: const Key('botonElegirEnMapa'),
              etiqueta: 'Seleccionar en el mapa',
              icono: Icons.add_location_alt_outlined,
              seleccionado:
                  _opcionSeleccionadaMapa ==
                  _OpcionAccionMapa.seleccionarEnMapa,
              alPulsar: _alternarModoElegirEnMapa,
            ),
            _construirBotonOpcionMapa(
              clave: const Key('botonVerTodoRiobambaMapa'),
              etiqueta: 'Ver todos',
              icono: Icons.public_rounded,
              seleccionado:
                  _opcionSeleccionadaMapa == _OpcionAccionMapa.verTodos,
              alPulsar: _limpiarBusquedaZona,
            ),
          ],
        ),
        if (_elegirPuntoEnMapa) ...[
          const SizedBox(height: 6),
          const Text(
            'Toca el mapa para elegir dónde buscar.',
            style: TextStyle(
              fontSize: 12,
              color: TemaPsicobloom.colorPrincipalOscuro,
            ),
          ),
        ],
        if (_errorBusquedaDireccion != null) ...[
          const SizedBox(height: 6),
          Container(
            key: const Key('errorBusquedaDireccionMapa'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: TemaPsicobloom.colorError.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: TemaPsicobloom.colorError.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 16,
                  color: TemaPsicobloom.colorError,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _errorBusquedaDireccion!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: TemaPsicobloom.colorError,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ] else if (_sinResultadosDireccion) ...[
          const SizedBox(height: 6),
          Container(
            key: const Key('sinResultadosDireccionMapa'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: TemaPsicobloom.colorFondo,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: TemaPsicobloom.colorBorde),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'No encontramos ese lugar. Prueba con otra dirección o elígelo en el mapa.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: TemaPsicobloom.colorTextoSecundario,
                  ),
                ),
                TextButton.icon(
                  key: const Key('botonElegirEnMapaSinResultados'),
                  onPressed: _activarElegirEnMapaDesdeSinResultados,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    minimumSize: const Size(0, 30),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                  ),
                  icon: const Icon(Icons.add_location_alt_outlined, size: 15),
                  label: const Text(
                    'Seleccionar en el mapa',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (_sugerenciasDireccion.isNotEmpty) ...[
          const SizedBox(height: 6),
          Material(
            key: const Key('listaSugerenciasDireccionMapa'),
            color: TemaPsicobloom.colorFondo,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: TemaPsicobloom.colorBorde),
            ),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (
                      var indice = 0;
                      indice < _sugerenciasDireccion.length;
                      indice++
                    ) ...[
                      if (indice > 0)
                        const Divider(
                          height: 1,
                          color: TemaPsicobloom.colorBorde,
                        ),
                      Builder(
                        builder: (context) {
                          final sugerencia = _sugerenciasDireccion[indice];
                          final direccionVisible = sugerencia.direccionVisible;
                          return ListTile(
                            key: Key('sugerenciaDireccionMapa_$indice'),
                            dense: true,
                            visualDensity: VisualDensity.compact,
                            leading: const Icon(
                              Icons.place_outlined,
                              size: 18,
                              color: TemaPsicobloom.colorPrincipal,
                            ),
                            title: Text(
                              sugerencia.nombreVisible,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: TemaPsicobloom.colorTexto,
                              ),
                            ),
                            subtitle: direccionVisible != null
                                ? Text(
                                    direccionVisible,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color:
                                          TemaPsicobloom.colorTextoSecundario,
                                    ),
                                  )
                                : null,
                            onTap: () =>
                                _seleccionarSugerenciaDireccion(sugerencia),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _construirPanelEstadoMapa({
    required List<Profesional> conUbicacion,
    required List<Profesional> visibles,
    required Profesional? seleccionado,
    required AreaMapaProfesionales? areaSeleccionada,
  }) {
    if (_estaCargando) {
      return Container(
        key: const Key('estadoCargandoMapa'),
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
        decoration: BoxDecoration(
          color: TemaPsicobloom.colorFondo,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: TemaPsicobloom.colorBorde),
        ),
        child: const Column(
          children: [
            CircularProgressIndicator(color: TemaPsicobloom.colorPrincipal),
            SizedBox(height: 12),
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
        key: const Key('estadoErrorMapa'),
        padding: const EdgeInsets.all(16),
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
              label: const Text('Volver a intentar'),
            ),
          ],
        ),
      );
    }

    if (conUbicacion.isEmpty) {
      final sinProfesionales = _profesionales.isEmpty;
      return Padding(
        key: const Key('estadoVacioMapa'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Column(
          children: [
            const Icon(
              Icons.location_searching_rounded,
              color: TemaPsicobloom.colorPrincipal,
              size: 28,
            ),
            const SizedBox(height: 8),
            Text(
              sinProfesionales
                  ? 'Por ahora no hay profesionales disponibles para mostrar.'
                  : 'Sin ubicaciones registradas en el mapa',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.bold,
                color: TemaPsicobloom.colorTexto,
              ),
            ),
            const SizedBox(height: 6),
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
        ),
      );
    }

    if (_mostrandoAlternativaExterior) {
      if (seleccionado != null) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _construirTarjetaProfesionalSeleccionado(
              seleccionado: seleccionado,
              areaSeleccionada: areaSeleccionada,
            ),
            const SizedBox(height: 12),
            _construirPanelAlternativaExterior(compacto: false),
          ],
        );
      }
      return _construirPanelAlternativaExterior(compacto: false);
    }

    if (_modoBusquedaPorRadio &&
        _resultadoBusquedaRadio?.radioEfectivoKm != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _construirBannerEstadoRadio(resultado: _resultadoBusquedaRadio!),
          const SizedBox(height: 10),
          if (seleccionado != null)
            _construirTarjetaProfesionalSeleccionado(
              seleccionado: seleccionado,
              areaSeleccionada: areaSeleccionada,
            )
          else
            _construirMensajeSeleccionUbicacion(),
        ],
      );
    }

    if (visibles.isEmpty) {
      return Container(
        key: const Key('estadoVacioZonaMapa'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        decoration: BoxDecoration(
          color: TemaPsicobloom.colorFondo,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: TemaPsicobloom.colorBorde),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.location_off_outlined,
              color: TemaPsicobloom.colorPrincipal,
              size: 28,
            ),
            const SizedBox(height: 8),
            const Text(
              'Por ahora no hay profesionales disponibles para mostrar.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.bold,
                color: TemaPsicobloom.colorTexto,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('botonLimpiarZonaVaciaMapa'),
              onPressed: _limpiarBusquedaZona,
              icon: const Icon(Icons.restart_alt_rounded, size: 17),
              label: const Text('Ver todos'),
            ),
          ],
        ),
      );
    }

    if (seleccionado == null) {
      return _construirMensajeSeleccionUbicacion();
    }

    return _construirTarjetaProfesionalSeleccionado(
      seleccionado: seleccionado,
      areaSeleccionada: areaSeleccionada,
    );
  }

  Widget _construirTarjetaProfesionalSeleccionado({
    required Profesional seleccionado,
    required AreaMapaProfesionales? areaSeleccionada,
  }) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        GestorFavoritos.instancia.favoritos,
        GestorFavoritos.instancia.enProceso,
      ]),
      builder: (context, _) {
        final esFavorito = GestorFavoritos.instancia.esFavoritoProfesional(
          seleccionado,
        );
        final estaProcesandoFavorito = GestorFavoritos.instancia.estaProcesando(
          seleccionado.id,
          idAlterno: seleccionado.idProfesionalEfectivo,
        );

        return Container(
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
                        const SizedBox(height: 4),
                        ResumenCalificacionProfesional(
                          promedio: seleccionado.calificacion,
                          cantidad: seleccionado.cantidadCalificaciones,
                          compacto: true,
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
                                    color: TemaPsicobloom.colorTextoSecundario,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  BotonFavoritoProfesional(
                    profesional: seleccionado,
                    esFavorito: esFavorito,
                    estaProcesando: estaProcesandoFavorito,
                    alAlternar: () => _alternarFavorito(seleccionado),
                    tamanoIcono: 22,
                    compacto: true,
                  ),
                ],
              ),
              if (areaSeleccionada != null && areaSeleccionada.esAgrupada) ...[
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
                      _etiquetaVerProfesionalesArea(areaSeleccionada),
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
                alSolicitarRuta: () => unawaited(_calcularRutaSeleccionada()),
                alVerPerfil: () => _abrirPerfilPublico(seleccionado),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _construirMensajeSeleccionUbicacion() {
    return const Padding(
      key: Key('mensajeSeleccionUbicacionMapa'),
      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: TemaPsicobloom.colorPrincipal,
            size: 18,
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Toca un punto del mapa para ver quién atiende ahí.',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: TemaPsicobloom.colorTextoSecundario,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirBannerEstadoRadio({
    required ResultadoBusquedaRadioMapa resultado,
    VoidCallback? alActualizarDialogo,
  }) {
    final radioKm = resultado.radioEfectivoKm;
    if (radioKm == null) return const SizedBox.shrink();
    final cantidad = resultado.resultados.length;

    return Container(
      key: const Key('bannerRadioEfectivoMapa'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorLavanda.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: TemaPsicobloom.colorPrincipal.withValues(alpha: 0.28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.radar_rounded,
                size: 17,
                color: TemaPsicobloom.colorPrincipal,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Encontramos $cantidad ${cantidad == 1 ? "profesional" : "profesionales"} a menos de $radioKm km.',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: TemaPsicobloom.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          if (resultado.fueAmpliada) ...[
            const SizedBox(height: 4),
            const Text(
              'Ampliamos la búsqueda para darte opciones.',
              key: Key('avisoAmpliacionRadioMapa'),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: TemaPsicobloom.colorPrincipalOscuro,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirBannerRadioAmpliado({
    required ResultadoBusquedaRadioMapa resultado,
    required VoidCallback alActualizarDialogo,
  }) {
    final radioKm = resultado.radioEfectivoKm;
    if (radioKm == null) return const SizedBox.shrink();
    return Container(
      key: const Key('avisoSeleccionMapaAmpliado'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: const BoxDecoration(
        color: TemaPsicobloom.colorSuperficie,
        border: Border(top: BorderSide(color: TemaPsicobloom.colorBorde)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _construirBannerEstadoRadio(
            resultado: resultado,
            alActualizarDialogo: alActualizarDialogo,
          ),
          const SizedBox(height: 4),
          const Text(
            'Toca un punto del mapa para ver quién atiende ahí.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              color: TemaPsicobloom.colorTextoSecundario,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirPanelAlternativaExterior({
    required bool compacto,
    BuildContext? contextoPanel,
    VoidCallback? alActualizarDialogo,
    bool cerrarDialogoAlAbrirPerfil = false,
  }) {
    final resultadoRadio = _resultadoBusquedaRadio;
    final cercanos =
        resultadoRadio?.resultados ?? const <ProfesionalCercanoMapa>[];
    final ubicaciones =
        resultadoRadio?.ubicaciones ?? const <UbicacionCercanaMapa>[];
    final cercanosPorId = <String, ProfesionalCercanoMapa>{
      for (final item in cercanos) item.profesional.id: item,
    };
    final alturaMaximaLista = compacto
        ? (MediaQuery.sizeOf(context).height * 0.24).clamp(112.0, 175.0)
        : 260.0;

    return Container(
      key: Key(
        compacto ? 'estadoVacioZonaMapaAmpliado' : 'estadoVacioZonaMapa',
      ),
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: compacto ? 12 : 14,
        vertical: compacto ? 10 : 14,
      ),
      decoration: BoxDecoration(
        color: compacto
            ? TemaPsicobloom.colorSuperficie
            : TemaPsicobloom.colorFondo,
        borderRadius: compacto ? null : BorderRadius.circular(14),
        border: compacto
            ? const Border(top: BorderSide(color: TemaPsicobloom.colorBorde))
            : Border.all(color: TemaPsicobloom.colorBorde),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.near_me_outlined,
                  color: TemaPsicobloom.colorPrincipal,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Estas son las opciones que encontramos.',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: TemaPsicobloom.colorTexto,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'La distancia por calles puede ser diferente.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: TemaPsicobloom.colorTextoSecundario,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: alturaMaximaLista),
            child: ListenableBuilder(
              listenable: Listenable.merge(<Listenable>[
                GestorFavoritos.instancia.favoritos,
                GestorFavoritos.instancia.enProceso,
              ]),
              builder: (context, _) {
                final tarjetas = <Widget>[];
                if (ubicaciones.isNotEmpty) {
                  for (final ubicacionCercana in ubicaciones) {
                    if (ubicacionCercana.cantidadProfesionales > 5) {
                      tarjetas.add(
                        _construirTarjetaUbicacionCercanaAgrupada(
                          ubicacionCercana: ubicacionCercana,
                          contextoPanel: contextoPanel,
                          alActualizarDialogo: alActualizarDialogo,
                          cerrarDialogoAlAbrirPerfil:
                              cerrarDialogoAlAbrirPerfil,
                        ),
                      );
                    } else {
                      final ordenados =
                          ubicacionCercana.ubicacion.profesionales.toList(
                            growable: false,
                          )..sort((a, b) {
                            final distA =
                                cercanosPorId[a.id]?.distanciaMetros ??
                                ubicacionCercana.distanciaMetros;
                            final distB =
                                cercanosPorId[b.id]?.distanciaMetros ??
                                ubicacionCercana.distanciaMetros;
                            final compDist = distA.compareTo(distB);
                            if (compDist != 0) return compDist;
                            return AgrupadorMapaProfesionales.compararProfesionalesPorNombre(
                              a,
                              b,
                            );
                          });
                      for (final profesional in ordenados) {
                        final cercano =
                            cercanosPorId[profesional.id] ??
                            ProfesionalCercanoMapa(
                              profesional: profesional,
                              distanciaMetros: ubicacionCercana.distanciaMetros,
                            );
                        tarjetas.add(
                          _construirTarjetaProfesionalCercano(
                            cercano: cercano,
                            contextoPanel: contextoPanel,
                            alActualizarDialogo: alActualizarDialogo,
                            cerrarDialogoAlAbrirPerfil:
                                cerrarDialogoAlAbrirPerfil,
                          ),
                        );
                      }
                    }
                  }
                } else {
                  for (final cercano in cercanos) {
                    tarjetas.add(
                      _construirTarjetaProfesionalCercano(
                        cercano: cercano,
                        contextoPanel: contextoPanel,
                        alActualizarDialogo: alActualizarDialogo,
                        cerrarDialogoAlAbrirPerfil: cerrarDialogoAlAbrirPerfil,
                      ),
                    );
                  }
                }

                return SingleChildScrollView(
                  key: Key(
                    compacto
                        ? 'listaCercanosAlternativaAmpliado'
                        : 'listaCercanosAlternativaMapa',
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (
                        var indice = 0;
                        indice < tarjetas.length;
                        indice++
                      ) ...[
                        if (indice > 0) const SizedBox(height: 8),
                        tarjetas[indice],
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                key: Key(
                  compacto
                      ? 'botonLimpiarZonaVaciaAmpliado'
                      : 'botonLimpiarZonaVaciaMapa',
                ),
                onPressed: () => _limpiarBusquedaZona(
                  alActualizarDialogo: alActualizarDialogo,
                ),
                icon: const Icon(Icons.public_rounded, size: 16),
                label: const Text('Ver todos'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaUbicacionCercanaAgrupada({
    required UbicacionCercanaMapa ubicacionCercana,
    BuildContext? contextoPanel,
    VoidCallback? alActualizarDialogo,
    bool cerrarDialogoAlAbrirPerfil = false,
  }) {
    final ubicacion = ubicacionCercana.ubicacion;
    final estaSeleccionada =
        _idAreaSeleccionadaMapa == ubicacion.id ||
        (_idProfesionalSeleccionadoMapa != null &&
            ubicacion.profesionales.any(
              (p) => p.id == _idProfesionalSeleccionadoMapa,
            ));

    return Material(
      color: estaSeleccionada
          ? TemaPsicobloom.colorLavanda.withValues(alpha: 0.45)
          : TemaPsicobloom.colorSuperficie,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: Key('itemUbicacionCercana_${ubicacion.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => _abrirUbicacionCercanaEnPanel(
          ubicacion,
          contextoPanel: contextoPanel,
          alActualizarDialogo: alActualizarDialogo,
          cerrarDialogoAlAbrirPerfil: cerrarDialogoAlAbrirPerfil,
        ),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: estaSeleccionada
                  ? TemaPsicobloom.colorPrincipal
                  : TemaPsicobloom.colorBorde,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: TemaPsicobloom.colorLavanda,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${ubicacion.cantidadProfesionales}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: TemaPsicobloom.colorPrincipalOscuro,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ubicacion.titulo,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: TemaPsicobloom.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          ubicacion.cantidadProfesionales == 1
                              ? '1 profesional atiende aquí.'
                              : '${ubicacion.cantidadProfesionales} profesionales atienden aquí.',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: TemaPsicobloom.colorTextoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: TemaPsicobloom.colorLavanda,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  ubicacionCercana.textoDistanciaLugarBuscado,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: TemaPsicobloom.colorPrincipalOscuro,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton.icon(
                    key: Key(
                      'botonVerProfesionalesUbicacionCercana_${ubicacion.id}',
                    ),
                    onPressed: () => _abrirUbicacionCercanaEnPanel(
                      ubicacion,
                      contextoPanel: contextoPanel,
                      alActualizarDialogo: alActualizarDialogo,
                      cerrarDialogoAlAbrirPerfil: cerrarDialogoAlAbrirPerfil,
                    ),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    icon: const Icon(Icons.groups_2_outlined, size: 15),
                    label: const Text(
                      'Ver profesionales',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirTarjetaProfesionalCercano({
    required ProfesionalCercanoMapa cercano,
    BuildContext? contextoPanel,
    VoidCallback? alActualizarDialogo,
    bool cerrarDialogoAlAbrirPerfil = false,
  }) {
    final profesional = cercano.profesional;
    final seleccionado = _idProfesionalSeleccionadoMapa == profesional.id;
    final esFavorito = GestorFavoritos.instancia.esFavoritoProfesional(
      profesional,
    );
    final procesandoFav = GestorFavoritos.instancia.estaProcesando(
      profesional.id,
      idAlterno: profesional.idProfesionalEfectivo,
    );
    final direccion = profesional.direccionConsultorio.trim();
    final especialidad = profesional.especialidades.isNotEmpty
        ? profesional.especialidades.join(', ')
        : profesional.especialidad;

    return Material(
      color: seleccionado
          ? TemaPsicobloom.colorLavanda.withValues(alpha: 0.45)
          : TemaPsicobloom.colorSuperficie,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: Key('itemProfesionalCercano_${profesional.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          _seleccionarProfesionalEnMapa(profesional.id);
          alActualizarDialogo?.call();
        },
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: seleccionado
                  ? TemaPsicobloom.colorPrincipal
                  : TemaPsicobloom.colorBorde,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profesional.nombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: TemaPsicobloom.colorTexto,
                          ),
                        ),
                        Text(
                          especialidad,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: TemaPsicobloom.colorTextoSecundario,
                          ),
                        ),
                        if (direccion.isNotEmpty)
                          Text(
                            direccion,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: TemaPsicobloom.colorTextoSecundario,
                            ),
                          ),
                      ],
                    ),
                  ),
                  BotonFavoritoProfesional(
                    claveBoton: Key('botonFavoritoCercano_${profesional.id}'),
                    profesional: profesional,
                    esFavorito: esFavorito,
                    estaProcesando: procesandoFav,
                    alAlternar: () => _alternarFavorito(profesional),
                    tamanoIcono: 20,
                    compacto: true,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: TemaPsicobloom.colorLavanda,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  cercano.textoDistanciaLugarBuscado,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: TemaPsicobloom.colorPrincipalOscuro,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton(
                    key: Key('botonVerPerfilCercano_${profesional.id}'),
                    onPressed: () {
                      _seleccionarProfesionalEnMapa(profesional.id);
                      if (cerrarDialogoAlAbrirPerfil &&
                          contextoPanel != null &&
                          Navigator.of(contextoPanel).canPop()) {
                        Navigator.of(contextoPanel).pop();
                      }
                      _abrirPerfilPublico(profesional);
                    },
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: const Text(
                      'Ver perfil',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  ElevatedButton.icon(
                    key: Key('botonComoLlegarCercano_${profesional.id}'),
                    onPressed: () {
                      _seleccionarProfesionalEnMapa(profesional.id);
                      alActualizarDialogo?.call();
                      unawaited(_calcularRutaSeleccionada());
                    },
                    style: ElevatedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    icon: const Icon(Icons.directions_outlined, size: 15),
                    label: const Text(
                      'Cómo llegar',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
