import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:image_picker/image_picker.dart';

import 'package:boom/nucleo/componentes/dialogo_camara_web.dart';
import 'package:boom/nucleo/componentes/mapa_geoapify.dart';
import 'package:boom/nucleo/servicios/servicio_geoapify.dart';
import 'package:boom/modelos/especialidad.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/componentes/avatar_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_perfil_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_perfil_publico_profesional.dart';
import 'package:boom/modulos/profesional/componentes/menu_y_ajustes_profesional.dart';
import 'package:boom/modulos/profesional/controladores/controlador_citas_profesional.dart';
import 'package:boom/modulos/profesional/controladores/controlador_disponibilidad_profesional.dart';
import 'package:boom/modulos/profesional/controladores/controlador_perfil_profesional.dart';
import 'package:boom/modulos/profesional/modelos/cita_profesional.dart';
import 'package:boom/modulos/profesional/modelos/horario_disponibilidad.dart';
import 'package:boom/modulos/profesional/modelos/perfil_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_avisos_telegram.dart';
import 'package:boom/modulos/profesional/servicios/servicio_cobro_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_perfil_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_ubicacion_consultorio.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/componentes/hoja_exportacion_horarios_citas.dart';
import 'package:boom/nucleo/componentes/tarjeta_preferencias_notificaciones.dart';
import 'package:boom/nucleo/servicios/servicio_exportacion_agenda_citas.dart';
import 'package:boom/nucleo/servicios/servicio_importacion_horarios.dart';
import 'package:boom/nucleo/servicios/gestor_ubicacion_sesion_paciente.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/modulos/paciente/componentes/resumen_calificacion_profesional.dart';
import 'package:boom/modulos/paciente/servicios/servicio_calificaciones_paciente.dart';
import 'package:boom/repositorios/repositorio_especialidades.dart';

/// Pantalla para editar el perfil del profesional, organizada en cuatro secciones:
/// 1. Fotografia
/// 2. Datos profesionales
/// 3. Especialidades y servicios
/// 4. Modalidad y consultorio
class PantallaPerfilProfesional extends StatefulWidget {
  final PerfilProfesional? perfilInicial;
  final String? aprobacionInicial;
  final ResumenCalificacionProfesionalDto? resumenCalificacion;
  final ServicioPerfilProfesional servicio;
  final RepositorioEspecialidades repositorioEspecialidades;
  final ServicioUbicacionConsultorio servicioUbicacion;
  final ServicioAvisosTelegram servicioTelegram;
  final ServicioCobroProfesional servicioCobro;
  final ServicioGeoapify servicioGeoapify;
  final bool mostrarMapaInteractivo;
  final bool esVistaIntegrada;
  final Future<ImagenCrudaPaciente?> Function(BuildContext)?
  capturadorCamaraWeb;
  final ValueChanged<PerfilProfesional>? alActualizarPerfil;
  final VoidCallback? alCerrarSesion;
  final bool estaCerrandoSesion;
  final ControladorDisponibilidadProfesional? controladorDisponibilidad;
  final ControladorCitasProfesional? controladorCitas;
  final SelectorArchivosHorarios selectorArchivos;
  final GuardadorArchivoExportacion guardadorArchivo;
  final ValueChanged<DateTime?>? alIrAAgendaConFecha;
  final ServicioNotificacionesSistema servicioNotificaciones;
  final SeccionPerfilProfesional? seccionEnfocada;
  final int disparadorEnfoque;
  final Widget? botonMenuIzquierdo;
  final Widget? botonNotificacionesDerecho;

  /// Cuando se indica una seccion, muestra unicamente esa seccion enfocada
  /// (por ejemplo, solo datos personales en Perfil o una ventana dedicada
  /// desde el menu hamburguesa). Si es null, conserva la vista completa.
  final SeccionPerfilProfesional? seccionUnica;

  /// Permite recargar el perfil cuando se guarda un cambio en otra ventana.
  final int versionSincronizacion;

  const PantallaPerfilProfesional({
    super.key,
    this.perfilInicial,
    this.aprobacionInicial,
    this.resumenCalificacion,
    this.servicio = const ServicioPerfilProfesional(),
    this.repositorioEspecialidades = const RepositorioEspecialidadesSupabase(),
    this.servicioUbicacion = const ServicioUbicacionConsultorio(),
    this.servicioTelegram = const ServicioAvisosTelegram(),
    this.servicioCobro = const ServicioCobroProfesional(),
    this.servicioGeoapify = const ServicioGeoapify(),
    this.mostrarMapaInteractivo = true,
    this.esVistaIntegrada = false,
    this.capturadorCamaraWeb,
    this.alActualizarPerfil,
    this.alCerrarSesion,
    this.estaCerrandoSesion = false,
    this.controladorDisponibilidad,
    this.controladorCitas,
    this.selectorArchivos =
        ServicioImportacionHorarios.seleccionarArchivosCsvOExcel,
    this.guardadorArchivo =
        ServicioExportacionAgendaCitas.guardarArchivoEnDispositivo,
    this.alIrAAgendaConFecha,
    this.servicioNotificaciones = const ServicioNotificacionesSistema(),
    this.seccionEnfocada,
    this.disparadorEnfoque = 0,
    this.botonMenuIzquierdo,
    this.botonNotificacionesDerecho,
    this.seccionUnica,
    this.versionSincronizacion = 0,
  });

  @override
  State<PantallaPerfilProfesional> createState() =>
      _PantallaPerfilProfesionalState();
}

class _PantallaPerfilProfesionalState extends State<PantallaPerfilProfesional> {
  final _claveFormulario = GlobalKey<FormState>();
  late final TextEditingController _controladorNombre;
  late final TextEditingController _controladorApellido;
  late final TextEditingController _controladorRegistro;
  late final TextEditingController _controladorAniosExperiencia;
  late final TextEditingController _controladorTelefono;
  late final TextEditingController _controladorDescripcion;
  late final TextEditingController _controladorServicios;
  late final TextEditingController _controladorDireccion;
  late final TextEditingController _controladorLatitud;
  late final TextEditingController _controladorLongitud;
  late final TextEditingController _controladorPrecioConsulta;
  late final TextEditingController _controladorMontoAdelanto;
  late final TextEditingController _controladorBancoBeneficiario;
  late final TextEditingController _controladorTitularBeneficiario;
  late final TextEditingController _controladorTipoCuentaBeneficiario;
  late final TextEditingController _controladorNumeroCuentaReferencia;

  late final ControladorPerfilProfesional _controlador;
  ControladorDisponibilidadProfesional? _controladorDisponibilidadPropio;
  bool _estaGestionandoArchivosHorarios = false;
  bool _requiereAdelanto = false;
  bool _buscandoDireccion = false;
  List<DireccionGeoapify> _direccionesEncontradas = const [];
  String? _avisoDireccion;
  double? _ultimaLatitudSincronizada;
  double? _ultimaLongitudSincronizada;
  final Map<SeccionPerfilProfesional, GlobalKey> _clavesSecciones = {
    for (final seccion in SeccionPerfilProfesional.values) seccion: GlobalKey(),
  };
  SeccionPerfilProfesional? _seccionResaltada;
  Timer? _temporizadorResalte;

  @override
  void initState() {
    super.initState();
    final inicial = widget.perfilInicial;
    _ultimaLatitudSincronizada = inicial?.latitud;
    _ultimaLongitudSincronizada = inicial?.longitud;
    _controladorNombre = TextEditingController(text: inicial?.nombre ?? '');
    _controladorApellido = TextEditingController(text: inicial?.apellido ?? '');
    _controladorRegistro = TextEditingController(
      text: inicial?.numeroRegistro ?? '',
    );
    _controladorAniosExperiencia = TextEditingController(
      text: inicial?.aniosExperiencia?.toString() ?? '',
    );
    _controladorTelefono = TextEditingController(
      text: inicial?.telefonoContacto ?? '',
    );
    _controladorDescripcion = TextEditingController(
      text: inicial?.descripcion ?? '',
    );
    _controladorServicios = TextEditingController(
      text: inicial?.servicios ?? '',
    );
    _controladorDireccion = TextEditingController(
      text: inicial?.direccionConsultorio ?? '',
    );
    _controladorLatitud = TextEditingController(
      text: inicial?.latitud?.toStringAsFixed(6) ?? '',
    );
    _controladorLongitud = TextEditingController(
      text: inicial?.longitud?.toStringAsFixed(6) ?? '',
    );
    _controladorPrecioConsulta = TextEditingController();
    _controladorMontoAdelanto = TextEditingController();
    _controladorBancoBeneficiario = TextEditingController();
    _controladorTitularBeneficiario = TextEditingController();
    _controladorTipoCuentaBeneficiario = TextEditingController();
    _controladorNumeroCuentaReferencia = TextEditingController();

    _controlador = ControladorPerfilProfesional(
      servicio: widget.servicio,
      repositorioEspecialidades: widget.repositorioEspecialidades,
      servicioUbicacion: widget.servicioUbicacion,
      servicioTelegram: widget.servicioTelegram,
      servicioCobro: widget.servicioCobro,
      perfilInicial: inicial,
    );
    _controlador.addListener(_sincronizarVista);
    unawaited(_inicializarDatos());
    if (widget.seccionEnfocada != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.seccionEnfocada != null) {
          _desplazarASeccion(widget.seccionEnfocada!);
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant PantallaPerfilProfesional oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.versionSincronizacion != oldWidget.versionSincronizacion) {
      unawaited(_inicializarDatos());
    }
    if (widget.seccionEnfocada != null &&
        (widget.disparadorEnfoque != oldWidget.disparadorEnfoque ||
            widget.seccionEnfocada != oldWidget.seccionEnfocada)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.seccionEnfocada != null) {
          _desplazarASeccion(widget.seccionEnfocada!);
        }
      });
    }
  }

  void _desplazarASeccion(SeccionPerfilProfesional seccion) {
    final contextoObjetivo = _clavesSecciones[seccion]?.currentContext;
    if (contextoObjetivo != null) {
      Scrollable.ensureVisible(
        contextoObjetivo,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
        alignment: 0.08,
      );
    }
    _temporizadorResalte?.cancel();
    setState(() => _seccionResaltada = seccion);
    _temporizadorResalte = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) {
        setState(() => _seccionResaltada = null);
      }
    });
  }

  Widget _envolverSeccionNavegable(
    SeccionPerfilProfesional seccion,
    Widget hijo,
  ) {
    final resaltada = _seccionResaltada == seccion;
    return KeyedSubtree(
      key: _clavesSecciones[seccion],
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: resaltada
              ? [
                  BoxShadow(
                    color: context.paleta.colorPrincipal.withValues(
                      alpha: 0.24,
                    ),
                    blurRadius: 16,
                    spreadRadius: 1,
                  ),
                ]
              : const [],
        ),
        child: hijo,
      ),
    );
  }

  Future<void> _inicializarDatos() async {
    await _controlador.inicializar();
    if (!mounted) {
      return;
    }
    final p = _controlador.perfil;
    if (p != null) {
      _ultimaLatitudSincronizada = p.latitud;
      _ultimaLongitudSincronizada = p.longitud;
      _controladorNombre.text = p.nombre;
      _controladorApellido.text = p.apellido;
      _controladorRegistro.text = p.numeroRegistro ?? '';
      _controladorAniosExperiencia.text = p.aniosExperiencia?.toString() ?? '';
      _controladorTelefono.text = p.telefonoContacto ?? '';
      _controladorDescripcion.text = p.descripcion ?? '';
      _controladorServicios.text = p.servicios ?? '';
      _controladorDireccion.text = p.direccionConsultorio ?? '';
      _controladorLatitud.text = p.latitud?.toStringAsFixed(6) ?? '';
      _controladorLongitud.text = p.longitud?.toStringAsFixed(6) ?? '';
      widget.alActualizarPerfil?.call(p);
    }
    _sincronizarCamposCobro();
  }

  void _sincronizarCamposCobro() {
    final cobro = _controlador.configuracionCobro;
    _requiereAdelanto = cobro.requiereAdelanto;
    _controladorPrecioConsulta.text = cobro.precioConsulta != null
        ? cobro.precioConsulta!.toStringAsFixed(2)
        : '';
    _controladorMontoAdelanto.text = cobro.montoAdelanto != null
        ? cobro.montoAdelanto!.toStringAsFixed(2)
        : '';
    _controladorBancoBeneficiario.text = cobro.bancoBeneficiario ?? '';
    _controladorTitularBeneficiario.text = cobro.titularBeneficiario ?? '';
    _controladorTipoCuentaBeneficiario.text =
        cobro.tipoCuentaBeneficiario ?? '';
    _controladorNumeroCuentaReferencia.text =
        cobro.numeroCuentaReferencia ?? '';
  }

  void _sincronizarVista() {
    if (!mounted) {
      return;
    }
    final lat = _controlador.latitudSeleccionada;
    final lng = _controlador.longitudSeleccionada;
    final cambiaronCoordenadas =
        lat != _ultimaLatitudSincronizada || lng != _ultimaLongitudSincronizada;
    if (cambiaronCoordenadas) {
      _ultimaLatitudSincronizada = lat;
      _ultimaLongitudSincronizada = lng;
      if (lat != null && lng != null) {
        final latTxt = lat.toStringAsFixed(6);
        final lngTxt = lng.toStringAsFixed(6);
        if (_controladorLatitud.text != latTxt) {
          _controladorLatitud.text = latTxt;
        }
        if (_controladorLongitud.text != lngTxt) {
          _controladorLongitud.text = lngTxt;
        }
      }
    }
    setState(() {});
  }

  void _actualizarCoordenadasDesdeTexto() {
    final lat = double.tryParse(
      _controladorLatitud.text.trim().replaceAll(',', '.'),
    );
    final lng = double.tryParse(
      _controladorLongitud.text.trim().replaceAll(',', '.'),
    );
    if (lat != null &&
        lng != null &&
        lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180) {
      _ultimaLatitudSincronizada = lat;
      _ultimaLongitudSincronizada = lng;
      _controlador.seleccionarCoordenadasManuales(lat, lng);
    }
  }

  ControladorDisponibilidadProfesional get _controladorDisponibilidadEfectivo {
    if (widget.controladorDisponibilidad != null) {
      return widget.controladorDisponibilidad!;
    }
    return _controladorDisponibilidadPropio ??=
        ControladorDisponibilidadProfesional();
  }

  @override
  void dispose() {
    _temporizadorResalte?.cancel();
    _controlador.removeListener(_sincronizarVista);
    _controlador.dispose();
    _controladorDisponibilidadPropio?.dispose();
    _controladorNombre.dispose();
    _controladorApellido.dispose();
    _controladorRegistro.dispose();
    _controladorAniosExperiencia.dispose();
    _controladorTelefono.dispose();
    _controladorDescripcion.dispose();
    _controladorServicios.dispose();
    _controladorDireccion.dispose();
    _controladorLatitud.dispose();
    _controladorLongitud.dispose();
    _controladorPrecioConsulta.dispose();
    _controladorMontoAdelanto.dispose();
    _controladorBancoBeneficiario.dispose();
    _controladorTitularBeneficiario.dispose();
    _controladorTipoCuentaBeneficiario.dispose();
    _controladorNumeroCuentaReferencia.dispose();
    super.dispose();
  }

  Future<void> _abrirMenuFotografia() async {
    if (_controlador.ocupado) return;
    FocusScope.of(context).unfocus();

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.paleta.colorSuperficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (contextoHoja) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.paleta.colorBorde,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    contextoHoja.tr('Cambiar foto', 'Change photo'),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: context.paleta.colorTexto,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  key: const Key('opcionFotoGaleriaProfesional'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: context.paleta.colorLavanda,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.photo_library_outlined,
                      color: context.paleta.colorPrincipal,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    contextoHoja.tr(
                      'Elegir de la galería',
                      'Choose from gallery',
                    ),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: context.paleta.colorTexto,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(contextoHoja);
                    unawaited(_elegirFoto(ImageSource.gallery));
                  },
                ),
                ListTile(
                  key: const Key('opcionFotoCamaraProfesional'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: context.paleta.colorLavanda,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.photo_camera_outlined,
                      color: context.paleta.colorPrincipal,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    contextoHoja.tr('Tomar foto', 'Take photo'),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: context.paleta.colorTexto,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(contextoHoja);
                    unawaited(_elegirFoto(ImageSource.camera));
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _elegirFoto(ImageSource origen) async {
    final usarCamaraWeb =
        origen == ImageSource.camera &&
        (widget.capturadorCamaraWeb != null || kIsWeb);

    final bool subida;
    if (usarCamaraWeb) {
      final capturador = widget.capturadorCamaraWeb ?? mostrarDialogoCamaraWeb;
      subida = await _controlador.seleccionarYSubirFotografiaDesdeCaptura(
        () async {
          try {
            final imagen = await capturador(context);
            return imagen?.bytes;
          } on ErrorPerfilPaciente catch (error) {
            throw ErrorPerfilProfesional(error.mensaje);
          }
        },
      );
    } else {
      subida = await _controlador.seleccionarYSubirFotografia(origen: origen);
    }
    if (!mounted) {
      return;
    }
    if (subida && _controlador.perfil != null) {
      widget.alActualizarPerfil?.call(_controlador.perfil!);
    }
    if (subida && _controlador.mensajeExito != null) {
      _mostrarSnackBar(_controlador.mensajeExito!, esError: false);
    } else if (_controlador.mensajeError != null) {
      _mostrarSnackBar(_controlador.mensajeError!, esError: true);
    }
  }

  Future<void> _obtenerUbicacionDispositivo() async {
    GestorUbicacionSesionPaciente.instancia.establecerHabilitada(true);
    final obtenida = await _controlador.usarUbicacionActualDispositivo();
    if (!mounted) {
      return;
    }
    if (!obtenida) {
      GestorUbicacionSesionPaciente.instancia.establecerHabilitada(false);
    }
    if (_controlador.avisoUbicacion != null) {
      _mostrarSnackBar(_controlador.avisoUbicacion!, esError: !obtenida);
    }
  }

  Future<void> _alternarGpsConsultorio() async {
    final activo =
        GestorUbicacionSesionPaciente.instancia.ubicacionHabilitada.value;
    if (activo) {
      GestorUbicacionSesionPaciente.instancia.establecerHabilitada(false);
      _mostrarSnackBar(
        context.tr(
          'GPS desactivado. Puedes marcar tu consultorio en el mapa o volver a activarlo cuando quieras.',
          'GPS turned off. You can pick your office on the map or enable it again anytime.',
        ),
        esError: false,
      );
      return;
    }
    await _obtenerUbicacionDispositivo();
  }

  Future<void> _buscarDireccion() async {
    final texto = _controladorDireccion.text.trim();
    setState(() {
      _buscandoDireccion = true;
      _avisoDireccion = null;
      _direccionesEncontradas = const [];
    });
    try {
      final resultados = await widget.servicioGeoapify.buscarDireccion(texto);
      if (!mounted || _controladorDireccion.text.trim() != texto) {
        return;
      }
      setState(() {
        _direccionesEncontradas = resultados;
        _avisoDireccion = resultados.isEmpty
            ? 'No encontramos esa dirección. Prueba con una calle o selecciona el punto en el mapa.'
            : 'Selecciona un resultado y comprueba la ubicación del consultorio.';
      });
    } catch (error) {
      if (mounted && _controladorDireccion.text.trim() == texto) {
        setState(() {
          _avisoDireccion = error is ErrorGeoapify
              ? error.mensaje
              : 'No se pudo buscar la dirección.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _buscandoDireccion = false);
      }
    }
  }

  Future<void> _guardarFormulario() async {
    if (_buscandoDireccion ||
        _controlador.ocupado ||
        !(_claveFormulario.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();

    final guardado = await _controlador.guardarPerfil(
      nombre: _controladorNombre.text,
      apellido: _controladorApellido.text,
      numeroRegistro: _controladorRegistro.text,
      descripcion: _controladorDescripcion.text,
      textoAniosExperiencia: _controladorAniosExperiencia.text,
      telefonoContacto: _controladorTelefono.text,
      servicios: _controladorServicios.text,
      direccionConsultorio: _controladorDireccion.text,
      textoLatitud: _controladorLatitud.text,
      textoLongitud: _controladorLongitud.text,
    );
    if (!mounted) {
      return;
    }
    if (guardado && _controlador.perfil != null) {
      widget.alActualizarPerfil?.call(_controlador.perfil!);
    }
    if (guardado && _controlador.mensajeExito != null) {
      _mostrarSnackBar(_controlador.mensajeExito!, esError: false);
    } else if (_controlador.mensajeError != null) {
      _mostrarSnackBar(_controlador.mensajeError!, esError: true);
    }
  }

  void _previsualizarPerfilPublico() {
    final nombresEsp = _controlador.catalogoEspecialidades
        .where(
          (e) => _controlador.especialidadesSeleccionadasIds.contains(e.id),
        )
        .map((e) => e.nombre)
        .toList();
    final lat = double.tryParse(
      _controladorLatitud.text.trim().replaceAll(',', '.'),
    );
    final lng = double.tryParse(
      _controladorLongitud.text.trim().replaceAll(',', '.'),
    );
    final tieneCoords = lat != null && lng != null;

    final vistaPrevia = Profesional(
      id: _controlador.perfil?.id ?? 'vista-previa',
      idProfesional: _controlador.perfil?.idProfesional,
      nombre:
          '${_controladorNombre.text.trim()} ${_controladorApellido.text.trim()}'
              .trim(),
      especialidad: nombresEsp.isNotEmpty
          ? nombresEsp.join(', ')
          : 'Psicología General',
      especialidades: nombresEsp,
      modalidad: _controlador.modalidadSeleccionada,
      descripcion: _controladorDescripcion.text.trim(),
      servicios: _controladorServicios.text.trim(),
      aniosExperiencia: int.tryParse(_controladorAniosExperiencia.text.trim()),
      fotoUrl: _controlador.perfil?.fotoUrl,
      calificacion: widget.resumenCalificacion?.promedioCalificacion,
      cantidadCalificaciones:
          widget.resumenCalificacion?.cantidadCalificaciones,
      disponibilidadTexto: 'Vista previa de tu perfil',
      distanciaTexto: _controladorDireccion.text.trim().isNotEmpty
          ? _controladorDireccion.text.trim()
          : 'Ubicación por confirmar',
      direccionConsultorio: _controladorDireccion.text.trim(),
      latitud: lat ?? 0.0,
      longitud: lng ?? 0.0,
      tieneUbicacion: tieneCoords,
    );

    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PantallaPerfilPublicoProfesional(
          profesional: vistaPrevia,
          mostrarMapaInteractivo: widget.mostrarMapaInteractivo,
          esVistaPreviaProfesional: true,
        ),
      ),
    );
  }

  Future<void> _importarArchivosHorariosDesdePerfil() async {
    if (_estaGestionandoArchivosHorarios) return;
    setState(() => _estaGestionandoArchivosHorarios = true);
    try {
      final archivos = await widget.selectorArchivos();
      if (archivos.isEmpty || !mounted) {
        return;
      }

      final controladorDisp = _controladorDisponibilidadEfectivo;
      final resultado = await controladorDisp.importarHorariosDesdeArchivos(
        archivos,
      );
      if (!mounted) return;

      final fechaPrimera = resultado.horariosNuevos.isNotEmpty
          ? HorarioDisponibilidad.normalizarFechaSoloDia(
              resultado.horariosNuevos.first.fecha,
            )
          : null;

      // Detiene el indicador de carga antes de abrir el resumen modal
      setState(() => _estaGestionandoArchivosHorarios = false);

      await DialogosArchivosAgendaBloom.mostrarResumenImportacion(
        context: context,
        resultado: resultado,
        alIrAAgenda: widget.alIrAAgendaConFecha != null
            ? () => widget.alIrAAgendaConFecha!(fechaPrimera)
            : null,
      );
    } catch (_) {
      if (mounted) {
        _mostrarSnackBar(
          'No se pudieron procesar los archivos seleccionados. Verifica que sean CSV o Excel (.xlsx).',
          esError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _estaGestionandoArchivosHorarios = false);
      }
    }
  }

  Future<void> _descargarPlantillaHorariosDesdePerfil() async {
    if (_estaGestionandoArchivosHorarios) return;
    final formato =
        await DialogosArchivosAgendaBloom.mostrarSelectorFormatoPlantilla(
          context: context,
        );
    if (formato == null || !mounted) return;

    setState(() => _estaGestionandoArchivosHorarios = true);
    try {
      final plantilla = ServicioExportacionAgendaCitas.generarPlantillaHorarios(
        formato: formato,
        referenciaEcuador: _controladorDisponibilidadEfectivo.ahoraEnEcuador,
      );
      final ruta = await widget.guardadorArchivo(
        nombreArchivo: plantilla.nombreArchivo,
        bytes: plantilla.bytes,
        tipoMime: plantilla.formato.tipoMime,
        tituloDialogo: 'Guardar plantilla de horarios',
      );
      if (mounted && ruta != null) {
        _mostrarSnackBar(
          'Plantilla ${plantilla.formato.nombreCorto} guardada (${plantilla.nombreArchivo}).',
          esError: false,
        );
      }
    } catch (_) {
      if (mounted) {
        _mostrarSnackBar(
          'No se pudo guardar la plantilla en tu dispositivo.',
          esError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _estaGestionandoArchivosHorarios = false);
      }
    }
  }

  Future<void> _exportarHorariosDesdePerfil() async {
    if (_estaGestionandoArchivosHorarios) return;
    final controladorDisp = _controladorDisponibilidadEfectivo;
    if (!controladorDisp.cargaInicialRealizada &&
        !controladorDisp.estaCargando &&
        widget.controladorDisponibilidad != null) {
      await controladorDisp.cargarHorarios();
    }
    if (!mounted) return;

    final citasActuales =
        widget.controladorCitas?.citas ?? const <CitaProfesional>[];
    final formato =
        await DialogosArchivosAgendaBloom.mostrarSelectorFormatoExportacion(
          context: context,
          titulo: 'Descargar mis horarios y citas',
          subtitulo: 'Archivo sincronizado con tus turnos vigentes y citas actualizadas.',
          totalRegistros: controladorDisp.horarios.length,
          prefijoClaveOpcion: 'opcionExportarPerfilProfesional',
        );
    if (formato == null || !mounted) return;

    setState(() => _estaGestionandoArchivosHorarios = true);
    try {
      final nombreProf =
          '${_controladorNombre.text.trim()} ${_controladorApellido.text.trim()}'
              .trim();
      final archivo = ServicioExportacionAgendaCitas.generarReporteProfesional(
        formato: formato,
        horarios: controladorDisp.horarios,
        citas: citasActuales,
        diasNoLaborables: controladorDisp.mapaDiasNoLaborables,
        nombreProfesional: nombreProf.isNotEmpty
            ? nombreProf
            : (_controlador.perfil?.nombreCompleto ?? 'Profesional PsicoBloom'),
        referenciaEcuador: controladorDisp.ahoraEnEcuador,
      );
      final ruta = await widget.guardadorArchivo(
        nombreArchivo: archivo.nombreArchivo,
        bytes: archivo.bytes,
        tipoMime: archivo.formato.tipoMime,
        tituloDialogo: 'Guardar reporte de horarios y citas',
      );
      if (mounted && ruta != null) {
        _mostrarSnackBar(
          'Archivo ${archivo.formato.nombreCorto} descargado (${archivo.nombreArchivo}).',
          esError: false,
        );
      }
    } catch (_) {
      if (mounted) {
        _mostrarSnackBar(
          'No se pudo exportar tu archivo de horarios.',
          esError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _estaGestionandoArchivosHorarios = false);
      }
    }
  }

  void _mostrarSnackBar(String mensaje, {required bool esError}) {
    if (!mounted) return;
    AvisoTemporalBloom.mostrar(
      context,
      mensaje: mensaje,
      tipo: esError ? TipoAvisoTemporal.error : TipoAvisoTemporal.exito,
    );
  }

  String _tituloAppBarSeccion() {
    switch (widget.seccionUnica) {
      case SeccionPerfilProfesional.datosProfesionales:
      case SeccionPerfilProfesional.fotografia:
        return context.tr(
          'Datos personales y profesionales',
          'Personal & professional details',
        );
      case SeccionPerfilProfesional.especialidadesServicios:
        return context.tr(
          'Especialidades y servicios',
          'Specialties & services',
        );
      case SeccionPerfilProfesional.modalidadConsultorio:
        return context.tr('Modalidad y consultorio', 'Format & office');
      case SeccionPerfilProfesional.cobroAdelanto:
        return context.tr('Cobro y adelanto (USD)', 'Fees & deposit (USD)');
      case SeccionPerfilProfesional.archivosHorarios:
        return context.tr(
          'Importar y exportar horarios',
          'Import & export schedule',
        );
      case SeccionPerfilProfesional.telegram:
        return context.tr('Avisos por Telegram', 'Telegram alerts');
      case SeccionPerfilProfesional.notificaciones:
        return context.tr(
          'Preferencias de notificaciones',
          'Notification preferences',
        );
      case SeccionPerfilProfesional.cerrarSesion:
        return context.tr('Cuenta y sesión', 'Account & session');
      case null:
        return context.tr(
          'Editar perfil profesional',
          'Edit professional profile',
        );
    }
  }

  List<Widget> _construirBloquesContenido() {
    final seccionUnica = widget.seccionUnica;

    // Vista dedicada para una opcion especifica abierta desde el menu hamburguesa
    if (seccionUnica != null &&
        seccionUnica != SeccionPerfilProfesional.datosProfesionales &&
        seccionUnica != SeccionPerfilProfesional.fotografia) {
      final bloques = <Widget>[];
      switch (seccionUnica) {
        case SeccionPerfilProfesional.especialidadesServicios:
          bloques.add(
            _envolverSeccionNavegable(
              SeccionPerfilProfesional.especialidadesServicios,
              _construirSeccionEspecialidadesYServicios(),
            ),
          );
          bloques.add(const SizedBox(height: 18));
          bloques.addAll(
            _construirErrorYBotonGuardar(
              context.tr('Guardar cambios', 'Save changes'),
            ),
          );
          break;
        case SeccionPerfilProfesional.modalidadConsultorio:
          bloques.add(
            _envolverSeccionNavegable(
              SeccionPerfilProfesional.modalidadConsultorio,
              _construirSeccionModalidadYConsultorio(),
            ),
          );
          bloques.add(const SizedBox(height: 18));
          bloques.addAll(
            _construirErrorYBotonGuardar(
              context.tr('Guardar cambios', 'Save changes'),
            ),
          );
          break;
        case SeccionPerfilProfesional.cobroAdelanto:
          bloques.add(
            _envolverSeccionNavegable(
              SeccionPerfilProfesional.cobroAdelanto,
              _construirSeccionCobroYAdelantos(),
            ),
          );
          break;
        case SeccionPerfilProfesional.archivosHorarios:
          bloques.add(
            _envolverSeccionNavegable(
              SeccionPerfilProfesional.archivosHorarios,
              _construirSeccionArchivosHorariosProfesional(),
            ),
          );
          break;
        case SeccionPerfilProfesional.telegram:
          bloques.add(
            _envolverSeccionNavegable(
              SeccionPerfilProfesional.telegram,
              _construirSeccionAvisosTelegram(),
            ),
          );
          break;
        case SeccionPerfilProfesional.notificaciones:
          bloques.add(
            _envolverSeccionNavegable(
              SeccionPerfilProfesional.notificaciones,
              TarjetaPreferenciasNotificaciones(
                key: const Key('tarjetaPreferenciasNotificacionesProfesional'),
                rol: 'profesional',
                servicio: widget.servicioNotificaciones,
              ),
            ),
          );
          break;
        case SeccionPerfilProfesional.cerrarSesion:
          if (widget.alCerrarSesion != null) {
            bloques.add(_construirSeccionCierreSesion());
          }
          break;
        case SeccionPerfilProfesional.datosProfesionales:
        case SeccionPerfilProfesional.fotografia:
          break;
      }
      bloques.add(const SizedBox(height: 24));
      return bloques;
    }

    final soloDatosPersonales =
        seccionUnica == SeccionPerfilProfesional.datosProfesionales ||
        seccionUnica == SeccionPerfilProfesional.fotografia;

    return <Widget>[
      if (widget.esVistaIntegrada) ...[
        _construirBarraSuperiorIntegrada(),
        const SizedBox(height: 12),
      ],
      _envolverSeccionNavegable(
        SeccionPerfilProfesional.fotografia,
        _construirSeccionFotografia(),
      ),
      const SizedBox(height: 16),
      _construirInsigniaEstadoAprobacionPerfil(),
      const SizedBox(height: 12),
      _construirTarjetaReputacionProfesional(),
      const SizedBox(height: 16),
      if (_controlador.motivoRechazo != null &&
          _controlador.motivoRechazo!.isNotEmpty) ...[
        _construirAvisoRechazo(_controlador.motivoRechazo!),
        const SizedBox(height: 16),
      ],
      _envolverSeccionNavegable(
        SeccionPerfilProfesional.datosProfesionales,
        _construirSeccionDatosProfesionales(),
      ),
      if (!soloDatosPersonales) ...[
        const SizedBox(height: 16),
        _envolverSeccionNavegable(
          SeccionPerfilProfesional.notificaciones,
          TarjetaPreferenciasNotificaciones(
            key: const Key('tarjetaPreferenciasNotificacionesProfesional'),
            rol: 'profesional',
            servicio: widget.servicioNotificaciones,
          ),
        ),
        const SizedBox(height: 16),
        _envolverSeccionNavegable(
          SeccionPerfilProfesional.telegram,
          _construirSeccionAvisosTelegram(),
        ),
        const SizedBox(height: 16),
        _envolverSeccionNavegable(
          SeccionPerfilProfesional.especialidadesServicios,
          _construirSeccionEspecialidadesYServicios(),
        ),
        const SizedBox(height: 16),
        _envolverSeccionNavegable(
          SeccionPerfilProfesional.modalidadConsultorio,
          _construirSeccionModalidadYConsultorio(),
        ),
      ],
      const SizedBox(height: 18),
      ..._construirErrorYBotonGuardar(
        context.tr('Guardar perfil profesional', 'Save professional profile'),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        key: const Key('botonPrevisualizarPerfilPublico'),
        onPressed: _previsualizarPerfilPublico,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 48),
        ),
        icon: const Icon(Icons.visibility_outlined),
        label: Text(
          context.tr('Previsualizar perfil público', 'Preview public profile'),
        ),
      ),
      if (!soloDatosPersonales) ...[
        const SizedBox(height: 18),
        _envolverSeccionNavegable(
          SeccionPerfilProfesional.archivosHorarios,
          _construirSeccionArchivosHorariosProfesional(),
        ),
        const SizedBox(height: 18),
        _envolverSeccionNavegable(
          SeccionPerfilProfesional.cobroAdelanto,
          _construirSeccionCobroYAdelantos(),
        ),
      ],
      if (widget.alCerrarSesion != null) ...[
        const SizedBox(height: 18),
        _envolverSeccionNavegable(
          SeccionPerfilProfesional.cerrarSesion,
          _construirSeccionCierreSesion(),
        ),
      ],
      const SizedBox(height: 24),
    ];
  }

  List<Widget> _construirErrorYBotonGuardar(String textoBoton) {
    return <Widget>[
      if (_controlador.mensajeError != null) ...[
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: context.paleta.colorFondoError,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            _controlador.mensajeError!,
            style: TextStyle(color: context.paleta.colorError, fontSize: 13),
          ),
        ),
        const SizedBox(height: 12),
      ],
      ElevatedButton.icon(
        key: const Key('botonGuardarPerfilProfesional'),
        onPressed: _controlador.ocupado ? null : _guardarFormulario,
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(double.infinity, 48),
        ),
        icon: _controlador.estaGuardando
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.save_outlined),
        label: Text(
          _controlador.estaGuardando
              ? context.tr('Guardando perfil...', 'Saving profile...')
              : textoBoton,
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final esSeccionIndependiente =
        widget.seccionUnica != null &&
        widget.seccionUnica != SeccionPerfilProfesional.datosProfesionales &&
        widget.seccionUnica != SeccionPerfilProfesional.fotografia;

    final contenido = (_controlador.estaCargando && _controlador.perfil == null)
        ? ContenedorRecargaBloom(
            alRecargar: _inicializarDatos,
            child: ListView(
              physics: ContenedorRecargaBloom.fisicaDesplazamiento,
              children: [
                const SizedBox(height: 180),
                Center(
                  child: CircularProgressIndicator(
                    color: context.paleta.colorPrincipal,
                  ),
                ),
              ],
            ),
          )
        : Form(
            key: _claveFormulario,
            child: ContenedorRecargaBloom(
              alRecargar: _inicializarDatos,
              child: SingleChildScrollView(
                key: const Key('listaPerfilProfesional'),
                physics: ContenedorRecargaBloom.fisicaDesplazamiento,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 780),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _construirBloquesContenido(),
                    ),
                  ),
                ),
              ),
            ),
          );

    if (widget.esVistaIntegrada) {
      return contenido;
    }

    return Scaffold(
      key: widget.seccionUnica != null
          ? Key('pantallaSeccionProfesional_${widget.seccionUnica!.name}')
          : null,
      backgroundColor: context.paleta.colorFondo,
      appBar: AppBar(
        leading: Navigator.of(context).canPop()
            ? IconButton(
                key: const Key('botonVolverSeccionProfesional'),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: const Icon(Icons.arrow_back_rounded),
                tooltip: context.tr('Volver', 'Back'),
                onPressed: () => Navigator.of(context).pop(_controlador.perfil),
              )
            : null,
        title: Text(_tituloAppBarSeccion()),
        actions: [
          if (!esSeccionIndependiente)
            IconButton(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              icon: const Icon(Icons.visibility_outlined),
              tooltip: context.tr(
                'Ver cómo luce tu perfil público',
                'Preview your public profile',
              ),
              onPressed: _previsualizarPerfilPublico,
            ),
        ],
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        child: SafeArea(child: contenido),
      ),
    );
  }

  Widget _construirBarraSuperiorIntegrada() {
    final paleta = TemaPsicobloom.paleta(context);
    return Row(
      key: const Key('cabeceraIntegradaPerfilProfesional'),
      children: [
        if (widget.botonMenuIzquierdo != null) ...[
          widget.botonMenuIzquierdo!,
          const SizedBox(width: 4),
        ],
        Expanded(
          child: Text(
            context.tr('Mi perfil', 'My profile'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: paleta.colorTexto,
              letterSpacing: -0.3,
            ),
          ),
        ),
        TextButton.icon(
          key: const Key('botonGuardarRapidoPerfilProfesional'),
          style: TextButton.styleFrom(
            minimumSize: const Size(44, 44),
            tapTargetSize: MaterialTapTargetSize.padded,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          ),
          onPressed: _controlador.ocupado ? null : _guardarFormulario,
          icon: const Icon(Icons.save_outlined, size: 18),
          label: Text(context.tr('Guardar', 'Save')),
        ),
        if (widget.botonNotificacionesDerecho != null)
          widget.botonNotificacionesDerecho!,
      ],
    );
  }

  /// Calcula el porcentaje real de completitud del perfil profesional a partir
  /// de los datos actualmente llenados (sin datos simulados).
  int _calcularPorcentajeCompletitudPerfil() {
    var completados = 0;
    const totalCriterios = 6;
    final tieneFoto =
        (_controlador.perfil?.fotoUrl?.trim().isNotEmpty ?? false) ||
        _controlador.bytesFotoTemporal != null;
    if (tieneFoto) completados++;
    if (_controladorNombre.text.trim().length >= 2 &&
        _controladorApellido.text.trim().length >= 2) {
      completados++;
    }
    if (_controladorRegistro.text.trim().isNotEmpty) completados++;
    if (_controladorDescripcion.text.trim().isNotEmpty) completados++;
    if (_controlador.especialidadesSeleccionadasIds.isNotEmpty) completados++;
    final esVirtual = _controlador.modalidadSeleccionada == 'Virtual';
    if (esVirtual ||
        _controladorDireccion.text.trim().isNotEmpty ||
        (_controlador.latitudSeleccionada != null &&
            _controlador.longitudSeleccionada != null)) {
      completados++;
    }
    return ((completados / totalCriterios) * 100).round();
  }

  Widget _construirParCamposResponsivo({
    required Widget primero,
    required Widget segundo,
  }) {
    return LayoutBuilder(
      builder: (context, restricciones) {
        if (restricciones.maxWidth < 340) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [primero, const SizedBox(height: 12), segundo],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: primero),
            const SizedBox(width: 12),
            Expanded(child: segundo),
          ],
        );
      },
    );
  }

  Widget _construirEtiquetaCampo(String texto) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: context.paleta.colorTexto,
        ),
      ),
    );
  }

  Widget _construirTarjetaReputacionProfesional() {
    final promedio = widget.resumenCalificacion?.promedioCalificacion;
    final cantidad = widget.resumenCalificacion?.cantidadCalificaciones ?? 0;
    return Container(
      key: const Key('tarjetaCalificacionPerfilProfesional'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: context.paleta.colorFondoAdvertencia,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.star_rounded,
              color: Color(0xFFF5A623),
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    'Tu calificación de pacientes',
                    'Your patient rating',
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: context.paleta.colorTexto,
                  ),
                ),
                const SizedBox(height: 3),
                ResumenCalificacionProfesional(
                  key: const Key('resumenCalificacionPerfilProfesional'),
                  promedio: promedio,
                  cantidad: cantidad,
                  compacto: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirInsigniaEstadoAprobacionPerfil() {
    final estadoAprobacion =
        (_controlador.perfil?.aprobacion.trim().isNotEmpty == true
                ? _controlador.perfil!.aprobacion
                : (widget.aprobacionInicial ?? 'pendiente'))
            .trim()
            .toLowerCase();
    final bool esAprobado = estadoAprobacion == 'aprobado';
    final bool esRechazado = estadoAprobacion == 'rechazado';

    final Color colorFondo = esAprobado
        ? context.paleta.colorFondoExito
        : esRechazado
        ? context.paleta.colorFondoError
        : context.paleta.colorFondoAdvertencia;
    final Color colorTexto = esAprobado
        ? context.paleta.colorExito
        : esRechazado
        ? context.paleta.colorError
        : context.paleta.colorAdvertencia;
    final IconData icono = esAprobado
        ? Icons.verified_rounded
        : esRechazado
        ? Icons.cancel_outlined
        : Icons.hourglass_top_rounded;
    final String titulo = esAprobado
        ? context.tr(
            'Perfil profesional aprobado',
            'Approved professional profile',
          )
        : esRechazado
        ? context.tr(
            'Solicitud profesional observada',
            'Professional application needs changes',
          )
        : context.tr(
            'Perfil en revisión administrativa',
            'Profile under administrative review',
          );
    final String resumen = esAprobado
        ? context.tr(
            'Tu perfil está activo y visible en el directorio de pacientes.',
            'Your profile is active and visible in the patient directory.',
          )
        : esRechazado
        ? context.tr(
            'Revisa las observaciones y actualiza tus datos para solicitar una nueva revisión.',
            'Review the feedback and update your information to request a new review.',
          )
        : context.tr(
            'Un administrador verificará tus datos antes de publicar tu perfil.',
            'An administrator will verify your information before publishing your profile.',
          );

    return Container(
      key: const Key('insigniaEstadoAprobacionPerfilProfesional'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: colorFondo,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorTexto.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: colorTexto, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: colorTexto,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  resumen,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: context.paleta.colorTexto,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirAvisoRechazo(String motivo) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.paleta.colorFondoError,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.paleta.colorError),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.report_problem_outlined, color: context.paleta.colorError),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Motivo de observación administrativa: $motivo',
              style: TextStyle(
                color: context.paleta.colorError,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirSeccionFotografia() {
    final perfil = _controlador.perfil ?? widget.perfilInicial;
    final nombreDesdeCampos =
        '${_controladorNombre.text.trim()} ${_controladorApellido.text.trim()}'
            .trim();
    final nombreMostrado = perfil?.nombreCompleto.trim().isNotEmpty == true
        ? perfil!.nombreCompleto.trim()
        : (nombreDesdeCampos.isNotEmpty
              ? nombreDesdeCampos
              : 'Profesional PsicoBloom');
    final correoMostrado = perfil?.correo.trim().isNotEmpty == true
        ? perfil!.correo.trim()
        : 'Sincronizado con tu cuenta de acceso';
    final fotoUrl = perfil?.fotoUrl?.trim();

    return Container(
      key: const Key('seccionPerfil_fotografia'),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 108,
            height: 108,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                AvatarPaciente(
                  key: const Key('avatarProfesionalPerfil'),
                  nombreCompleto: nombreMostrado,
                  fotoUrl: fotoUrl,
                  bytesVistaPrevia: _controlador.bytesFotoTemporal,
                  diametro: 104,
                  anchoBorde: 3,
                  colorBorde: context.paleta.colorPrincipal.withValues(
                    alpha: 0.22,
                  ),
                  estaCargando: _controlador.estaSubiendoFoto,
                ),
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: Semantics(
                    button: true,
                    label: 'Cambiar foto de perfil',
                    child: Tooltip(
                      message: 'Cambiar foto',
                      child: Material(
                        color: context.paleta.colorSuperficie,
                        shape: CircleBorder(
                          side: BorderSide(
                            color: context.paleta.colorBorde.withValues(
                              alpha: 0.9,
                            ),
                            width: 1.2,
                          ),
                        ),
                        elevation: 3,
                        shadowColor: context.paleta.colorPrincipal.withValues(
                          alpha: 0.22,
                        ),
                        child: InkWell(
                          key: const Key('botonCambiarFotoProfesional'),
                          customBorder: const CircleBorder(),
                          onTap: _controlador.ocupado
                              ? null
                              : _abrirMenuFotografia,
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: Center(
                              child: Icon(
                                Icons.photo_camera_outlined,
                                size: 20,
                                color: _controlador.ocupado
                                    ? context.paleta.colorTextoSecundario
                                    : context.paleta.colorPrincipal,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            nombreMostrado,
            key: const Key('nombreEncabezadoPerfilProfesional'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: context.paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            correoMostrado,
            key: const Key('correoEncabezadoPerfilProfesional'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              color: context.paleta.colorTextoSecundario,
            ),
          ),
          const SizedBox(height: 14),
          Builder(
            builder: (_) {
              final porcentaje = _calcularPorcentajeCompletitudPerfil();
              final completo = porcentaje >= 100;
              return Container(
                key: const Key('indicadorCompletitudPerfilProfesional'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: context.paleta.colorFondo,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.paleta.colorBorde),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          completo
                              ? Icons.workspace_premium_rounded
                              : Icons.tune_rounded,
                          size: 16,
                          color: completo
                              ? context.paleta.colorExito
                              : context.paleta.colorPrincipal,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            completo
                                ? context.tr(
                                    'Perfil completo y listo para destacar',
                                    'Profile complete and ready to stand out',
                                  )
                                : context.tr(
                                    'Completitud de tu ficha profesional',
                                    'Professional profile completion',
                                  ),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: context.paleta.colorTexto,
                            ),
                          ),
                        ),
                        Text(
                          '$porcentaje%',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: completo
                                ? context.paleta.colorExito
                                : context.paleta.colorPrincipalOscuro,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: porcentaje / 100,
                        minHeight: 6,
                        backgroundColor: context.paleta.colorLavanda,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          completo
                              ? context.paleta.colorExito
                              : context.paleta.colorPrincipal,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _conectarTelegram() async {
    final iniciado = await _controlador.conectarTelegram();
    if (!mounted) {
      return;
    }
    if (iniciado && _controlador.mensajeExito != null) {
      _mostrarSnackBar(_controlador.mensajeExito!, esError: false);
    } else if (_controlador.mensajeError != null) {
      _mostrarSnackBar(_controlador.mensajeError!, esError: true);
    }
  }

  Future<void> _comprobarConexionTelegram() async {
    final conectado = await _controlador.comprobarConexionTelegram();
    if (!mounted) {
      return;
    }
    if (_controlador.mensajeError != null) {
      _mostrarSnackBar(_controlador.mensajeError!, esError: true);
    } else if (_controlador.mensajeExito != null) {
      _mostrarSnackBar(_controlador.mensajeExito!, esError: !conectado);
    }
  }

  Future<void> _desconectarTelegram() async {
    final desconectado = await _controlador.desconectarTelegram();
    if (!mounted) {
      return;
    }
    if (desconectado && _controlador.mensajeExito != null) {
      _mostrarSnackBar(_controlador.mensajeExito!, esError: false);
    } else if (_controlador.mensajeError != null) {
      _mostrarSnackBar(_controlador.mensajeError!, esError: true);
    }
  }

  Widget _construirSeccionAvisosTelegram() {
    final estado = _controlador.estadoTelegram;
    final estaGestionando = _controlador.estaGestionandoTelegram;

    return Container(
      key: const Key('seccionPerfil_avisosTelegram'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.notifications_active_outlined,
                size: 20,
                color: context.paleta.colorPrincipal,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr('Avisos por Telegram', 'Telegram alerts'),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorTexto,
                  ),
                ),
              ),
              Container(
                key: const Key('estadoTelegramEtiqueta'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: estado.conectado
                      ? context.paleta.colorExito.withValues(alpha: 0.14)
                      : context.paleta.colorFondo,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: estado.conectado
                        ? context.paleta.colorExito
                        : context.paleta.colorBorde,
                  ),
                ),
                child: Text(
                  estado.conectado
                      ? context.tr('Conectado', 'Connected')
                      : context.tr('No conectado', 'Not connected'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: estado.conectado
                        ? context.paleta.colorExito
                        : context.paleta.colorTextoSecundario,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            context.tr(
              'Recibe un aviso cuando tengas una nueva solicitud.',
              'Receive an alert whenever you get a new request.',
            ),
            style: TextStyle(
              fontSize: 13.5,
              color: context.paleta.colorTextoSecundario,
            ),
          ),
          if (!estado.conectado && estado.tieneCodigoPendiente) ...[
            const SizedBox(height: 8),
            Text(
              context.tr(
                'Enlace generado. Toca «Iniciar» en Telegram y luego «Comprobar conexión».',
                'Link generated. Tap "Start" in Telegram and then "Check connection".',
              ),
              style: TextStyle(
                fontSize: 12.5,
                color: context.paleta.colorPrincipal,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              if (!estado.conectado)
                OutlinedButton.icon(
                  key: const Key('botonConectarTelegram'),
                  onPressed: _controlador.ocupado ? null : _conectarTelegram,
                  icon: estaGestionando
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_outlined, size: 18),
                  label: Text(
                    context.tr('Conectar Telegram', 'Connect Telegram'),
                  ),
                ),
              OutlinedButton.icon(
                key: const Key('botonComprobarTelegram'),
                onPressed: _controlador.ocupado
                    ? null
                    : _comprobarConexionTelegram,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(
                  context.tr('Comprobar conexión', 'Check connection'),
                ),
              ),
              if (estado.conectado)
                OutlinedButton.icon(
                  key: const Key('botonDesconectarTelegram'),
                  onPressed: _controlador.ocupado ? null : _desconectarTelegram,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.paleta.colorError,
                  ),
                  icon: const Icon(Icons.link_off_rounded, size: 18),
                  label: Text(context.tr('Desconectar', 'Disconnect')),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _construirSeccionDatosProfesionales() {
    final correoCuenta = _controlador.perfil?.correo ?? '';

    return Container(
      key: const Key('seccionPerfil_datosProfesionales'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.badge_outlined,
                size: 20,
                color: context.paleta.colorPrincipal,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr('Datos profesionales', 'Professional details'),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          if (correoCuenta.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: context.paleta.colorFondo,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: context.paleta.colorBorde.withValues(alpha: 0.7),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.mail_outline_rounded,
                    size: 18,
                    color: context.paleta.colorTextoSecundario,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(
                            'Correo electrónico de la cuenta (solo lectura)',
                            'Account email (read-only)',
                          ),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: context.paleta.colorTextoSecundario,
                          ),
                        ),
                        Text(
                          correoCuenta,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: context.paleta.colorTexto,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          _construirEtiquetaCampo(context.tr('Nombre', 'First name')),
          TextFormField(
            key: const Key('campoNombreProfesional'),
            controller: _controladorNombre,
            decoration: const InputDecoration(
              hintText: 'Ej. Carlos Alberto',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
            validator: (v) => (v == null || v.trim().length < 2)
                ? context.tr(
                    'Ingresa al menos 2 caracteres.',
                    'Enter at least 2 characters.',
                  )
                : null,
          ),
          const SizedBox(height: 14),
          _construirEtiquetaCampo(context.tr('Apellido', 'Last name')),
          TextFormField(
            key: const Key('campoApellidoProfesional'),
            controller: _controladorApellido,
            decoration: const InputDecoration(
              hintText: 'Ej. Pérez Andrade',
              prefixIcon: Icon(Icons.badge_outlined),
            ),
            validator: (v) => (v == null || v.trim().length < 2)
                ? context.tr(
                    'Ingresa al menos 2 caracteres.',
                    'Enter at least 2 characters.',
                  )
                : null,
          ),
          const SizedBox(height: 14),
          _construirEtiquetaCampo(
            context.tr(
              'Número de registro profesional (SENESCYT / MSP)',
              'Professional license number (SENESCYT / MSP)',
            ),
          ),
          TextFormField(
            key: const Key('campoRegistroProfesional'),
            controller: _controladorRegistro,
            decoration: const InputDecoration(
              hintText: 'Ej. 0601234567',
              prefixIcon: Icon(Icons.verified_outlined),
            ),
          ),
          const SizedBox(height: 14),
          _construirParCamposResponsivo(
            primero: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _construirEtiquetaCampo(
                  context.tr('Años de experiencia', 'Years of experience'),
                ),
                TextFormField(
                  key: const Key('campoAniosExperiencia'),
                  controller: _controladorAniosExperiencia,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    hintText: 'Ej. 5',
                    prefixIcon: Icon(Icons.work_history_outlined),
                  ),
                ),
              ],
            ),
            segundo: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _construirEtiquetaCampo(
                  context.tr('Teléfono de contacto', 'Contact phone'),
                ),
                TextFormField(
                  key: const Key('campoTelefonoProfesional'),
                  controller: _controladorTelefono,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    hintText: '0991234567',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _construirEtiquetaCampo(
            context.tr(
              'Descripción y enfoque terapéutico',
              'Description & therapeutic approach',
            ),
          ),
          TextFormField(
            key: const Key('campoDescripcionProfesional'),
            controller: _controladorDescripcion,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: context.tr(
                'Describe brevemente tu formación y enfoque de atención psicológica.',
                'Briefly describe your training and psychological care approach.',
              ),
              alignLabelWithHint: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirSeccionEspecialidadesYServicios() {
    final opciones = _controlador.especialidadesVisibles;

    return Container(
      key: const Key('seccionPerfil_especialidadesServicios'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.psychology_outlined,
                size: 20,
                color: context.paleta.colorPrincipal,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr(
                    'Especialidades y servicios',
                    'Specialties & services',
                  ),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _construirEtiquetaCampo(
            context.tr('Catálogo de especialidades', 'Specialties catalog'),
          ),
          if (opciones.isEmpty)
            Text(
              'El catálogo de especialidades está vacío en el servidor.',
              style: TextStyle(
                fontSize: 13.5,
                color: context.paleta.colorTextoSecundario,
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: opciones.map((Especialidad esp) {
                final seleccionada = _controlador.especialidadesSeleccionadasIds
                    .contains(esp.id);
                return FilterChip(
                  label: Text(
                    esp.activa ? esp.nombre : '${esp.nombre} (histórica)',
                  ),
                  selected: seleccionada,
                  selectedColor: context.paleta.colorLavanda,
                  checkmarkColor: context.paleta.colorPrincipalOscuro,
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: (_) => _controlador.alternarEspecialidad(esp),
                );
              }).toList(),
            ),
          const SizedBox(height: 16),
          _construirEtiquetaCampo(
            'Servicios ofrecidos (separados por coma o línea)',
          ),
          TextFormField(
            key: const Key('campoServiciosProfesional'),
            controller: _controladorServicios,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Ej. Evaluación psicológica, Terapia individual, Orientación familiar',
              alignLabelWithHint: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirSeccionModalidadYConsultorio() {
    const modalidades = ['Presencial', 'Virtual', 'Híbrida'];
    final lat = _controlador.latitudSeleccionada;
    final lng = _controlador.longitudSeleccionada;
    final tienePunto = lat != null && lng != null;

    return Container(
      key: const Key('seccionPerfil_modalidadConsultorio'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 20,
                color: context.paleta.colorPrincipal,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr('Modalidad y consultorio', 'Format & office'),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _construirEtiquetaCampo(
            context.tr('Modalidad de atención', 'Care format'),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: modalidades.map((mod) {
              final activa = _controlador.modalidadSeleccionada == mod;
              final IconData iconoMod = mod == 'Virtual'
                  ? Icons.videocam_outlined
                  : mod == 'Híbrida'
                  ? Icons.devices_other_outlined
                  : Icons.person_pin_circle_outlined;
              return ChoiceChip(
                avatar: Icon(
                  iconoMod,
                  size: 17,
                  color: activa
                      ? context.paleta.colorPrincipalOscuro
                      : context.paleta.colorTextoSecundario,
                ),
                label: Text(TraduccionesPsicobloom.etiquetaModalidad(mod)),
                selected: activa,
                selectedColor: context.paleta.colorLavanda,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (_) => _controlador.cambiarModalidad(mod),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          _construirEtiquetaCampo(
            context.tr(
              'Dirección referencial del consultorio',
              'Reference office address',
            ),
          ),
          TextFormField(
            key: const Key('campoDireccionConsultorio'),
            controller: _controladorDireccion,
            onChanged: (_) => setState(() {
              _direccionesEncontradas = const [];
              _avisoDireccion = null;
            }),
            decoration: const InputDecoration(
              hintText: 'Ej. Av. Daniel León Borja y Lavalle, Riobamba',
              prefixIcon: Icon(Icons.location_city_outlined),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('botonBuscarDireccionGeoapify'),
            onPressed: _buscandoDireccion || _controlador.ocupado
                ? null
                : _buscarDireccion,
            icon: _buscandoDireccion
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.search),
            label: Text(
              _buscandoDireccion
                  ? context.tr('Buscando dirección...', 'Searching address...')
                  : context.tr(
                      'Buscar dirección en Riobamba',
                      'Search address in Riobamba',
                    ),
            ),
          ),
          if (_avisoDireccion != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                _avisoDireccion!,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          for (final direccion in _direccionesEncontradas)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.place_outlined),
              title: Text(
                direccion.direccion,
                style: const TextStyle(fontSize: 13),
              ),
              subtitle: Text(
                context.tr(
                  'Toca para seleccionar; comprueba el punto en el mapa.',
                  'Tap to select; verify the pin on the map.',
                ),
              ),
              onTap: () {
                _controladorDireccion.text = direccion.direccion;
                _controlador.seleccionarCoordenadasManuales(
                  direccion.latitud,
                  direccion.longitud,
                );
                setState(() {
                  _direccionesEncontradas = const [];
                  _avisoDireccion = context.tr(
                    'Revisa la ubicación y pulsa Guardar para conservarla.',
                    'Review the location and tap Save to keep it.',
                  );
                });
              },
            ),
          const SizedBox(height: 12),
          _construirParCamposResponsivo(
            primero: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _construirEtiquetaCampo(context.tr('Latitud', 'Latitude')),
                TextFormField(
                  key: const Key('campoLatitudConsultorio'),
                  controller: _controladorLatitud,
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                    decimal: true,
                  ),
                  decoration: const InputDecoration(hintText: '-1.670980'),
                  onChanged: (_) => _actualizarCoordenadasDesdeTexto(),
                ),
              ],
            ),
            segundo: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _construirEtiquetaCampo(context.tr('Longitud', 'Longitude')),
                TextFormField(
                  key: const Key('campoLongitudConsultorio'),
                  controller: _controladorLongitud,
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                    decimal: true,
                  ),
                  decoration: const InputDecoration(hintText: '-78.647120'),
                  onChanged: (_) => _actualizarCoordenadasDesdeTexto(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<bool>(
            valueListenable:
                GestorUbicacionSesionPaciente.instancia.ubicacionHabilitada,
            builder: (context, gpsActivo, _) {
              final paleta = context.paleta;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    key: const Key('botonAlternarGpsProfesional'),
                    onPressed: _controlador.ocupado
                        ? null
                        : _alternarGpsConsultorio,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: gpsActivo
                          ? paleta.colorLavanda.withValues(alpha: 0.55)
                          : paleta.colorSuperficie,
                      foregroundColor: gpsActivo
                          ? paleta.colorPrincipalOscuro
                          : paleta.colorTextoSecundario,
                      side: BorderSide(
                        color: gpsActivo
                            ? paleta.colorPrincipal
                            : paleta.colorBorde,
                      ),
                    ),
                    icon: Icon(
                      gpsActivo
                          ? Icons.gps_fixed_rounded
                          : Icons.gps_off_rounded,
                      size: 18,
                    ),
                    label: Text(
                      gpsActivo
                          ? context.tr('GPS activo', 'GPS active')
                          : context.tr('Activar GPS', 'Enable GPS'),
                    ),
                  ),
                  OutlinedButton.icon(
                    key: const Key('botonUsarUbicacionActual'),
                    onPressed: _controlador.ocupado
                        ? null
                        : _obtenerUbicacionDispositivo,
                    icon: _controlador.estaObteniendoUbicacion
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location_rounded),
                    label: Text(
                      _controlador.estaObteniendoUbicacion
                          ? context.tr(
                              'Obteniendo ubicación...',
                              'Getting location...',
                            )
                          : context.tr(
                              'Usar mi ubicación actual',
                              'Use my current location',
                            ),
                    ),
                  ),
                ],
              );
            },
          ),
          if (_controlador.avisoUbicacion != null) ...[
            const SizedBox(height: 10),
            Text(
              _controlador.avisoUbicacion!,
              style: TextStyle(
                fontSize: 12.5,
                color: context.paleta.colorTextoSecundario,
              ),
            ),
          ],
          if (widget.mostrarMapaInteractivo) ...[
            const SizedBox(height: 14),
            MapaGeoapify(
              centro: tienePunto
                  ? LatLng(lat, lng)
                  : const LatLng(
                      ServicioUbicacionConsultorio.latitudReferenciaRiobamba,
                      ServicioUbicacionConsultorio.longitudReferenciaRiobamba,
                    ),
              marcadores: [
                if (tienePunto)
                  Marker(
                    point: LatLng(lat, lng),
                    width: 42,
                    height: 42,
                    alignment: Alignment.topCenter,
                    child: Tooltip(
                      message: 'Ubicación seleccionada',
                      child: Icon(
                        Icons.location_on,
                        size: 40,
                        color: context.paleta.colorPrincipal,
                      ),
                    ),
                  ),
              ],
              alTocar: (punto) => _controlador.seleccionarCoordenadasManuales(
                punto.latitude,
                punto.longitude,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _elegirQrCobro() async {
    final subido = await _controlador.seleccionarYSubirQrCobro(
      origen: ImageSource.gallery,
    );
    if (!mounted) return;
    if (subido && _controlador.mensajeExito != null) {
      _mostrarSnackBar(_controlador.mensajeExito!, esError: false);
    } else if (_controlador.mensajeError != null) {
      _mostrarSnackBar(_controlador.mensajeError!, esError: true);
    }
  }

  Future<void> _guardarConfiguracionCobro() async {
    if (_controlador.ocupado) return;
    FocusScope.of(context).unfocus();

    final guardado = await _controlador.guardarConfiguracionCobro(
      requiereAdelanto: _requiereAdelanto,
      textoPrecioConsulta: _controladorPrecioConsulta.text,
      textoMontoAdelanto: _controladorMontoAdelanto.text,
      bancoBeneficiario: _controladorBancoBeneficiario.text,
      titularBeneficiario: _controladorTitularBeneficiario.text,
      tipoCuentaBeneficiario: _controladorTipoCuentaBeneficiario.text,
      numeroCuentaReferencia: _controladorNumeroCuentaReferencia.text,
    );
    if (!mounted) return;
    if (guardado) {
      _sincronizarCamposCobro();
      if (_controlador.mensajeExito != null) {
        _mostrarSnackBar(_controlador.mensajeExito!, esError: false);
      }
    } else if (_controlador.mensajeError != null) {
      _mostrarSnackBar(_controlador.mensajeError!, esError: true);
    }
  }

  Widget _construirSeccionCobroYAdelantos() {
    final tieneQr =
        _controlador.rutaQrEfectiva != null &&
        _controlador.rutaQrEfectiva!.trim().isNotEmpty;
    final bytesQr = _controlador.bytesQrLocal;
    final urlQr = _controlador.urlTemporalVistaQr;
    final gestionando = _controlador.estaGestionandoCobro;

    return Container(
      key: const Key('seccionPerfil_cobroAdelanto'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.qr_code_2_rounded,
                size: 20,
                color: context.paleta.colorPrincipal,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr('Cobro y adelanto (USD)', 'Fees & deposit (USD)'),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorTexto,
                  ),
                ),
              ),
              Container(
                key: const Key('estadoAdelantoEtiqueta'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _requiereAdelanto
                      ? context.paleta.colorExito.withValues(alpha: 0.14)
                      : context.paleta.colorFondo,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: _requiereAdelanto
                        ? context.paleta.colorExito
                        : context.paleta.colorBorde,
                  ),
                ),
                child: Text(
                  _requiereAdelanto
                      ? context.tr('Activo', 'Active')
                      : context.tr('Opcional', 'Optional'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _requiereAdelanto
                        ? context.paleta.colorExito
                        : context.paleta.colorTextoSecundario,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Configura tu tarifa en USD, el adelanto opcional y tu código QR bancario privado.',
            style: TextStyle(
              fontSize: 13.5,
              color: context.paleta.colorTextoSecundario,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Solicitar adelanto al confirmar citas',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Requiere precio, monto de adelanto, QR privado y datos mínimos del beneficiario.',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.paleta.colorTextoSecundario,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch.adaptive(
                key: const Key('interruptorRequiereAdelanto'),
                value: _requiereAdelanto,
                activeTrackColor: context.paleta.colorPrincipal,
                onChanged: _controlador.ocupado
                    ? null
                    : (valor) => setState(() => _requiereAdelanto = valor),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _construirParCamposResponsivo(
            primero: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _construirEtiquetaCampo('Precio total (USD)'),
                TextField(
                  key: const Key('campoPrecioConsultaUsd'),
                  controller: _controladorPrecioConsulta,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Ej: 35.00',
                    prefixText: '\$ ',
                  ),
                ),
              ],
            ),
            segundo: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _construirEtiquetaCampo('Adelanto (USD)'),
                TextField(
                  key: const Key('campoMontoAdelantoUsd'),
                  controller: _controladorMontoAdelanto,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Ej: 15.00',
                    prefixText: '\$ ',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _construirEtiquetaCampo('Banco o entidad financiera'),
          TextField(
            key: const Key('campoBancoBeneficiario'),
            controller: _controladorBancoBeneficiario,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'Ej: Banco Pichincha'),
          ),
          const SizedBox(height: 12),
          _construirEtiquetaCampo('Titular de la cuenta'),
          TextField(
            key: const Key('campoTitularBeneficiario'),
            controller: _controladorTitularBeneficiario,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'Ej: Dra. Sofía Paredes',
            ),
          ),
          const SizedBox(height: 12),
          _construirParCamposResponsivo(
            primero: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _construirEtiquetaCampo('Tipo de cuenta (opcional)'),
                TextField(
                  key: const Key('campoTipoCuentaBeneficiario'),
                  controller: _controladorTipoCuentaBeneficiario,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    hintText: 'Ahorros / Corriente',
                  ),
                ),
              ],
            ),
            segundo: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _construirEtiquetaCampo('N.º de cuenta (opcional)'),
                TextField(
                  key: const Key('campoNumeroCuentaReferencia'),
                  controller: _controladorNumeroCuentaReferencia,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(hintText: 'Ej: 2204567890'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.paleta.colorFondo,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.paleta.colorBorde),
            ),
            child: Column(
              children: [
                if (bytesQr != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(
                      bytesQr,
                      height: 180,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Icon(
                        Icons.qr_code_2_rounded,
                        size: 64,
                        color: context.paleta.colorPrincipal,
                      ),
                    ),
                  )
                else if (urlQr != null && urlQr.trim().isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      urlQr,
                      height: 180,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Icon(
                        Icons.qr_code_2_rounded,
                        size: 64,
                        color: context.paleta.colorPrincipal,
                      ),
                    ),
                  )
                else
                  Icon(
                    tieneQr
                        ? Icons.verified_user_outlined
                        : Icons.qr_code_2_rounded,
                    size: 56,
                    color: tieneQr
                        ? context.paleta.colorExito
                        : context.paleta.colorTextoSecundario,
                  ),
                const SizedBox(height: 8),
                Text(
                  tieneQr
                      ? 'QR bancario almacenado en carpeta privada (sin recorte ni compresión).'
                      : 'Aún no has cargado un código QR bancario.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: context.paleta.colorTextoSecundario,
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const Key('botonCargarQrCobro'),
                  onPressed: _controlador.ocupado ? null : _elegirQrCobro,
                  icon: gestionando
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.upload_file_outlined, size: 18),
                  label: Text(
                    tieneQr ? 'Reemplazar QR bancario' : 'Cargar QR bancario',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            key: const Key('botonGuardarConfiguracionCobro'),
            onPressed: _controlador.ocupado ? null : _guardarConfiguracionCobro,
            icon: gestionando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.savings_outlined),
            label: Text(
              gestionando
                  ? context.tr('Guardando cobro...', 'Saving fees...')
                  : context.tr(
                      'Guardar configuración de cobro',
                      'Save fee settings',
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirSeccionArchivosHorariosProfesional() {
    final controladorDisp = widget.controladorDisponibilidad;
    final controladorCitas = widget.controladorCitas;
    final ocupado =
        _estaGestionandoArchivosHorarios ||
        (controladorDisp?.estaProcesandoAccion ?? false);

    Widget construirContenido(int totalHorarios, int totalCitas) {
      return Container(
        key: const Key('seccionPerfil_horariosArchivos'),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: context.paleta.colorSuperficie,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.paleta.colorBorde),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.calendar_month_rounded,
                  size: 20,
                  color: context.paleta.colorPrincipal,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr(
                      'Carga masiva y descarga de horarios',
                      'Bulk upload & download schedule',
                    ),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: context.paleta.colorTexto,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Importa uno o varios archivos CSV o Excel (.xlsx) para integrarlos automáticamente en tu calendario mensual, o descarga tus horarios actualizados en Excel, CSV o PDF.',
              style: TextStyle(
                fontSize: 12.5,
                color: context.paleta.colorTextoSecundario,
                height: 1.35,
              ),
            ),
            if (controladorDisp != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: context.paleta.colorFondo,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.paleta.colorBorde),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.sync_rounded,
                      size: 16,
                      color: context.paleta.colorExito,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Estado actual sincronizado: $totalHorarios horario(s) · $totalCitas cita(s)',
                        key: const Key('resumenSincronizadoHorariosPerfil'),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: context.paleta.colorTexto,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            ElevatedButton.icon(
              key: const Key('botonImportarHorariosPerfilProfesional'),
              onPressed: ocupado ? null : _importarArchivosHorariosDesdePerfil,
              icon: ocupado
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.upload_file_rounded, size: 19),
              label: Text(
                ocupado
                    ? 'Procesando archivos...'
                    : 'Subir archivos CSV o Excel (múltiples)',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('botonPlantillaHorariosPerfilProfesional'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: ocupado
                        ? null
                        : _descargarPlantillaHorariosDesdePerfil,
                    icon: const Icon(Icons.file_present_outlined, size: 18),
                    label: Text(context.tr('Plantilla', 'Template')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('botonExportarHorariosPerfilProfesional'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: ocupado ? null : _exportarHorariosDesdePerfil,
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: Text(context.tr('Descargar', 'Download')),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (controladorDisp == null && controladorCitas == null) {
      return construirContenido(0, 0);
    }

    final escuchables = <Listenable>[?controladorDisp, ?controladorCitas];
    return AnimatedBuilder(
      animation: Listenable.merge(escuchables),
      builder: (_, _) => construirContenido(
        controladorDisp?.horarios.length ?? 0,
        controladorCitas?.citas.length ?? 0,
      ),
    );
  }

  Widget _construirSeccionCierreSesion() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('Sesión de la cuenta', 'Account session'),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: context.paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const Key('botonCerrarSesionDesdePerfilProfesional'),
            onPressed: widget.estaCerrandoSesion ? null : widget.alCerrarSesion,
            style: OutlinedButton.styleFrom(
              foregroundColor: context.paleta.colorError,
              side: BorderSide(color: context.paleta.colorError, width: 1.2),
            ),
            icon: const Icon(Icons.logout_rounded),
            label: Text(
              widget.estaCerrandoSesion
                  ? context.tr('Cerrando sesión...', 'Signing out...')
                  : context.tr('Cerrar sesión', 'Sign out'),
            ),
          ),
        ],
      ),
    );
  }
}
