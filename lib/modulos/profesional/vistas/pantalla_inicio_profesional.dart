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
import 'package:boom/nucleo/componentes/boton_mensajes_barra.dart';
import 'package:boom/nucleo/componentes/calendario_mensual_bloom.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/componentes/hoja_notificaciones_sistema.dart';
import 'package:boom/nucleo/componentes/notificacion_flotante_bloom.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/modelos/reporte_soporte.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_chat.dart';
import 'package:boom/nucleo/servicios/servicio_exportacion_agenda_citas.dart';
import 'package:boom/nucleo/servicios/servicio_importacion_horarios.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_push.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_soporte_reportes.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_apariencia_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_apoyo_crisis.dart';
import 'package:boom/nucleo/vistas/pantalla_ayuda_soporte.dart';
import 'package:boom/nucleo/vistas/pantalla_cambiar_clave.dart';
import 'package:boom/nucleo/vistas/pantalla_historial_citas.dart';
import 'package:boom/nucleo/vistas/pantalla_idioma_psicobloom.dart';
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
  final ServicioChat servicioChat;
  final ServicioSoporteReportes servicioSoporte;
  final DestinoNotificacionPush? destinoNotificacionInicial;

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
    this.servicioChat = const ServicioChat(),
    this.servicioSoporte = const ServicioSoporteReportes(),
    this.destinoNotificacionInicial,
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
    ServicioNotificacionesPush.versionEventosFcm.addListener(
      _alRecibirEventoFcmProfesional,
    );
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
    if (widget.servicioChat.estaDisponible) {
      unawaited(ServicioChat.refrescarContadorGlobal(widget.servicioChat));
    }
    if (widget.destinoNotificacionInicial?.esDestinoSoporteUsuario == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          _abrirAyudaSoporteProfesional(
            pestanaInicial: 1,
            idReporteInicial: widget.destinoNotificacionInicial!.idReporte,
          ),
        );
      });
    } else if (widget.destinoNotificacionInicial?.esDestinoChat == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          CoordinadorChatPsicobloom.abrirConversacionDesdeNotificacion(
            context,
            destino: widget.destinoNotificacionInicial!,
            servicioChat: widget.servicioChat,
            servicioNotificaciones: widget.servicioNotificaciones,
          ),
        );
      });
    }
  }

  void _alRecibirEventoFcmProfesional() {
    if (!mounted) return;
    if (widget.servicioChat.estaDisponible) {
      unawaited(ServicioChat.refrescarContadorGlobal(widget.servicioChat));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _revisarActualizacionDeFechaActual(recargarCitas: true);
      if (widget.servicioChat.estaDisponible) {
        unawaited(ServicioChat.refrescarContadorGlobal(widget.servicioChat));
      }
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
    ServicioNotificacionesPush.versionEventosFcm.removeListener(
      _alRecibirEventoFcmProfesional,
    );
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

  Future<void> _abrirCentroNotificaciones({BuildContext? contextoAncla}) async {
    NotificacionFlotanteBloom.cerrarActual(context);
    final notificaciones = _obtenerNotificacionesActuales();

    await HojaNotificacionesSistema.mostrarContenedorPopover(
      context,
      contextoAncla: contextoAncla,
      constructorContenido: (_) => HojaNotificacionesProfesional(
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
            mensaje: context.tr(
              'Todas las notificaciones fueron marcadas como leídas.',
              'All notifications were marked as read.',
            ),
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
    final paleta = TemaPsicobloom.paleta(context);
    final noLeidas = _contarNotificacionesNoLeidas();
    final etiquetaAccesible = noLeidas == 0
        ? context.tr(
            'Notificaciones, sin avisos pendientes',
            'Notifications, no unread alerts',
          )
        : noLeidas == 1
        ? context.tr(
            'Notificaciones, 1 aviso pendiente',
            'Notifications, 1 unread alert',
          )
        : context.tr(
            'Notificaciones, $noLeidas avisos pendientes',
            'Notifications, $noLeidas unread alerts',
          );

    return Builder(
      builder: (contextoCampana) => Semantics(
        button: true,
        label: etiquetaAccesible,
        child: IconButton(
          key: const Key('botonNotificacionesProfesional'),
          tooltip: context.tr('Notificaciones', 'Notifications'),
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          onPressed: () => unawaited(
            _abrirCentroNotificaciones(contextoAncla: contextoCampana),
          ),
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(
                noLeidas > 0
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_none_rounded,
                color: paleta.colorPrincipalOscuro,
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
                      color: paleta.colorPrincipal,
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
      ),
    );
  }

  Future<void> _abrirAyudaSoporteProfesional({
    int pestanaInicial = 0,
    String? idReporteInicial,
  }) async {
    final citasOpcionales = _controladorCitas.citas
        .map(
          (c) => CitaOpcionalSoporte(
            idCita: c.idCita,
            etiqueta:
                '${c.nombrePaciente} · ${c.fechaLegible} ${c.rangoHorarioTexto}',
          ),
        )
        .toList(growable: false);
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PantallaAyudaSoporte(
          servicio: widget.servicioSoporte,
          correoUsuario: _perfil.correo,
          citasOpcionales: citasOpcionales,
          pestanaInicial: pestanaInicial,
          idReporteInicial: idReporteInicial,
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

  void _abrirAparienciaProfesional() {
    NotificacionFlotanteBloom.cerrarActual(context);
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const PantallaAparienciaPsicobloom(),
      ),
    );
  }

  void _abrirIdiomaProfesional() {
    NotificacionFlotanteBloom.cerrarActual(context);
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const PantallaIdiomaPsicobloom()),
    );
  }

  void _abrirCambioClaveProfesional() {
    NotificacionFlotanteBloom.cerrarActual(context);
    unawaited(PantallaCambiarClave.abrir(context));
  }

  Future<void> _abrirAjustesProfesional() async {
    NotificacionFlotanteBloom.cerrarActual(context);
    await HojaAjustesProfesional.mostrar(
      context: context,
      perfil: _perfil,
      perfilDetallado: _perfilProfesionalDetallado,
      servicioNotificaciones: widget.servicioNotificaciones,
      alIrASeccionPerfil: _irASeccionPerfil,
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
          title: Row(
            children: [
              Icon(Icons.logout_rounded, color: context.paleta.colorError),
              const SizedBox(width: 8),
              Expanded(
                child: Text(contextoDialogo.tr('¿Cerrar sesión?', 'Sign out?')),
              ),
            ],
          ),
          content: Text(
            contextoDialogo.tr(
              'Podrás volver a ingresar a tu cuenta profesional cuando lo necesites.',
              'You can sign back in to your professional account whenever you need.',
            ),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              onPressed: () => Navigator.of(contextoDialogo).pop(false),
              child: Text(contextoDialogo.tr('Cancelar', 'Cancel')),
            ),
            ElevatedButton.icon(
              key: const Key('botonConfirmarCerrarSesionMenuProf'),
              style: ElevatedButton.styleFrom(
                backgroundColor: context.paleta.colorError,
                minimumSize: const Size(44, 44),
              ),
              onPressed: () => Navigator.of(contextoDialogo).pop(true),
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: Text(contextoDialogo.tr('Cerrar sesión', 'Sign out')),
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
      label: context.tr(
        'Abrir menú lateral del profesional',
        'Open professional side menu',
      ),
      child: IconButton(
        key: const Key('botonMenuProfesional'),
        tooltip: context.tr('Menú del profesional', 'Professional menu'),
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
  /// Icono independiente de mensajes y campana de notificaciones.
  Widget _construirBotonMensajesProfesional({double tamanoIcono = 22}) {
    final paleta = TemaPsicobloom.paleta(context);
    return ValueListenableBuilder<int>(
      valueListenable: ServicioChat.contadorNoLeidos,
      builder: (context, noLeidos, _) => BotonMensajesBarra(
        claveBoton: const Key('botonMensajesProfesional'),
        claveBadge: const Key('badgeMensajesProfesional'),
        noLeidos: noLeidos,
        colorIcono: paleta.colorPrincipalOscuro,
        colorBordeBadge: Colors.white,
        tamanoIcono: tamanoIcono,
        alPresionar: () => unawaited(
          CoordinadorChatPsicobloom.abrirBandejaConversaciones(
            context,
            servicioChat: widget.servicioChat,
            servicioNotificaciones: widget.servicioNotificaciones,
          ),
        ),
      ),
    );
  }

  Widget _construirParBotonesDerechaProfesional({double tamanoIcono = 24}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _construirBotonMensajesProfesional(
          tamanoIcono: (tamanoIcono - 2).clamp(20, 24),
        ),
        _construirBotonNotificacionesProfesional(tamanoIcono: tamanoIcono),
      ],
    );
  }

  List<Widget> _construirAccionesCabeceraProfesional({
    double tamanoIcono = 24,
  }) {
    return [
      _construirBotonMensajesProfesional(
        tamanoIcono: (tamanoIcono - 2).clamp(20, 24),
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
        .where(
          (cita) =>
              (cita.esConfirmada || cita.esFinalizada) &&
              cita.fechaIso == fechaIso,
        )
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
          backgroundColor: context.paleta.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Row(
            children: [
              Icon(
                Icons.event_available_rounded,
                color: context.paleta.colorPrincipal,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  contextoDialogo.tr(
                    'Detalle de cita confirmada',
                    'Confirmed appointment details',
                  ),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _construirFilaDetalleDialogo(
                contextoDialogo.tr('Paciente', 'Patient'),
                cita.nombrePaciente,
              ),
              const SizedBox(height: 8),
              _construirFilaDetalleDialogo(
                contextoDialogo.tr('Fecha', 'Date'),
                cita.fechaLegible,
              ),
              const SizedBox(height: 8),
              _construirFilaDetalleDialogo(
                contextoDialogo.tr('Intervalo', 'Time slot'),
                '${cita.horaInicioNormalizada} - ${cita.horaFinNormalizada} (${cita.duracionMinutos} min)',
              ),
              const SizedBox(height: 8),
              _construirFilaDetalleDialogo(
                contextoDialogo.tr('Modalidad', 'Format'),
                TraduccionesPsicobloom.etiquetaModalidad(
                  cita.modalidadProfesional,
                ),
              ),
              const SizedBox(height: 8),
              _construirFilaDetalleDialogo(
                contextoDialogo.tr('Estado', 'Status'),
                cita.etiquetaEstado,
              ),
            ],
          ),
          actions: [
            TextButton(
              key: const Key('botonCerrarDetalleProximaCita'),
              onPressed: () => Navigator.of(contextoDialogo).pop(),
              child: Text(contextoDialogo.tr('Cerrar', 'Close')),
            ),
            ElevatedButton(
              key: const Key('botonIrAConfirmadasDesdeDetalle'),
              onPressed: () {
                Navigator.of(contextoDialogo).pop();
                _irASolicitudes(
                  filtro: FiltroEstadoCitaProfesional.confirmadas,
                );
              },
              child: Text(
                contextoDialogo.tr('Ver en Solicitudes', 'View in Requests'),
              ),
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
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: context.paleta.colorTextoSecundario,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          valor,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: context.paleta.colorTexto,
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
              alIrASeccionPerfil: _irASeccionPerfil,
              alAbrirApariencia: _abrirAparienciaProfesional,
              alAbrirIdioma: _abrirIdiomaProfesional,
              alCambiarContrasena: _abrirCambioClaveProfesional,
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
              alAbrirAyudaSoporte: () =>
                  unawaited(_abrirAyudaSoporteProfesional()),
              alSolicitarCierreSesion: () =>
                  unawaited(_confirmarYCerrarSesion()),
              estaCerrandoSesion: _estaCerrandoSesion,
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
          botonMenuIzquierdo: _construirBotonMenuIzquierdoProfesional(),
          botonNotificacionesDerecho: _construirParBotonesDerechaProfesional(),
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
          botonMenuIzquierdo: _construirBotonMenuIzquierdoProfesional(),
          botonNotificacionesDerecho: _construirParBotonesDerechaProfesional(),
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
          botonMenuIzquierdo: _construirBotonMenuIzquierdoProfesional(),
          botonNotificacionesDerecho: _construirParBotonesDerechaProfesional(),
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
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: context.paleta.colorBorde.withValues(alpha: 0.75),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: context.paleta.colorPrincipal.withValues(alpha: 0.05),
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
                  context.tr('Hola, $nombreSaludo 👋', 'Hi, $nombreSaludo 👋'),
                  key: const Key('textoSaludoBienvenidaProfesional'),
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorPrincipalOscuro,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  context.tr(
                    'Estas son tus citas de hoy',
                    'Here are your appointments today',
                  ),
                  key: const Key('subtituloBienvenidaProfesional'),
                  style: TextStyle(
                    fontSize: 13.5,
                    color: context.paleta.colorTextoSecundario,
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
        color: context.paleta.colorLavanda,
        shape: BoxShape.circle,
        border: Border.all(color: context.paleta.colorBorde, width: 2.0),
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
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: context.paleta.colorPrincipalOscuro,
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
            Expanded(
              child: Text(
                context.tr('Tu calendario', 'Your calendar'),
                key: const Key('tituloTuCalendarioProfesional'),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: context.paleta.colorPrincipalOscuro,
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
              label: Text(
                context.tr('Ir a Agenda', 'Go to Schedule'),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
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
                  color: context.paleta.colorExito,
                  etiquetaSemantica: confirmadas == 1
                      ? context.tr(
                          '1 cita confirmada',
                          '1 confirmed appointment',
                        )
                      : context.tr(
                          '$confirmadas citas confirmadas',
                          '$confirmadas confirmed appointments',
                        ),
                  cantidad: confirmadas,
                ),
              if (pendientes > 0)
                IndicadorDiaCalendario(
                  color: context.paleta.colorAdvertencia,
                  etiquetaSemantica: pendientes == 1
                      ? context.tr('1 solicitud pendiente', '1 pending request')
                      : context.tr(
                          '$pendientes solicitudes pendientes',
                          '$pendientes pending requests',
                        ),
                  cantidad: pendientes,
                ),
              if (disponibles > 0)
                IndicadorDiaCalendario(
                  color: context.paleta.colorPrincipal,
                  etiquetaSemantica: disponibles == 1
                      ? context.tr('1 turno disponible', '1 available slot')
                      : context.tr(
                          '$disponibles turnos disponibles',
                          '$disponibles available slots',
                        ),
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
                  context.paleta.colorFondoAdvertencia,
              colorTextoContadorSecundario: context.paleta.colorAdvertencia,
              esNoLaborable: esNoLab,
              destacado: confirmadas > 0,
            );
          },
          itemsLeyenda: <ItemLeyendaCalendario>[
            ItemLeyendaCalendario(
              color: context.paleta.colorExito,
              etiqueta: context.tr('Confirmadas', 'Confirmed'),
            ),
            ItemLeyendaCalendario(
              color: context.paleta.colorAdvertencia,
              etiqueta: context.tr('Pendientes', 'Pending'),
            ),
            ItemLeyendaCalendario(
              color: context.paleta.colorPrincipal,
              etiqueta: context.tr('Turnos libres', 'Open slots'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, size: 8, color: context.paleta.colorExito),
                const SizedBox(width: 4),
                Text(
                  context.tr('Confirmadas', 'Confirmed'),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: context.paleta.colorTextoSecundario,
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
                  color: context.paleta.colorAdvertencia,
                ),
                const SizedBox(width: 4),
                Text(
                  context.tr('Pendientes', 'Pending'),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: context.paleta.colorTextoSecundario,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          context.tr(
            'Elige cualquier día del mes para ver citas, solicitudes y horarios',
            'Pick any day of the month to view appointments, requests, and slots',
          ),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            color: context.paleta.colorTextoSecundario,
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
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: context.paleta.colorPrincipalOscuro,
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
                        color: context.paleta.colorFondoExito,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        totalDelDia == 1
                            ? context.tr('1 cita confirmada', '1 confirmed')
                            : context.tr(
                                '$totalDelDia citas confirmadas',
                                '$totalDelDia confirmed',
                              ),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: context.paleta.colorExito,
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
                            color: context.paleta.colorFondoAdvertencia,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            totalPendientesDelDia == 1
                                ? context.tr('1 pendiente', '1 pending')
                                : context.tr(
                                    '$totalPendientesDelDia pendientes',
                                    '$totalPendientesDelDia pending',
                                  ),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: context.paleta.colorAdvertencia,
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
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.paleta.colorBorde),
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
              Icon(
                Icons.event_note_rounded,
                size: 16,
                color: context.paleta.colorPrincipal,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  horariosDisponibles == 1
                      ? context.tr(
                          '1 turno libre ese día',
                          '1 open slot that day',
                        )
                      : context.tr(
                          '$horariosDisponibles turnos libres ese día',
                          '$horariosDisponibles open slots that day',
                        ),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: context.paleta.colorTexto,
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
                    context.tr(
                      'Pendientes ($pendientesDelDia)',
                      'Pending ($pendientesDelDia)',
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: context.paleta.colorAdvertencia,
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
                child: Text(
                  context.tr('Gestionar horarios', 'Manage slots'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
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
          color: context.paleta.colorSuperficie,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.paleta.colorBorde),
        ),
        child: Column(
          children: [
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: context.paleta.colorPrincipal,
              ),
            ),
            SizedBox(height: 10),
            Text(
              context.tr(
                'Consultando tus citas confirmadas...',
                'Loading your confirmed appointments...',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: context.paleta.colorTextoSecundario,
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
          context.tr(
            'Tu perfil profesional debe estar aprobado y activo para consultar y gestionar tus citas.',
            'Your professional profile must be approved and active to view and manage appointments.',
          );

      return Container(
        key: const Key('estadoErrorCitasInicioProfesional'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.paleta.colorSuperficie,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: context.paleta.colorError.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          children: [
            Icon(
              Icons.error_outline_rounded,
              color: context.paleta.colorError,
              size: 28,
            ),
            const SizedBox(height: 8),
            Text(
              mensajeMostrado,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: context.paleta.colorTexto,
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
              label: Text(context.tr('Reintentar', 'Retry')),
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
          color: context.paleta.colorSuperficie,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.paleta.colorBorde),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.event_busy_outlined,
                  color: context.paleta.colorTextoSecundario,
                  size: 20,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.tr(
                      'No tienes citas confirmadas para este día',
                      'No confirmed appointments for this day',
                    ),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: context.paleta.colorTexto,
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
        color: context.paleta.colorLavanda.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: context.paleta.colorPrincipal.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.event_available_rounded,
                size: 16,
                color: context.paleta.colorPrincipal,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.tr(
                    'Próxima cita confirmada',
                    'Next confirmed appointment',
                  ),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorPrincipalOscuro,
                  ),
                ),
              ),
              Text(
                proximaCita.fechaLegible,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: context.paleta.colorPrincipalOscuro,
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
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: context.paleta.colorTexto,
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
                child: Text(context.tr('Ir al día', 'Go to day')),
              ),
              TextButton(
                key: const Key('botonVerProximaCitaConfirmada'),
                onPressed: () => _mostrarDetalleCitaConfirmada(proximaCita),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: Text(context.tr('Ver detalle', 'View details')),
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
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: esProxima
              ? context.paleta.colorPrincipal.withValues(alpha: 0.45)
              : context.paleta.colorBorde,
        ),
        boxShadow: [
          BoxShadow(
            color: context.paleta.colorTexto.withValues(alpha: 0.03),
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
              Icon(
                Icons.access_time_rounded,
                size: 18,
                color: context.paleta.colorPrincipalOscuro,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  cita.rangoHorarioCompacto,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorTexto,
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
                      color: context.paleta.colorLavanda,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      context.tr('Próxima', 'Next'),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorPrincipalOscuro,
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
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: context.paleta.colorTexto,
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
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                context.tr('Ver detalle', 'View details'),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: context.paleta.colorPrincipalOscuro,
                                ),
                              ),
                              SizedBox(width: 2),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 16,
                                color: context.paleta.colorPrincipalOscuro,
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
                              color: context.paleta.colorTextoSecundario,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                TraduccionesPsicobloom.etiquetaModalidad(
                                  cita.modalidadProfesional,
                                ),
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: context.paleta.colorTextoSecundario,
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
                            color: context.paleta.colorFondoExito,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check_rounded,
                                size: 13,
                                color: context.paleta.colorExito,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                context.tr('Confirmada', 'Confirmed'),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: context.paleta.colorExito,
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
      color: context.paleta.colorSuperficie,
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
            border: Border.all(color: context.paleta.colorBorde),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: context.paleta.colorLavanda.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.assignment_outlined,
                  color: context.paleta.colorPrincipalOscuro,
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  context.tr('Solicitudes pendientes', 'Pending requests'),
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorTexto,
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
                  color: context.paleta.colorFondoExito,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$pendientes',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorExito,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                color: context.paleta.colorPrincipalOscuro,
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

  String _formatearTituloDiaSeleccionado(
    DateTime fecha, {
    required bool esHoy,
  }) {
    final esIngles = context.esIngles;
    final diaNombre = TraduccionesPsicobloom.nombreDiaSemanaLargo(
      fecha.weekday,
      enIngles: esIngles,
    );
    if (esHoy) {
      return esIngles
          ? 'Today · $diaNombre ${fecha.day}'
          : 'Hoy · $diaNombre ${fecha.day}';
    }
    final mesNombre = TraduccionesPsicobloom.nombreMesLargo(
      fecha.month,
      enIngles: esIngles,
    );
    return esIngles
        ? '$diaNombre, $mesNombre ${fecha.day}'
        : '$diaNombre, ${fecha.day} de ${mesNombre.toLowerCase()}';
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
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
            color: context.paleta.colorPrincipalOscuro,
          ),
        ),
      );
    }

    return Container(
      key: Key('avatarPacienteInicio_${cita.idCita}'),
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: context.paleta.colorLavanda,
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
