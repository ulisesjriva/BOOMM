import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/autenticacion/vistas/navegador_roles.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_opciones_acceso.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_perfil_publico_profesional.dart';
import 'package:boom/modulos/profesional/componentes/barra_navegacion_profesional.dart';
import 'package:boom/modulos/profesional/componentes/hoja_notificaciones_profesional.dart';
import 'package:boom/modulos/profesional/componentes/menu_y_ajustes_profesional.dart';
import 'package:boom/modulos/profesional/controladores/controlador_citas_profesional.dart';
import 'package:boom/modulos/profesional/controladores/controlador_disponibilidad_profesional.dart';
import 'package:boom/modulos/profesional/modelos/cita_profesional.dart';
import 'package:boom/modulos/profesional/modelos/horario_disponibilidad.dart';
import 'package:boom/modulos/profesional/modelos/perfil_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_citas_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_disponibilidad_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_perfil_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_ubicacion_consultorio.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_citas_profesional.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_disponibilidad_profesional.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_perfil_profesional.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/calendario_mensual_bloom.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/componentes/notificacion_flotante_bloom.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_exportacion_agenda_citas.dart';
import 'package:boom/nucleo/servicios/servicio_importacion_horarios.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_apoyo_crisis.dart';
import 'package:boom/nucleo/vistas/pantalla_documentos_legales.dart';
import 'package:boom/nucleo/vistas/pantalla_historial_citas.dart';
import 'package:boom/repositorios/repositorio_especialidades.dart';

/// Contenedor principal del modulo Profesional con barra inferior persistente
/// de cuatro secciones: Inicio | Solicitudes | Agenda | Perfil.
class PantallaInicioProfesional extends StatefulWidget {
  final PerfilUsuario perfilInicial;
  final ServicioSesion servicioSesion;
  final ServicioPerfilProfesional? servicioPerfilProfesional;
  final ServicioDisponibilidadProfesional? servicioDisponibilidad;
  final ServicioCitasProfesional? servicioCitas;
  final RepositorioEspecialidades? repositorioEspecialidades;
  final ServicioUbicacionConsultorio? servicioUbicacion;
  final Widget? seccionPerfilExtendida;
  final int pestanaInicial;
  final DateTime? fechaInicialAgenda;
  final SelectorArchivosHorarios selectorArchivos;
  final GuardadorArchivoExportacion guardadorArchivo;
  final ServicioNotificacionesSistema servicioNotificaciones;

  const PantallaInicioProfesional({
    super.key,
    required this.perfilInicial,
    this.servicioSesion = const ServicioSesion(),
    this.servicioPerfilProfesional,
    this.servicioDisponibilidad,
    this.servicioCitas,
    this.repositorioEspecialidades,
    this.servicioUbicacion,
    this.seccionPerfilExtendida,
    this.pestanaInicial = 0,
    this.fechaInicialAgenda,
    this.selectorArchivos =
        ServicioImportacionHorarios.seleccionarArchivosCsvOExcel,
    this.guardadorArchivo =
        ServicioExportacionAgendaCitas.guardarArchivoEnDispositivo,
    this.servicioNotificaciones = const ServicioNotificacionesSistema(),
  });

  @override
  State<PantallaInicioProfesional> createState() =>
      _PantallaInicioProfesionalState();
}

class _PantallaInicioProfesionalState extends State<PantallaInicioProfesional>
    with WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _claveScaffold = GlobalKey<ScaffoldState>();
  late PerfilUsuario _perfil;
  PerfilProfesional? _perfilProfesionalDetallado;
  late int _indicePestana;
  bool _estaCerrandoSesion = false;
  int _versionPerfilSincronizado = 0;

  late final ControladorCitasProfesional _controladorCitas;
  late final ControladorDisponibilidadProfesional _controladorDisponibilidad;

  late DateTime _ultimoHoyEcuadorConocido;
  late DateTime _fechaSeleccionadaInicio;
  late DateTime _mesVisibleInicio;
  DateTime? _fechaEnfocadaAgenda;
  final Set<String> _idsNotificacionesLeidas = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _perfil = widget.perfilInicial;
    _indicePestana = widget.pestanaInicial.clamp(0, 3);
    if (widget.fechaInicialAgenda != null) {
      _fechaEnfocadaAgenda = HorarioDisponibilidad.normalizarFechaSoloDia(
        widget.fechaInicialAgenda!,
      );
    }
    _controladorCitas = ControladorCitasProfesional(
      servicio: widget.servicioCitas,
    )..addListener(_actualizarVista);
    _controladorDisponibilidad = ControladorDisponibilidadProfesional(
      servicio: widget.servicioDisponibilidad,
    )..addListener(_actualizarVista);

    final hoyEcuador = _obtenerHoyEnEcuador();
    _ultimoHoyEcuadorConocido = hoyEcuador;
    _fechaSeleccionadaInicio = hoyEcuador;
    _mesVisibleInicio = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
      hoyEcuador,
    );

    _cargarDatosInicialesResumen();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _revisarActualizacionDeFechaActual(recargarCitas: true);
      if (_indicePestana == 2 &&
          _tieneServicioDisponibilidadDisponible &&
          !_controladorDisponibilidad.estaCargando &&
          !_controladorDisponibilidad.estaProcesandoAccion) {
        unawaited(_controladorDisponibilidad.cargarHorarios());
      }
    }
  }

  DateTime _obtenerHoyEnEcuador() {
    return HorarioDisponibilidad.normalizarFechaSoloDia(
      _controladorCitas.obtenerAhoraEnEcuador(),
    );
  }

  void _revisarActualizacionDeFechaActual({bool recargarCitas = false}) {
    final hoyActual = _obtenerHoyEnEcuador();
    final cambioElDia = !_esMismoDia(hoyActual, _ultimoHoyEcuadorConocido);
    if (cambioElDia) {
      final estabaEnHoyAnterior = _esMismoDia(
        _fechaSeleccionadaInicio,
        _ultimoHoyEcuadorConocido,
      );
      _ultimoHoyEcuadorConocido = hoyActual;
      if (estabaEnHoyAnterior) {
        _fechaSeleccionadaInicio = hoyActual;
        _mesVisibleInicio = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
          hoyActual,
        );
      }
      if (mounted) {
        setState(() {});
      }
    }
    if (recargarCitas &&
        _tieneServicioCitasDisponible &&
        !_controladorCitas.estaCargando) {
      unawaited(_controladorCitas.cargarCitasPropias());
    }
  }

  void _actualizarVista() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controladorCitas.removeListener(_actualizarVista);
    _controladorDisponibilidad.removeListener(_actualizarVista);
    _controladorCitas.dispose();
    _controladorDisponibilidad.dispose();
    super.dispose();
  }

  bool get _tieneServicioCitasDisponible =>
      widget.servicioCitas != null || ConfiguracionSupabase.estaConfigurado;

  bool get _tieneServicioDisponibilidadDisponible =>
      widget.servicioDisponibilidad != null ||
      ConfiguracionSupabase.estaConfigurado;

  bool get _puedeConsultarPerfilDetallado =>
      widget.servicioPerfilProfesional != null ||
      ConfiguracionSupabase.estaConfigurado;

  Future<void> _cargarDatosInicialesResumen() async {
    _revisarActualizacionDeFechaActual();
    unawaited(_cargarPerfilProfesionalDetalladoSiCorresponde());
    if (_tieneServicioDisponibilidadDisponible &&
        !_controladorDisponibilidad.estaCargando) {
      unawaited(_controladorDisponibilidad.cargarHorarios());
    }
    if (_tieneServicioCitasDisponible &&
        (_perfil.aprobacion == 'aprobado' || widget.servicioCitas != null)) {
      await _controladorCitas.cargarCitasPropias();
    }
  }

  Future<void> _cargarPerfilProfesionalDetalladoSiCorresponde() async {
    if (!_puedeConsultarPerfilDetallado) return;
    final servicio =
        widget.servicioPerfilProfesional ?? const ServicioPerfilProfesional();
    try {
      final detalle = await servicio.obtenerPerfilPropio();
      if (!mounted) return;
      final aprobacionAnterior = _perfil.aprobacion;
      final fotoPrevia = _perfilProfesionalDetallado?.fotoUrl?.trim();
      final fotoServidor = detalle.fotoUrl?.trim();
      final detalleSincronizado =
          (fotoServidor == null || fotoServidor.isEmpty) &&
              fotoPrevia != null &&
              fotoPrevia.isNotEmpty
          ? detalle.copiarCon(fotoUrl: fotoPrevia)
          : detalle;
      setState(() {
        _perfilProfesionalDetallado = detalleSincronizado;
        _perfil = PerfilUsuario(
          id: _perfil.id,
          nombre: detalleSincronizado.nombre,
          apellido: detalleSincronizado.apellido,
          correo: detalleSincronizado.correo.isNotEmpty
              ? detalleSincronizado.correo
              : _perfil.correo,
          rol: _perfil.rol,
          aprobacion: detalleSincronizado.aprobacion.isNotEmpty
              ? detalleSincronizado.aprobacion
              : _perfil.aprobacion,
          cuentaActiva: detalleSincronizado.cuentaActiva,
        );
      });
      if (aprobacionAnterior != 'aprobado' &&
          _perfil.aprobacion == 'aprobado' &&
          _tieneServicioCitasDisponible &&
          !_controladorCitas.estaCargando) {
        unawaited(_controladorCitas.cargarCitasPropias());
      }
    } catch (_) {
      // Si no hay sesion remota en pruebas unitarias sin doble inyectado, se conserva _perfil.
    }
  }

  void _cambiarPestana(int nuevoIndice) {
    final indiceNormalizado = nuevoIndice.clamp(0, 3);
    if (_indicePestana == indiceNormalizado) return;
    AvisoTemporalBloom.ocultarActual(context);
    final pestanaAnterior = _indicePestana;
    setState(() {
      _indicePestana = indiceNormalizado;
    });
    if (indiceNormalizado == 0) {
      _revisarActualizacionDeFechaActual();
      if (pestanaAnterior == 3) {
        unawaited(_cargarPerfilProfesionalDetalladoSiCorresponde());
      }
    }
    if ((indiceNormalizado == 0 || indiceNormalizado == 1) &&
        _tieneServicioCitasDisponible &&
        (_perfil.aprobacion == 'aprobado' || widget.servicioCitas != null) &&
        !_controladorCitas.estaCargando) {
      unawaited(_controladorCitas.cargarCitasPropias());
    }
    if ((indiceNormalizado == 0 ||
            indiceNormalizado == 2 ||
            indiceNormalizado == 3) &&
        _tieneServicioDisponibilidadDisponible &&
        !_controladorDisponibilidad.estaCargando &&
        !_controladorDisponibilidad.estaProcesandoAccion &&
        (indiceNormalizado == 2 ||
            !_controladorDisponibilidad.cargaInicialRealizada)) {
      unawaited(_controladorDisponibilidad.cargarHorarios());
    }
  }

  void _sincronizarAgendaTrasCambioCitas() {
    if (_tieneServicioDisponibilidadDisponible &&
        !_controladorDisponibilidad.estaCargando &&
        !_controladorDisponibilidad.estaProcesandoAccion) {
      unawaited(_controladorDisponibilidad.cargarHorarios());
    }
  }

  void _irAAgenda({DateTime? fecha}) {
    setState(() {
      if (fecha != null) {
        _fechaEnfocadaAgenda = HorarioDisponibilidad.normalizarFechaSoloDia(
          fecha,
        );
      }
      _indicePestana = 2;
    });
    if (_tieneServicioDisponibilidadDisponible &&
        !_controladorDisponibilidad.estaCargando &&
        !_controladorDisponibilidad.cargaInicialRealizada) {
      unawaited(_controladorDisponibilidad.cargarHorarios());
    }
  }

  void _irASolicitudes({FiltroEstadoCitaProfesional? filtro}) {
    if (filtro != null) {
      _controladorCitas.cambiarFiltro(filtro);
    }
    if (_indicePestana != 1) {
      setState(() {
        _indicePestana = 1;
      });
    }
    if (_tieneServicioCitasDisponible &&
        (_perfil.aprobacion == 'aprobado' || widget.servicioCitas != null) &&
        !_controladorCitas.estaCargando) {
      unawaited(_controladorCitas.cargarCitasPropias());
    }
  }

  void _sincronizarPerfilActualizado(PerfilProfesional perfilActualizado) {
    if (!mounted) return;
    setState(() {
      _perfilProfesionalDetallado = perfilActualizado;
      _perfil = PerfilUsuario(
        id: _perfil.id,
        nombre: perfilActualizado.nombre,
        apellido: perfilActualizado.apellido,
        correo: _perfil.correo,
        rol: _perfil.rol,
        aprobacion: perfilActualizado.aprobacion.isNotEmpty
            ? perfilActualizado.aprobacion
            : _perfil.aprobacion,
        cuentaActiva: perfilActualizado.cuentaActiva,
      );
    });
  }

  List<ElementoNotificacionProfesional> _obtenerNotificacionesActuales() {
    return construirNotificacionesProfesional(
      citas: _controladorCitas.citas,
      horarios: _controladorDisponibilidad.horarios,
      aprobacion: _perfil.aprobacion,
      ahoraEnEcuador: _controladorCitas.obtenerAhoraEnEcuador(),
      ahoraUtc: _controladorCitas.obtenerAhoraUtc(),
    );
  }

  int _contarNotificacionesNoLeidas() {
    return _obtenerNotificacionesActuales()
        .where((item) => !_idsNotificacionesLeidas.contains(item.id))
        .length;
  }

  Future<void> _abrirCentroNotificaciones() async {
    NotificacionFlotanteBloom.cerrarActual(context);
    final notificaciones = _obtenerNotificacionesActuales();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => HojaNotificacionesProfesional(
        notificaciones: notificaciones,
        idsLeidosIniciales: _idsNotificacionesLeidas,
        alMarcarLeida: (id) {
          if (!mounted) return;
          setState(() => _idsNotificacionesLeidas.add(id));
        },
        alMarcarTodasLeidas: () {
          if (!mounted) return;
          setState(() {
            for (final item in notificaciones) {
              _idsNotificacionesLeidas.add(item.id);
            }
          });
          NotificacionFlotanteBloom.mostrar(
            context,
            mensaje: 'Todas las notificaciones fueron marcadas como leídas.',
            tipo: TipoNotificacionFlotante.exito,
          );
        },
        alSeleccionarNotificacion: _navegarDesdeNotificacion,
      ),
    );
  }

  void _navegarDesdeNotificacion(ElementoNotificacionProfesional item) {
    switch (item.destino) {
      case DestinoNotificacionProfesional.solicitudesPendientes:
        _irASolicitudes(filtro: FiltroEstadoCitaProfesional.pendientes);
        break;
      case DestinoNotificacionProfesional.solicitudesConfirmadas:
        _irASolicitudes(filtro: FiltroEstadoCitaProfesional.confirmadas);
        break;
      case DestinoNotificacionProfesional.solicitudesRechazadas:
        _irASolicitudes(filtro: FiltroEstadoCitaProfesional.rechazadas);
        break;
      case DestinoNotificacionProfesional.calendarioInicioFecha:
        if (item.fechaDestino != null) {
          _seleccionarDiaInicio(item.fechaDestino!);
        }
        _cambiarPestana(0);
        break;
      case DestinoNotificacionProfesional.agenda:
        _irAAgenda(fecha: item.fechaDestino);
        break;
      case DestinoNotificacionProfesional.perfil:
        _cambiarPestana(3);
        break;
    }
  }

  Widget _construirBotonNotificacionesProfesional({double tamanoIcono = 24}) {
    final noLeidas = _contarNotificacionesNoLeidas();
    final etiquetaAccesible = noLeidas == 0
        ? 'Notificaciones, sin avisos pendientes'
        : noLeidas == 1
        ? 'Notificaciones, 1 aviso pendiente'
        : 'Notificaciones, $noLeidas avisos pendientes';

    return Semantics(
      button: true,
      label: etiquetaAccesible,
      child: IconButton(
        key: const Key('botonNotificacionesProfesional'),
        tooltip: 'Notificaciones',
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        onPressed: _abrirCentroNotificaciones,
        icon: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(
              noLeidas > 0
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_none_rounded,
              color: TemaPsicobloom.colorPrincipalOscuro,
              size: tamanoIcono,
            ),
            if (noLeidas > 0)
              Positioned(
                right: -5,
                top: -4,
                child: Container(
                  key: const Key('badgeNotificacionesProfesional'),
                  constraints: const BoxConstraints(
                    minWidth: 17,
                    minHeight: 17,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: TemaPsicobloom.colorPrincipal,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white, width: 1.4),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    noLeidas > 9 ? '9+' : '$noLeidas',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _abrirMenuDesplegableProfesional() {
    NotificacionFlotanteBloom.cerrarActual(context);
    _claveScaffold.currentState?.openDrawer();
  }

  Future<void> _abrirHistorialCitasProfesional() async {
    NotificacionFlotanteBloom.cerrarActual(context);
    final referenciaUtc = _controladorCitas.obtenerAhoraUtc();
    Map<String, dynamic> adelantosMapa = const {};
    if (ConfiguracionSupabase.estaConfigurado) {
      try {
        adelantosMapa = await const ServicioAdelantosCitas()
            .listarResumenAdelantosVisibles();
      } catch (_) {}
    }
    if (!mounted) return;

    List<ElementoHistorialCita> construirElementos() {
      return _controladorCitas.citas
          .map(
            (cita) => ElementoHistorialCita.desdeCitaProfesional(
              cita,
              referenciaUtc: referenciaUtc,
              adelanto: adelantosMapa[cita.idCita],
            ),
          )
          .toList(growable: false);
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PantallaHistorialCitas(
          elementos: construirElementos(),
          esProfesional: true,
          alRecargar: () async {
            if (_tieneServicioCitasDisponible) {
              await _controladorCitas.cargarCitasPropias();
            }
            return construirElementos();
          },
          alSeleccionarElemento: (item) {
            Navigator.of(context).pop();
            final estado = item.estadoCrudo.trim().toLowerCase();
            final filtro = switch (estado) {
              'confirmada' => FiltroEstadoCitaProfesional.confirmadas,
              'rechazada' => FiltroEstadoCitaProfesional.rechazadas,
              'cancelada' => FiltroEstadoCitaProfesional.canceladas,
              _ => FiltroEstadoCitaProfesional.pendientes,
            };
            _irASolicitudes(filtro: filtro);
          },
        ),
      ),
    );
  }

  void _irASeccionPerfil(SeccionPerfilProfesional seccion) {
    if (seccion == SeccionPerfilProfesional.datosProfesionales ||
        seccion == SeccionPerfilProfesional.fotografia) {
      setState(() {
        _indicePestana = 3;
      });
      if (_tieneServicioDisponibilidadDisponible &&
          !_controladorDisponibilidad.estaCargando &&
          !_controladorDisponibilidad.cargaInicialRealizada) {
        unawaited(_controladorDisponibilidad.cargarHorarios());
      }
      return;
    }

    unawaited(_abrirVentanaDedicadaSeccionPerfil(seccion));
  }

  Future<void> _abrirVentanaDedicadaSeccionPerfil(
    SeccionPerfilProfesional seccion,
  ) async {
    final actualizado = await Navigator.of(context).push<PerfilProfesional?>(
      MaterialPageRoute<PerfilProfesional?>(
        builder: (contextoVentana) => PantallaPerfilProfesional(
          perfilInicial: _perfilProfesionalDetallado,
          aprobacionInicial: _perfil.aprobacion,
          servicio:
              widget.servicioPerfilProfesional ??
              const ServicioPerfilProfesional(),
          repositorioEspecialidades:
              widget.repositorioEspecialidades ??
              const RepositorioEspecialidadesSupabase(),
          servicioUbicacion:
              widget.servicioUbicacion ?? const ServicioUbicacionConsultorio(),
          controladorDisponibilidad: _controladorDisponibilidad,
          controladorCitas: _controladorCitas,
          selectorArchivos: widget.selectorArchivos,
          guardadorArchivo: widget.guardadorArchivo,
          alIrAAgendaConFecha: (fecha) {
            Navigator.of(contextoVentana).pop();
            _irAAgenda(fecha: fecha);
          },
          esVistaIntegrada: false,
          seccionUnica: seccion,
          alActualizarPerfil: (perfilNuevo) {
            _sincronizarPerfilActualizado(perfilNuevo);
            if (mounted) {
              setState(() => _versionPerfilSincronizado++);
            }
          },
          servicioNotificaciones: widget.servicioNotificaciones,
        ),
      ),
    );
    if (!mounted) return;
    if (actualizado != null) {
      _sincronizarPerfilActualizado(actualizado);
      setState(() => _versionPerfilSincronizado++);
    }
  }

  void _abrirVistaPreviaPerfilPublico() {
    final detalle = _perfilProfesionalDetallado;
    final especialidades = detalle?.especialidadesNombres ?? const <String>[];
    final vistaPrevia = Profesional(
      id: detalle?.id ?? _perfil.id,
      nombre: detalle?.nombreCompleto.trim().isNotEmpty == true
          ? detalle!.nombreCompleto.trim()
          : _perfil.nombreCompleto,
      especialidad: especialidades.isNotEmpty
          ? especialidades.join(', ')
          : ((detalle?.especialidadTexto?.trim().isNotEmpty ?? false)
                ? detalle!.especialidadTexto!.trim()
                : 'Psicología General'),
      especialidades: especialidades,
      modalidad: detalle?.modalidad ?? 'Presencial',
      descripcion: detalle?.descripcion ?? '',
      servicios: detalle?.servicios ?? '',
      aniosExperiencia: detalle?.aniosExperiencia,
      fotoUrl: detalle?.fotoUrl,
      disponibilidadTexto: 'Vista previa de tu perfil',
      distanciaTexto: detalle?.direccionConsultorio?.trim().isNotEmpty == true
          ? detalle!.direccionConsultorio!.trim()
          : 'Ubicación por confirmar',
      direccionConsultorio: detalle?.direccionConsultorio ?? '',
      latitud: detalle?.latitud ?? 0.0,
      longitud: detalle?.longitud ?? 0.0,
      tieneUbicacion: detalle?.latitud != null && detalle?.longitud != null,
    );

    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            PantallaPerfilPublicoProfesional(profesional: vistaPrevia),
      ),
    );
  }

  Future<void> _abrirAjustesProfesional() async {
    NotificacionFlotanteBloom.cerrarActual(context);
    await HojaAjustesProfesional.mostrar(
      context: context,
      perfil: _perfil,
      perfilDetallado: _perfilProfesionalDetallado,
      servicioNotificaciones: widget.servicioNotificaciones,
      alIrASeccionPerfil: _irASeccionPerfil,
      alIrAAgenda: () => _irAAgenda(),
      alPrevisualizarPerfil: _abrirVistaPreviaPerfilPublico,
      alSolicitarCierreSesion: () => unawaited(_confirmarYCerrarSesion()),
      estaCerrandoSesion: _estaCerrandoSesion,
    );
  }

  Future<void> _confirmarYCerrarSesion() async {
    if (_estaCerrandoSesion) return;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(Icons.logout_rounded, color: TemaPsicobloom.colorError),
              SizedBox(width: 8),
              Expanded(child: Text('¿Cerrar sesión?')),
            ],
          ),
          content: const Text(
            'Podrás volver a ingresar a tu cuenta profesional cuando lo necesites.',
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              onPressed: () => Navigator.of(contextoDialogo).pop(false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton.icon(
              key: const Key('botonConfirmarCerrarSesionMenuProf'),
              style: ElevatedButton.styleFrom(
                backgroundColor: TemaPsicobloom.colorError,
                minimumSize: const Size(44, 44),
              ),
              onPressed: () => Navigator.of(contextoDialogo).pop(true),
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Cerrar sesión'),
            ),
          ],
        );
      },
    );
    if (confirmar == true && mounted) {
      await _cerrarSesion();
    }
  }

  /// Boton hamburguesa del lado izquierdo para abrir el Drawer del profesional.
  Widget _construirBotonMenuIzquierdoProfesional({double tamanoIcono = 24}) {
    final paleta = TemaPsicobloom.paleta(context);
    return Semantics(
      button: true,
      label: 'Abrir menú lateral del profesional',
      child: IconButton(
        key: const Key('botonMenuProfesional'),
        tooltip: 'Menú del profesional',
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        onPressed: _abrirMenuDesplegableProfesional,
        icon: Icon(
          Icons.menu_rounded,
          color: paleta.colorPrincipalOscuro,
          size: tamanoIcono,
        ),
      ),
    );
  }

  /// Acciones de la esquina superior derecha del profesional:
  /// Engranaje de ajustes + Campana de notificaciones (el menu vive a la izquierda).
  List<Widget> _construirAccionesCabeceraProfesional({
    double tamanoIcono = 24,
  }) {
    final paleta = TemaPsicobloom.paleta(context);
    return [
      Semantics(
        button: true,
        label: 'Abrir ajustes del profesional',
        child: IconButton(
          key: const Key('botonAjustesProfesional'),
          tooltip: 'Ajustes',
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          onPressed: () => unawaited(_abrirAjustesProfesional()),
          icon: Icon(
            Icons.settings_outlined,
            color: paleta.colorPrincipalOscuro,
            size: tamanoIcono - 1,
          ),
        ),
      ),
      _construirBotonNotificacionesProfesional(tamanoIcono: tamanoIcono),
    ];
  }

  bool _esMismoDia(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  List<CitaProfesional> _obtenerCitasConfirmadasPorFecha(DateTime fecha) {
    final fechaIso = HorarioDisponibilidad.formatearFechaIso(fecha);
    final confirmadas = _controladorCitas.citas
        .where((cita) => cita.esConfirmada && cita.fechaIso == fechaIso)
        .toList();
    confirmadas.sort((a, b) => a.minutosInicio.compareTo(b.minutosInicio));
    return confirmadas;
  }

  List<CitaProfesional> _obtenerCitasPendientesPorFecha(DateTime fecha) {
    final fechaIso = HorarioDisponibilidad.formatearFechaIso(fecha);
    final pendientes = _controladorCitas.citas
        .where((cita) => cita.esPendiente && cita.fechaIso == fechaIso)
        .toList();
    pendientes.sort((a, b) => a.minutosInicio.compareTo(b.minutosInicio));
    return pendientes;
  }

  CitaProfesional? _obtenerProximaCitaConfirmadaFutura() {
    final ahoraUtc = _controladorCitas.obtenerAhoraUtc();
    final futurasConfirmadas = _controladorCitas.citas
        .where(
          (cita) =>
              cita.esConfirmada &&
              cita.esFuturoEnEcuador(referenciaUtc: ahoraUtc),
        )
        .toList();
    if (futurasConfirmadas.isEmpty) {
      return null;
    }
    futurasConfirmadas.sort((a, b) {
      final cmpFecha = a.fechaIso.compareTo(b.fechaIso);
      if (cmpFecha != 0) return cmpFecha;
      return a.minutosInicio.compareTo(b.minutosInicio);
    });
    return futurasConfirmadas.first;
  }

  void _cambiarMesInicio(DateTime nuevoMes) {
    final mesNormalizado = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
      nuevoMes,
    );
    final hoyEcuador = _obtenerHoyEnEcuador();

    DateTime nuevoDiaSeleccionado;
    if (mesNormalizado.year == hoyEcuador.year &&
        mesNormalizado.month == hoyEcuador.month) {
      nuevoDiaSeleccionado = hoyEcuador;
    } else {
      final confirmadasMes =
          _controladorCitas.citas
              .where(
                (c) =>
                    c.esConfirmada &&
                    c.fecha.year == mesNormalizado.year &&
                    c.fecha.month == mesNormalizado.month,
              )
              .toList()
            ..sort((a, b) => a.fechaIso.compareTo(b.fechaIso));
      nuevoDiaSeleccionado = confirmadasMes.isNotEmpty
          ? HorarioDisponibilidad.normalizarFechaSoloDia(
              confirmadasMes.first.fecha,
            )
          : mesNormalizado;
    }

    setState(() {
      _mesVisibleInicio = mesNormalizado;
      _fechaSeleccionadaInicio = nuevoDiaSeleccionado;
    });

    // Asegura consultar citas actualizadas al navegar a otro período mensual.
    if (_tieneServicioCitasDisponible &&
        (_perfil.aprobacion == 'aprobado' || widget.servicioCitas != null) &&
        !_controladorCitas.estaCargando) {
      unawaited(_controladorCitas.cargarCitasPropias());
    }
  }

  void _irAHoyInicio() {
    final hoyEcuador = _obtenerHoyEnEcuador();
    final cambioDeMes =
        _mesVisibleInicio.year != hoyEcuador.year ||
        _mesVisibleInicio.month != hoyEcuador.month;
    _ultimoHoyEcuadorConocido = hoyEcuador;
    setState(() {
      _fechaSeleccionadaInicio = hoyEcuador;
      _mesVisibleInicio = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
        hoyEcuador,
      );
    });
    if (cambioDeMes &&
        _tieneServicioCitasDisponible &&
        (_perfil.aprobacion == 'aprobado' || widget.servicioCitas != null) &&
        !_controladorCitas.estaCargando) {
      unawaited(_controladorCitas.cargarCitasPropias());
    }
  }

  void _seleccionarDiaInicio(DateTime fechaDia) {
    final normalizada = HorarioDisponibilidad.normalizarFechaSoloDia(fechaDia);
    final cambioDeMes =
        _mesVisibleInicio.year != normalizada.year ||
        _mesVisibleInicio.month != normalizada.month;
    setState(() {
      _fechaSeleccionadaInicio = normalizada;
      _mesVisibleInicio = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
        normalizada,
      );
    });
    if (cambioDeMes &&
        _tieneServicioCitasDisponible &&
        (_perfil.aprobacion == 'aprobado' || widget.servicioCitas != null) &&
        !_controladorCitas.estaCargando) {
      unawaited(_controladorCitas.cargarCitasPropias());
    }
  }

  Future<void> _mostrarDetalleCitaConfirmada(CitaProfesional cita) async {
    await showDialog<void>(
      context: context,
      builder: (contextoDialogo) {
        return AlertDialog(
          key: const Key('dialogoDetalleProximaCitaProfesional'),
          backgroundColor: TemaPsicobloom.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.event_available_rounded,
                color: TemaPsicobloom.colorPrincipal,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Detalle de cita confirmada',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _construirFilaDetalleDialogo('Paciente', cita.nombrePaciente),
              const SizedBox(height: 8),
              _construirFilaDetalleDialogo('Fecha', cita.fechaLegible),
              const SizedBox(height: 8),
              _construirFilaDetalleDialogo(
                'Intervalo',
                '${cita.horaInicioNormalizada} - ${cita.horaFinNormalizada} (${cita.duracionMinutos} min)',
              ),
              const SizedBox(height: 8),
              _construirFilaDetalleDialogo(
                'Modalidad',
                cita.modalidadProfesional,
              ),
              const SizedBox(height: 8),
              _construirFilaDetalleDialogo('Estado', cita.etiquetaEstado),
            ],
          ),
          actions: [
            TextButton(
              key: const Key('botonCerrarDetalleProximaCita'),
              onPressed: () => Navigator.of(contextoDialogo).pop(),
              child: const Text('Cerrar'),
            ),
            ElevatedButton(
              key: const Key('botonIrAConfirmadasDesdeDetalle'),
              onPressed: () {
                Navigator.of(contextoDialogo).pop();
                _irASolicitudes(
                  filtro: FiltroEstadoCitaProfesional.confirmadas,
                );
              },
              child: const Text('Ver en Solicitudes'),
            ),
          ],
        );
      },
    );
  }

  Widget _construirFilaDetalleDialogo(String etiqueta, String valor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          etiqueta,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: TemaPsicobloom.colorTextoSecundario,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          valor,
          style: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: TemaPsicobloom.colorTexto,
          ),
        ),
      ],
    );
  }

  Future<void> _cerrarSesion() async {
    if (_estaCerrandoSesion) return;
    setState(() => _estaCerrandoSesion = true);
    try {
      await widget.servicioSesion.cerrarSesion();
    } finally {
      if (mounted) {
        setState(() => _estaCerrandoSesion = false);
        Navigator.of(context).pushAndRemoveUntil<void>(
          MaterialPageRoute<void>(
            builder: (_) => const PantallaOpcionesAcceso(),
          ),
          (_) => false,
        );
      }
    }
  }

  String _tituloAppBarPorPestana() {
    switch (_indicePestana) {
      case 1:
        return 'Solicitudes';
      case 2:
        return 'Agenda';
      case 3:
        return 'Perfil';
      default:
        return 'PsicoBloom';
    }
  }

  @override
  Widget build(BuildContext context) {
    final hoyActual = _obtenerHoyEnEcuador();
    if (!_esMismoDia(hoyActual, _ultimoHoyEcuadorConocido)) {
      final estabaEnHoyAnterior = _esMismoDia(
        _fechaSeleccionadaInicio,
        _ultimoHoyEcuadorConocido,
      );
      _ultimoHoyEcuadorConocido = hoyActual;
      if (estabaEnHoyAnterior) {
        _fechaSeleccionadaInicio = hoyActual;
        _mesVisibleInicio = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
          hoyActual,
        );
      }
    }

    return NavegadorRoles.protegerPorRol(
      perfil: _perfil,
      rolRequerido: 'profesional',
      servicioSesion: widget.servicioSesion,
      constructorContenido: (perfilValido) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _indicePestana != 0) {
              _cambiarPestana(0);
            }
          },
          child: Scaffold(
            key: _claveScaffold,
            backgroundColor: TemaPsicobloom.paleta(context).colorFondo,
            drawer: PanelMenuDesplegableProfesional(
              perfil: perfilValido,
              perfilDetallado: _perfilProfesionalDetallado,
              indicePestanaActual: _indicePestana,
              totalSolicitudesPendientes: _controladorCitas.totalPendientes,
              totalHorariosActivos: _controladorDisponibilidad.horarios.length,
              notificacionesNoLeidas: _contarNotificacionesNoLeidas(),
              alSeleccionarPestana: _cambiarPestana,
              alIrASeccionPerfil: _irASeccionPerfil,
              alAbrirHistorialCitas: () =>
                  unawaited(_abrirHistorialCitasProfesional()),
              alAbrirAjustes: () => unawaited(_abrirAjustesProfesional()),
              alAbrirNotificaciones: () =>
                  unawaited(_abrirCentroNotificaciones()),
              alPrevisualizarPerfil: _abrirVistaPreviaPerfilPublico,
              alAbrirApoyoCrisis: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const PantallaApoyoCrisis(),
                ),
              ),
              alAbrirDocumentosLegales: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const PantallaDocumentosLegales(),
                ),
              ),
              alSolicitarCierreSesion: () =>
                  unawaited(_confirmarYCerrarSesion()),
              estaCerrandoSesion: _estaCerrandoSesion,
            ),
            appBar: _indicePestana == 0
                ? null
                : AppBar(
                    automaticallyImplyLeading: false,
                    leading: _construirBotonMenuIzquierdoProfesional(),
                    title: Text(_tituloAppBarPorPestana()),
                    actions: _construirAccionesCabeceraProfesional(),
                  ),
            body: FondoDecorativoBloom(
              mostrarHojas: false,
              mostrarCorazones: false,
              child: SafeArea(child: _construirCuerpoPestana(perfilValido)),
            ),
            bottomNavigationBar: BarraNavegacionProfesional(
              indiceSeleccionado: _indicePestana,
              alCambiarPestana: _cambiarPestana,
              solicitudesPendientes: _controladorCitas.totalPendientes,
            ),
          ),
        );
      },
    );
  }

  Widget _construirCuerpoPestana(PerfilUsuario perfilValido) {
    switch (_indicePestana) {
      case 0:
        return _construirVistaResumenInicio(perfilValido);
      case 1:
        return PantallaCitasProfesional(
          controlador: _controladorCitas,
          esVistaIntegrada: true,
          alCambiarCitas: _sincronizarAgendaTrasCambioCitas,
        );
      case 2:
        return PantallaDisponibilidadProfesional(
          controlador: _controladorDisponibilidad,
          controladorCitas: _controladorCitas,
          nombreProfesional: _perfil.nombreCompleto,
          fechaInicialEnfocada: _fechaEnfocadaAgenda,
          estaPendienteAprobacion: perfilValido.aprobacion != 'aprobado',
          esVistaIntegrada: true,
          alIrASolicitudes: () => _irASolicitudes(),
          selectorArchivos: widget.selectorArchivos,
          guardadorArchivo: widget.guardadorArchivo,
        );
      case 3:
        return PantallaPerfilProfesional(
          perfilInicial: _perfilProfesionalDetallado,
          aprobacionInicial: perfilValido.aprobacion,
          servicio:
              widget.servicioPerfilProfesional ??
              const ServicioPerfilProfesional(),
          repositorioEspecialidades:
              widget.repositorioEspecialidades ??
              const RepositorioEspecialidadesSupabase(),
          servicioUbicacion:
              widget.servicioUbicacion ?? const ServicioUbicacionConsultorio(),
          controladorDisponibilidad: _controladorDisponibilidad,
          controladorCitas: _controladorCitas,
          selectorArchivos: widget.selectorArchivos,
          guardadorArchivo: widget.guardadorArchivo,
          alIrAAgendaConFecha: (fecha) => _irAAgenda(fecha: fecha),
          esVistaIntegrada: true,
          seccionUnica: SeccionPerfilProfesional.datosProfesionales,
          versionSincronizacion: _versionPerfilSincronizado,
          alActualizarPerfil: _sincronizarPerfilActualizado,
          alCerrarSesion: _cerrarSesion,
          estaCerrandoSesion: _estaCerrandoSesion,
          servicioNotificaciones: widget.servicioNotificaciones,
        );
      default:
        return _construirVistaResumenInicio(perfilValido);
    }
  }

  Widget _construirVistaResumenInicio(PerfilUsuario perfilValido) {
    return ContenedorRecargaBloom(
      alRecargar: _cargarDatosInicialesResumen,
      child: ListView(
        physics: ContenedorRecargaBloom.fisicaDesplazamiento,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        children: [
          _construirCabeceraSuperiorMarca(),
          const SizedBox(height: 14),
          _construirTarjetaBienvenida(perfilValido),
          const SizedBox(height: 18),
          _construirSeccionCalendarioMensual(perfilValido),
          const SizedBox(height: 16),
          _construirAccesoCompactoSolicitudesPendientes(),
          if (widget.seccionPerfilExtendida != null) ...[
            const SizedBox(height: 14),
            widget.seccionPerfilExtendida!,
          ],
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  /// 1. CABECERA: Menu izquierdo, icono oficial de PsicoBloom, nombre de la
  /// marca, acceso rapido a ajustes y campana de notificaciones.
  Widget _construirCabeceraSuperiorMarca() {
    final paleta = TemaPsicobloom.paleta(context);
    return Row(
      key: const Key('cabeceraMarcaInicioProfesional'),
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _construirBotonMenuIzquierdoProfesional(tamanoIcono: 25),
              const SizedBox(width: 4),
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: paleta.colorSuperficie,
                  shape: BoxShape.circle,
                  border: Border.all(color: paleta.colorBorde, width: 1.0),
                  boxShadow: [
                    BoxShadow(
                      color: paleta.colorPrincipal.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    'assets/imagenes/icono_psicobloom.png',
                    key: const Key('iconoMarcaCabeceraProfesional'),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Icon(
                      Icons.local_florist_rounded,
                      color: paleta.colorPrincipal,
                      size: 22,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'PsicoBloom',
                  key: const Key('textoMarcaCabeceraProfesional'),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: paleta.colorPrincipalOscuro,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: _construirAccionesCabeceraProfesional(tamanoIcono: 24),
        ),
      ],
    );
  }

  /// 2. BIENVENIDA: Tarjeta acogedora y compacta con el nombre real del profesional.
  Widget _construirTarjetaBienvenida(PerfilUsuario perfil) {
    final nombreSaludo = _obtenerNombreSaludo(perfil);

    return Container(
      key: const Key('tarjetaBienvenidaProfesional'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: TemaPsicobloom.colorBorde.withValues(alpha: 0.75),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: TemaPsicobloom.colorPrincipal.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hola, $nombreSaludo 👋',
                  key: const Key('textoSaludoBienvenidaProfesional'),
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: TemaPsicobloom.colorPrincipalOscuro,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Estas son tus citas de hoy',
                  key: Key('subtituloBienvenidaProfesional'),
                  style: TextStyle(
                    fontSize: 13.5,
                    color: TemaPsicobloom.colorTextoSecundario,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _construirAvatarBienvenidaProfesional(perfil),
        ],
      ),
    );
  }

  Widget _construirAvatarBienvenidaProfesional(PerfilUsuario perfil) {
    final fotoUrl = _perfilProfesionalDetallado?.fotoUrl?.trim();
    final tieneFoto = fotoUrl != null && fotoUrl.isNotEmpty;
    final nombreParaIniciales =
        (_perfilProfesionalDetallado != null &&
            _perfilProfesionalDetallado!.nombreCompleto.trim().isNotEmpty)
        ? _perfilProfesionalDetallado!.nombreCompleto
        : perfil.nombreCompleto;
    final iniciales = _obtenerIniciales(nombreParaIniciales);

    return Container(
      key: const Key('avatarBienvenidaProfesional'),
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorLavanda,
        shape: BoxShape.circle,
        border: Border.all(color: TemaPsicobloom.colorBorde, width: 2.0),
      ),
      child: ClipOval(
        child: tieneFoto
            ? Image.network(
                fotoUrl,
                key: ValueKey('fotoBienvenidaProfesional_$fotoUrl'),
                width: 52,
                height: 52,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    _construirInicialesBienvenidaProfesional(iniciales),
              )
            : _construirInicialesBienvenidaProfesional(iniciales),
      ),
    );
  }

  Widget _construirInicialesBienvenidaProfesional(String iniciales) {
    return Center(
      child: Text(
        iniciales,
        key: const Key('inicialesBienvenidaProfesional'),
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: TemaPsicobloom.colorPrincipalOscuro,
        ),
      ),
    );
  }

  /// 4, 5 y 6. CALENDARIO MENSUAL DE CITAS E INTEGRACION CON AGENDA Y SOLICITUDES.
  Widget _construirSeccionCalendarioMensual(PerfilUsuario perfil) {
    final hoyEcuador = _obtenerHoyEnEcuador();
    final esDiaSeleccionadoHoy = _esMismoDia(
      _fechaSeleccionadaInicio,
      hoyEcuador,
    );
    final citasConfirmadasDelDia = _obtenerCitasConfirmadasPorFecha(
      _fechaSeleccionadaInicio,
    );
    final citasPendientesDelDia = _obtenerCitasPendientesPorFecha(
      _fechaSeleccionadaInicio,
    );
    final horariosDisponiblesDelDia = _controladorDisponibilidad
        .contarDisponiblesEnFecha(_fechaSeleccionadaInicio);
    final totalDelDia = citasConfirmadasDelDia.length;
    final totalPendientesDelDia = citasPendientesDelDia.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Tu calendario',
                key: Key('tituloTuCalendarioProfesional'),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: TemaPsicobloom.colorPrincipalOscuro,
                ),
              ),
            ),
            TextButton.icon(
              key: const Key('botonIrAAgendaDesdeInicioProfesional'),
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => _irAAgenda(fecha: _fechaSeleccionadaInicio),
              icon: const Icon(Icons.edit_calendar_outlined, size: 17),
              label: const Text(
                'Ir a Agenda',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        CalendarioMensualBloom(
          claveContenedor: const Key('calendarioMensualInicioProfesional'),
          claveBarraNavegacion: const Key('barraSelectorMesInicioProfesional'),
          claveBotonMesAnterior: const Key('botonMesAnteriorInicioProfesional'),
          claveBotonMesSiguiente: const Key(
            'botonMesSiguienteInicioProfesional',
          ),
          claveBotonHoy: const Key('botonHoyInicioProfesional'),
          claveTextoMes: const Key('textoMesVisibleInicioProfesional'),
          prefijoClaveDia: 'selectorDiaInicioProfesional',
          mesVisible: _mesVisibleInicio,
          fechaSeleccionada: _fechaSeleccionadaInicio,
          fechaHoy: hoyEcuador,
          compacto: true,
          alSeleccionarFecha: _seleccionarDiaInicio,
          alCambiarMes: _cambiarMesInicio,
          alIrAHoy: _irAHoyInicio,
          constructorEstadoDia: (fechaDia) {
            final fechaIso = HorarioDisponibilidad.formatearFechaIso(fechaDia);
            final confirmadas = _obtenerCitasConfirmadasPorFecha(fechaDia)
                .length;
            final pendientes = _obtenerCitasPendientesPorFecha(fechaDia).length;
            final disponibles = _controladorDisponibilidad
                .contarDisponiblesEnFecha(fechaDia);
            final esNoLab = _controladorDisponibilidad.esDiaNoLaborable(
              fechaDia,
            );

            final indicadores = <IndicadorDiaCalendario>[
              if (confirmadas > 0)
                IndicadorDiaCalendario(
                  color: TemaPsicobloom.colorExito,
                  etiquetaSemantica: confirmadas == 1
                      ? '1 cita confirmada'
                      : '$confirmadas citas confirmadas',
                  cantidad: confirmadas,
                ),
              if (pendientes > 0)
                IndicadorDiaCalendario(
                  color: TemaPsicobloom.colorAdvertencia,
                  etiquetaSemantica: pendientes == 1
                      ? '1 solicitud pendiente'
                      : '$pendientes solicitudes pendientes',
                  cantidad: pendientes,
                ),
              if (disponibles > 0)
                IndicadorDiaCalendario(
                  color: TemaPsicobloom.colorPrincipal,
                  etiquetaSemantica: disponibles == 1
                      ? '1 turno disponible'
                      : '$disponibles turnos disponibles',
                  cantidad: disponibles,
                ),
            ];

            return EstadoCeldaCalendario(
              indicadores: indicadores,
              contadorPrincipal: confirmadas > 0 ? confirmadas : null,
              claveContador: confirmadas > 0
                  ? Key('conteoConfirmadasDia_$fechaIso')
                  : null,
              contadorSecundario: pendientes > 0 ? pendientes : null,
              claveContadorSecundario: pendientes > 0
                  ? Key('conteoPendientesDia_$fechaIso')
                  : null,
              colorFondoContadorSecundario:
                  TemaPsicobloom.colorFondoAdvertencia,
              colorTextoContadorSecundario: TemaPsicobloom.colorAdvertencia,
              esNoLaborable: esNoLab,
              destacado: confirmadas > 0,
            );
          },
          itemsLeyenda: const <ItemLeyendaCalendario>[
            ItemLeyendaCalendario(
              color: TemaPsicobloom.colorExito,
              etiqueta: 'Confirmadas',
            ),
            ItemLeyendaCalendario(
              color: TemaPsicobloom.colorAdvertencia,
              etiqueta: 'Pendientes',
            ),
            ItemLeyendaCalendario(
              color: TemaPsicobloom.colorPrincipal,
              etiqueta: 'Turnos libres',
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, size: 8, color: TemaPsicobloom.colorExito),
                SizedBox(width: 4),
                Text(
                  'Confirmadas',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: TemaPsicobloom.colorTextoSecundario,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.circle,
                  size: 8,
                  color: TemaPsicobloom.colorAdvertencia,
                ),
                SizedBox(width: 4),
                Text(
                  'Pendientes',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: TemaPsicobloom.colorTextoSecundario,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Elige cualquier día del mes para ver citas, solicitudes y horarios',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            color: TemaPsicobloom.colorTextoSecundario,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          key: const Key('encabezadoDiaSeleccionadoInicioProfesional'),
          children: [
            Expanded(
              child: Text(
                _formatearTituloDiaSeleccionado(
                  _fechaSeleccionadaInicio,
                  esHoy: esDiaSeleccionadoHoy,
                ),
                key: const Key('tituloDiaSeleccionadoInicioProfesional'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: TemaPsicobloom.colorPrincipalOscuro,
                ),
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      key: const Key('insigniaTotalConfirmadasDiaSeleccionado'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: TemaPsicobloom.colorFondoExito,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        totalDelDia == 1
                            ? '1 cita confirmada'
                            : '$totalDelDia citas confirmadas',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: TemaPsicobloom.colorExito,
                        ),
                      ),
                    ),
                    if (totalPendientesDelDia > 0) ...[
                      const SizedBox(width: 6),
                      InkWell(
                        key: const Key(
                          'insigniaTotalPendientesDiaSeleccionado',
                        ),
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _irASolicitudes(
                          filtro: FiltroEstadoCitaProfesional.pendientes,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: TemaPsicobloom.colorFondoAdvertencia,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            totalPendientesDelDia == 1
                                ? '1 pendiente'
                                : '$totalPendientesDelDia pendientes',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: TemaPsicobloom.colorAdvertencia,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _construirContenidoCitasDiaSeleccionado(
          perfil: perfil,
          citasConfirmadasDelDia: citasConfirmadasDelDia,
        ),
        const SizedBox(height: 10),
        _construirBarraIntegracionDiaInicio(
          horariosDisponibles: horariosDisponiblesDelDia,
          pendientesDelDia: citasPendientesDelDia.length,
        ),
      ],
    );
  }

  Widget _construirBarraIntegracionDiaInicio({
    required int horariosDisponibles,
    required int pendientesDelDia,
  }) {
    return Container(
      key: const Key('barraIntegracionDiaInicioProfesional'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorSuperficie,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: TemaPsicobloom.colorBorde),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.event_note_rounded,
                size: 16,
                color: TemaPsicobloom.colorPrincipal,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  horariosDisponibles == 1
                      ? '1 turno libre ese día'
                      : '$horariosDisponibles turnos libres ese día',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: TemaPsicobloom.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (pendientesDelDia > 0)
                TextButton(
                  key: const Key('botonRevisarPendientesDiaInicio'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => _irASolicitudes(
                    filtro: FiltroEstadoCitaProfesional.pendientes,
                  ),
                  child: Text(
                    'Pendientes ($pendientesDelDia)',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: TemaPsicobloom.colorAdvertencia,
                    ),
                  ),
                ),
              TextButton(
                key: const Key('botonAbrirDiaEnAgendaInicio'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => _irAAgenda(fecha: _fechaSeleccionadaInicio),
                child: const Text(
                  'Gestionar horarios',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _construirContenidoCitasDiaSeleccionado({
    required PerfilUsuario perfil,
    required List<CitaProfesional> citasConfirmadasDelDia,
  }) {
    if (_controladorCitas.estaCargando && _controladorCitas.citas.isEmpty) {
      return Container(
        key: const Key('estadoCargandoCitasInicioProfesional'),
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        decoration: BoxDecoration(
          color: TemaPsicobloom.colorSuperficie,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: TemaPsicobloom.colorBorde),
        ),
        child: const Column(
          children: [
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: TemaPsicobloom.colorPrincipal,
              ),
            ),
            SizedBox(height: 10),
            Text(
              'Consultando tus citas confirmadas...',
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

    if (_controladorCitas.mensajeErrorCarga != null ||
        perfil.aprobacion != 'aprobado') {
      final mensajeMostrado =
          _controladorCitas.mensajeErrorCarga ??
          'Tu perfil profesional debe estar aprobado y activo para consultar y gestionar tus citas.';

      return Container(
        key: const Key('estadoErrorCitasInicioProfesional'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: TemaPsicobloom.colorSuperficie,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: TemaPsicobloom.colorError.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: TemaPsicobloom.colorError,
              size: 28,
            ),
            const SizedBox(height: 8),
            Text(
              mensajeMostrado,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                color: TemaPsicobloom.colorTexto,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('botonReintentarCitasInicioProfesional'),
              onPressed: _controladorCitas.estaCargando
                  ? null
                  : () => _controladorCitas.cargarCitasPropias(),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }

    final proximaCitaFutura = _obtenerProximaCitaConfirmadaFutura();

    if (citasConfirmadasDelDia.isEmpty) {
      return Container(
        key: const Key('estadoSinCitasDiaSeleccionado'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: TemaPsicobloom.colorSuperficie,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: TemaPsicobloom.colorBorde),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.event_busy_outlined,
                  color: TemaPsicobloom.colorTextoSecundario,
                  size: 20,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'No tienes citas confirmadas para este día',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: TemaPsicobloom.colorTexto,
                    ),
                  ),
                ),
              ],
            ),
            if (proximaCitaFutura != null) ...[
              const SizedBox(height: 12),
              _construirAccesoCompactoProximaCitaFutura(proximaCitaFutura),
            ],
          ],
        ),
      );
    }

    return Column(
      children: List<Widget>.generate(citasConfirmadasDelDia.length, (indice) {
        final cita = citasConfirmadasDelDia[indice];
        final esLaProximaCita =
            proximaCitaFutura != null &&
            proximaCitaFutura.idCita == cita.idCita;

        return Padding(
          padding: EdgeInsets.only(
            bottom: indice < citasConfirmadasDelDia.length - 1 ? 10 : 0,
          ),
          child: _construirTarjetaCitaConfirmadaDia(
            cita: cita,
            esProxima: esLaProximaCita,
          ),
        );
      }),
    );
  }

  Widget _construirAccesoCompactoProximaCitaFutura(
    CitaProfesional proximaCita,
  ) {
    return Container(
      key: const Key('tarjetaProximaCitaConfirmada'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorLavanda.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: TemaPsicobloom.colorPrincipal.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.event_available_rounded,
                size: 16,
                color: TemaPsicobloom.colorPrincipal,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Próxima cita confirmada',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: TemaPsicobloom.colorPrincipalOscuro,
                  ),
                ),
              ),
              Text(
                proximaCita.fechaLegible,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: TemaPsicobloom.colorPrincipalOscuro,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${proximaCita.rangoHorarioCompacto} · ${proximaCita.nombrePaciente}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: TemaPsicobloom.colorTexto,
                  ),
                ),
              ),
              TextButton(
                key: const Key('botonIrADiaProximaCita'),
                onPressed: () => _seleccionarDiaInicio(proximaCita.fecha),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text('Ir al día'),
              ),
              TextButton(
                key: const Key('botonVerProximaCitaConfirmada'),
                onPressed: () => _mostrarDetalleCitaConfirmada(proximaCita),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text('Ver detalle'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaCitaConfirmadaDia({
    required CitaProfesional cita,
    required bool esProxima,
  }) {
    final iniciales = _obtenerIniciales(cita.nombrePaciente);
    final iconoModalidad = _obtenerIconoModalidad(cita.modalidadProfesional);

    return Container(
      key: Key('tarjetaCitaConfirmadaInicio_${cita.idCita}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: esProxima
              ? TemaPsicobloom.colorPrincipal.withValues(alpha: 0.45)
              : TemaPsicobloom.colorBorde,
        ),
        boxShadow: [
          BoxShadow(
            color: TemaPsicobloom.colorTexto.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.access_time_rounded,
                size: 18,
                color: TemaPsicobloom.colorPrincipalOscuro,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  cita.rangoHorarioCompacto,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: TemaPsicobloom.colorTexto,
                  ),
                ),
              ),
              if (esProxima) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    key: Key('insigniaProximaCita_${cita.idCita}'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: TemaPsicobloom.colorLavanda,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Próxima',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: TemaPsicobloom.colorPrincipalOscuro,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _construirAvatarPacienteCitaInicio(
                cita: cita,
                iniciales: iniciales,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            cita.nombrePaciente,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: TemaPsicobloom.colorTexto,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        TextButton(
                          key: esProxima
                              ? const Key('botonVerProximaCitaConfirmada')
                              : Key(
                                  'botonVerDetalleCitaConfirmada_${cita.idCita}',
                                ),
                          onPressed: () => _mostrarDetalleCitaConfirmada(cita),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Ver detalle',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: TemaPsicobloom.colorPrincipalOscuro,
                                ),
                              ),
                              SizedBox(width: 2),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 16,
                                color: TemaPsicobloom.colorPrincipalOscuro,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              iconoModalidad,
                              size: 14,
                              color: TemaPsicobloom.colorTextoSecundario,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                cita.modalidadProfesional,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: TemaPsicobloom.colorTextoSecundario,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: TemaPsicobloom.colorFondoExito,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check_rounded,
                                size: 13,
                                color: TemaPsicobloom.colorExito,
                              ),
                              SizedBox(width: 3),
                              Text(
                                'Confirmada',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: TemaPsicobloom.colorExito,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 7. SOLICITUDES PENDIENTES: Acceso compacto secundario a las citas del dia.
  Widget _construirAccesoCompactoSolicitudesPendientes() {
    final int pendientes = _controladorCitas.totalPendientes;

    return Material(
      key: const Key('tarjetaSolicitudesCitasProfesional'),
      color: TemaPsicobloom.colorSuperficie,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: const Key('botonIrACitasProfesional'),
        borderRadius: BorderRadius.circular(16),
        onTap: () =>
            _irASolicitudes(filtro: FiltroEstadoCitaProfesional.pendientes),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: TemaPsicobloom.colorBorde),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: TemaPsicobloom.colorLavanda.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.assignment_outlined,
                  color: TemaPsicobloom.colorPrincipalOscuro,
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Solicitudes pendientes',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: TemaPsicobloom.colorTexto,
                  ),
                ),
              ),
              Container(
                key: const Key('contadorSolicitudesPendientesInicio'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: TemaPsicobloom.colorFondoExito,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$pendientes',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: TemaPsicobloom.colorExito,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right_rounded,
                color: TemaPsicobloom.colorPrincipalOscuro,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _obtenerNombreSaludo(PerfilUsuario perfil) {
    final limpio = perfil.nombre.trim();
    if (limpio.isNotEmpty) {
      return limpio.split(RegExp(r'\s+')).first;
    }
    final completo = perfil.nombreCompleto.trim();
    if (completo.isNotEmpty) {
      return completo.split(RegExp(r'\s+')).first;
    }
    return 'Profesional';
  }

  String _nombreDiaSemana(DateTime fecha) {
    const nombres = <int, String>{
      DateTime.monday: 'Lunes',
      DateTime.tuesday: 'Martes',
      DateTime.wednesday: 'Miércoles',
      DateTime.thursday: 'Jueves',
      DateTime.friday: 'Viernes',
      DateTime.saturday: 'Sábado',
      DateTime.sunday: 'Domingo',
    };
    return nombres[fecha.weekday] ?? '';
  }

  String _nombreMesLargo(int mes) {
    const meses = <int, String>{
      1: 'enero',
      2: 'febrero',
      3: 'marzo',
      4: 'abril',
      5: 'mayo',
      6: 'junio',
      7: 'julio',
      8: 'agosto',
      9: 'septiembre',
      10: 'octubre',
      11: 'noviembre',
      12: 'diciembre',
    };
    return meses[mes] ?? '';
  }

  String _formatearTituloDiaSeleccionado(
    DateTime fecha, {
    required bool esHoy,
  }) {
    final diaNombre = _nombreDiaSemana(fecha);
    if (esHoy) {
      return 'Hoy · $diaNombre ${fecha.day}';
    }
    return '$diaNombre, ${fecha.day} de ${_nombreMesLargo(fecha.month)}';
  }

  IconData _obtenerIconoModalidad(String modalidad) {
    final minusculas = modalidad.trim().toLowerCase();
    final mencionaVirtual =
        minusculas.contains('virtual') || minusculas.contains('online');
    final mencionaPresencial = minusculas.contains('presencial');
    final esHibrida =
        minusculas.contains('híbrida') ||
        minusculas.contains('hibrida') ||
        (mencionaVirtual && mencionaPresencial);
    if (esHibrida) {
      return Icons.sync_alt_rounded;
    }
    if (mencionaVirtual) {
      return Icons.videocam_outlined;
    }
    return Icons.location_on_outlined;
  }

  Widget _construirAvatarPacienteCitaInicio({
    required CitaProfesional cita,
    required String iniciales,
  }) {
    final urlLimpia = cita.fotoPacienteUrl?.trim() ?? '';
    final tieneFoto = urlLimpia.isNotEmpty;

    Widget construirIniciales() {
      return Center(
        child: Text(
          iniciales,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
            color: TemaPsicobloom.colorPrincipalOscuro,
          ),
        ),
      );
    }

    return Container(
      key: Key('avatarPacienteInicio_${cita.idCita}'),
      width: 40,
      height: 40,
      decoration: const BoxDecoration(
        color: TemaPsicobloom.colorLavanda,
        shape: BoxShape.circle,
      ),
      child: ClipOval(
        child: tieneFoto
            ? Image.network(
                urlLimpia,
                key: ValueKey('fotoPacienteInicio_${cita.idCita}_$urlLimpia'),
                width: 40,
                height: 40,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => construirIniciales(),
              )
            : construirIniciales(),
      ),
    );
  }

  String _obtenerIniciales(String nombreCompleto) {
    final partes = nombreCompleto
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (partes.length >= 2) {
      return '${partes[0][0]}${partes[1][0]}'.toUpperCase();
    }
    if (partes.length == 1 && partes[0].isNotEmpty) {
      return partes[0][0].toUpperCase();
    }
    return 'P';
  }
}
