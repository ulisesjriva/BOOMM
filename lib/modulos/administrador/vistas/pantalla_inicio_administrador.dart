import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/adelanto_cita.dart';
import 'package:boom/modelos/especialidad.dart';
import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/componentes/panel_menu_desplegable_administrador.dart';
import 'package:boom/modulos/administrador/controladores/controlador_administracion.dart';
import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';
import 'package:boom/modulos/administrador/vistas/componentes_administracion.dart';
import 'package:boom/modulos/administrador/vistas/dialogo_editar_profesional.dart';
import 'package:boom/modulos/administrador/vistas/dialogo_historial_auditoria.dart';
import 'package:boom/modulos/administrador/vistas/dialogo_vista_previa_paciente.dart';
import 'package:boom/modulos/administrador/vistas/hoja_detalle_cita_admin.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_bitacora_actividad_admin.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_gestion_roles_admin.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_mantenimiento_administracion.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_perfil_administrador.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_validacion_automatica_demo_admin.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_opciones_acceso.dart';
import 'package:boom/modulos/paciente/componentes/resumen_calificacion_profesional.dart';
import 'package:boom/modulos/paciente/servicios/servicio_calificaciones_paciente.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/componentes/hoja_exportacion_horarios_citas.dart';
import 'package:boom/nucleo/componentes/hoja_notificaciones_sistema.dart';
import 'package:boom/nucleo/componentes/notificacion_flotante_bloom.dart';
import 'package:boom/nucleo/componentes/paginador_deslizante_bloom.dart';
import 'package:boom/nucleo/idioma/controlador_idioma_psicobloom.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_exportacion_agenda_citas.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_ajustes_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_apariencia_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_apoyo_crisis.dart';
import 'package:boom/nucleo/vistas/pantalla_cambiar_clave.dart';
import 'package:boom/nucleo/vistas/pantalla_idioma_psicobloom.dart';

/// Modulo completo de Administracion de PsicoBloom con navegacion en 5 pestanas:
/// Inicio (Panel general), Usuarios, Profesionales, Especialidades y Citas.
class PantallaInicioAdministrador extends StatefulWidget {
  final PerfilUsuario perfilInicial;
  final ServicioSesion servicioSesion;
  final ServicioAdministracion servicioAdministracion;
  final ServicioAdelantosCitas servicioAdelantos;
  final int pestanaInicial;
  final ServicioNotificacionesSistema servicioNotificaciones;
  final ServicioCalificacionesPaciente servicioCalificaciones;
  final GuardadorArchivoExportacion? guardadorArchivoExportacion;

  const PantallaInicioAdministrador({
    super.key,
    required this.perfilInicial,
    this.servicioSesion = const ServicioSesion(),
    this.servicioAdministracion = const ServicioAdministracion(),
    this.servicioAdelantos = const ServicioAdelantosCitas(),
    this.pestanaInicial = 0,
    this.servicioNotificaciones = const ServicioNotificacionesSistema(),
    this.servicioCalificaciones = const ServicioCalificacionesPaciente(),
    this.guardadorArchivoExportacion,
  });

  @override
  State<PantallaInicioAdministrador> createState() =>
      _PantallaInicioAdministradorState();
}

class _PantallaInicioAdministradorState
    extends State<PantallaInicioAdministrador> {
  static const int _elementosPorPaginaAdmin = 5;

  final GlobalKey<ScaffoldState> _claveScaffoldAdmin =
      GlobalKey<ScaffoldState>();
  late final ControladorAdministracion _controlador;
  late PerfilUsuario _perfilActual;
  final TextEditingController _controladorBusquedaUsuario =
      TextEditingController();
  final TextEditingController _controladorBusquedaCita =
      TextEditingController();

  int _indicePestana = 0;
  int _paginaActividadInicio = 0;
  int _paginaUsuariosVisible = 0;
  int _paginaProfesionalesVisible = 0;
  int _paginaCitasVisible = 0;
  String _busquedaCita = '';
  bool _estaCerrandoSesion = false;
  bool _exportandoArchivo = false;
  Map<String, ResumenAdelantoCita> _adelantosCitas = const {};
  String? _errorAdelantosAdmin;
  Map<String, ResumenCalificacionProfesionalDto> _resumenesCalificaciones =
      const {};
  bool _errorCargaCalificacionesAdmin = false;
  String? _ultimoMensajeExitoMostrado;
  List<NotificacionSistema> _notificacionesServidor =
      const <NotificacionSistema>[];
  final Set<String> _idsAvisosLocalesLeidos = <String>{};

  Future<void> _cargarResumenesCalificacionesAdmin() async {
    final puedeConsultar =
        ConfiguracionSupabase.estaConfigurado ||
        widget.servicioCalificaciones.ejecutorRpc != null;
    if (!puedeConsultar) return;
    try {
      final mapa = await widget.servicioCalificaciones
          .obtenerResumenesCalificaciones();
      if (mounted) {
        setState(() {
          _resumenesCalificaciones = mapa;
          _errorCargaCalificacionesAdmin = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorCargaCalificacionesAdmin = true;
        });
      }
    }
  }

  ResumenCalificacionProfesionalDto? _calificacionDeProfesional(
    ProfesionalAdministracion prof,
  ) {
    final idProf = prof.idProfesional?.trim();
    if (idProf != null &&
        idProf.isNotEmpty &&
        _resumenesCalificaciones.containsKey(idProf)) {
      return _resumenesCalificaciones[idProf];
    }
    return _resumenesCalificaciones[prof.idUsuario];
  }

  Future<void> _cargarResumenAdelantosAdmin() async {
    try {
      final mapa = await widget.servicioAdelantos
          .listarResumenAdelantosVisibles();
      if (mounted) {
        setState(() {
          _adelantosCitas = mapa;
          _errorAdelantosAdmin = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorAdelantosAdmin = ServicioAdelantosCitas.explicarError(error);
        });
      }
    }
  }

  Future<void> _recargarCitasYAdelantosAdmin() async {
    await Future.wait([
      _controlador.cargarTodasCitas(),
      _cargarResumenAdelantosAdmin(),
    ]);
  }

  bool get _esAdministrador => _perfilActual.rol == 'administrador';

  bool get _debeCargar =>
      ConfiguracionSupabase.estaConfigurado ||
      widget.servicioAdministracion.ejecutorRpc != null ||
      widget.servicioAdministracion.runtimeType != ServicioAdministracion;

  @override
  void initState() {
    super.initState();
    _perfilActual = widget.perfilInicial;
    _indicePestana = widget.pestanaInicial.clamp(0, 4);
    _controlador = ControladorAdministracion(
      servicio: widget.servicioAdministracion,
    );
    _controlador.addListener(_actualizarVista);
    if (_esAdministrador && _debeCargar) {
      unawaited(_inicializarInicioConPestanaInicial());
    }
    if (_esAdministrador && widget.servicioNotificaciones.estaDisponible) {
      unawaited(_cargarNotificacionesAdmin());
    }
  }

  Future<void> _inicializarInicioConPestanaInicial() async {
    await _inicializarInicio();
    if (!mounted) return;
    if (_indicePestana != 0) {
      await _cargarDatosPestana(_indicePestana);
    } else if (_controlador.resumen != null && _controlador.usuarios.isEmpty) {
      await _controlador.cargarTodosUsuarios();
    }
  }

  Future<void> _cargarDatosPestana(int indice) async {
    switch (indice) {
      case 1:
        await _controlador.cargarTodosUsuarios();
        break;
      case 2:
        await Future.wait([
          _controlador.cargarProfesionales(),
          _cargarResumenesCalificacionesAdmin(),
        ]);
        break;
      case 3:
        await _controlador.cargarEspecialidades();
        break;
      case 4:
        await _recargarCitasYAdelantosAdmin();
        break;
    }
  }

  Future<void> _inicializarInicio() async {
    await _controlador.cargarPendientes();
    if (!mounted) return;
    if (ConfiguracionSupabase.estaConfigurado ||
        widget.servicioAdministracion.ejecutorRpc != null) {
      await _controlador.cargarResumen();
      unawaited(_cargarFotoPerfilAdminSiAplica());
    }
  }

  Future<void> _cargarFotoPerfilAdminSiAplica() async {
    final fotoUrl = await widget.servicioAdministracion
        .obtenerFotoPerfilAdministradorPropio();
    if (!mounted || fotoUrl == null) return;
    if (_perfilActual.fotoUrl != fotoUrl) {
      setState(() {
        _perfilActual = _perfilActual.copiarCon(fotoUrl: fotoUrl);
      });
    }
  }

  void _actualizarVista() {
    if (!mounted) return;
    final mensajeExitoActual = _controlador.mensajeExito;
    if (mensajeExitoActual == null) {
      _ultimoMensajeExitoMostrado = null;
    } else if (mensajeExitoActual != _ultimoMensajeExitoMostrado) {
      _ultimoMensajeExitoMostrado = mensajeExitoActual;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        AvisoTemporalBloom.mostrarExito(
          context,
          mensaje: mensajeExitoActual,
          clave: const Key('avisoExitoAdministrador'),
        );
      });
    }
    setState(() {});
  }

  @override
  void dispose() {
    _controladorBusquedaUsuario.dispose();
    _controladorBusquedaCita.dispose();
    _controlador.removeListener(_actualizarVista);
    _controlador.dispose();
    super.dispose();
  }

  Future<void> _confirmarYCerrarSesion() async {
    if (_estaCerrandoSesion || _controlador.ocupado) return;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        key: const Key('dialogoConfirmarCierreSesionAdmin'),
        backgroundColor: context.paleta.colorSuperficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(contextoDialogo.tr('Cerrar sesión', 'Log out')),
        content: Text(
          contextoDialogo.tr(
            '¿Seguro que deseas salir de tu sesión de administrador?',
            'Are you sure you want to log out of your administrator session?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contextoDialogo).pop(false),
            child: Text(contextoDialogo.tr('Cancelar', 'Cancel')),
          ),
          ElevatedButton(
            key: const Key('botonConfirmarCerrarSesionAdmin'),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.paleta.colorError,
              foregroundColor: context.paleta.colorSobrePrincipal,
            ),
            onPressed: () => Navigator.of(contextoDialogo).pop(true),
            child: Text(contextoDialogo.tr('Cerrar sesión', 'Log out')),
          ),
        ],
      ),
    );
    if (confirmar == true && mounted) {
      await _cerrarSesion();
    }
  }

  void _abrirPerfilAdmin() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PantallaPerfilAdministrador(
          perfil: _perfilActual,
          alCambiarContrasena: _abrirCambiarClaveAdmin,
          alActualizarFoto: (nuevaFotoUrl) {
            if (!mounted) return;
            setState(() {
              _perfilActual = PerfilUsuario(
                id: _perfilActual.id,
                nombre: _perfilActual.nombre,
                apellido: _perfilActual.apellido,
                correo: _perfilActual.correo,
                rol: _perfilActual.rol,
                aprobacion: _perfilActual.aprobacion,
                cuentaActiva: _perfilActual.cuentaActiva,
                fotoUrl: nuevaFotoUrl,
              );
            });
          },
          alGuardarNombre: ({required nombre, required apellido}) async {
            final error = await _controlador.actualizarPerfilAdministrador(
              nombre: nombre,
              apellido: apellido,
            );
            if (error == null && mounted) {
              setState(() {
                _perfilActual = PerfilUsuario(
                  id: _perfilActual.id,
                  nombre: nombre,
                  apellido: apellido,
                  correo: _perfilActual.correo,
                  rol: _perfilActual.rol,
                  aprobacion: _perfilActual.aprobacion,
                  cuentaActiva: _perfilActual.cuentaActiva,
                  fotoUrl: _perfilActual.fotoUrl,
                );
              });
            }
            return error;
          },
        ),
      ),
    );
  }

  void _abrirGestionRolesAdmin() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PantallaGestionRolesAdmin(
          idAdministradorActual: _perfilActual.id,
          servicio: widget.servicioAdministracion,
          alActualizarRoles: () {
            if (!_debeCargar) return;
            unawaited(_controlador.cargarTodosUsuarios());
            unawaited(_controlador.cargarResumen());
          },
        ),
      ),
    );
  }

  void _abrirValidacionDemoAdmin() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const PantallaValidacionAutomaticaDemoAdmin(),
      ),
    );
  }

  void _abrirBitacoraActividadAdmin() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PantallaBitacoraActividadAdmin(
          servicio: widget.servicioAdministracion,
          eventosIniciales: _controlador.resumen?.actividadReciente ?? const [],
        ),
      ),
    );
  }

  void _irAProfesionalesConFiltro(String estado) {
    AvisoTemporalBloom.ocultarActual(context);
    _controlador.limpiarMensajes();
    setState(() => _indicePestana = 2);
    if (!_debeCargar) return;
    unawaited(
      Future.wait([
        _controlador.cargarProfesionales(estado: estado),
        _cargarResumenesCalificacionesAdmin(),
      ]),
    );
  }

  void _irAUsuariosConFiltroEstado(String estadoCuenta) {
    AvisoTemporalBloom.ocultarActual(context);
    _controlador.limpiarMensajes();
    setState(() {
      _indicePestana = 1;
      _paginaUsuariosVisible = 0;
    });
    _controlador.establecerFiltroEstadoUsuario(estadoCuenta);
    if (!_debeCargar) return;
    unawaited(
      _controlador.cargarTodosUsuarios(
        rol: 'todos',
        estadoCuenta: estadoCuenta,
      ),
    );
  }

  void _irACitasConEstado(String estado) {
    AvisoTemporalBloom.ocultarActual(context);
    _controlador.limpiarMensajes();
    setState(() {
      _indicePestana = 4;
      _paginaCitasVisible = 0;
    });
    if (!_debeCargar) return;
    unawaited(
      Future.wait([
        _controlador.cargarTodasCitas(estado: estado),
        _cargarResumenAdelantosAdmin(),
      ]),
    );
  }

  void _abrirAparienciaAdmin() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const PantallaAparienciaPsicobloom(),
      ),
    );
  }

  void _abrirIdiomaAdmin() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const PantallaIdiomaPsicobloom()),
    );
  }

  void _abrirCambiarClaveAdmin() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const PantallaCambiarClave()),
    );
  }

  void _abrirApoyoCrisisAdmin() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const PantallaApoyoCrisis()),
    );
  }

  void _abrirAjustesAdmin() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PantallaAjustesPsicobloom(
          rol: 'administrador',
          titulo: 'Ajustes de administración',
          perfil: _perfilActual,
          servicioNotificaciones: widget.servicioNotificaciones,
          mostrarZonaCuenta: false,
        ),
      ),
    );
  }

  Future<void> _cerrarSesion() async {
    if (_estaCerrandoSesion || _controlador.ocupado) return;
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

  void _cambiarPestana(int nuevoIndice) {
    if (_indicePestana == nuevoIndice) return;
    AvisoTemporalBloom.ocultarActual(context);
    _controlador.limpiarMensajes();
    setState(() => _indicePestana = nuevoIndice);
    if (!_debeCargar) return;

    switch (nuevoIndice) {
      case 0:
        unawaited(_inicializarInicio());
        break;
      case 1:
        if (_controlador.usuarios.isEmpty) {
          unawaited(_controlador.cargarTodosUsuarios());
        }
        break;
      case 2:
        if (_controlador.profesionales.isEmpty) {
          unawaited(_controlador.cargarProfesionales());
        }
        if (_resumenesCalificaciones.isEmpty) {
          unawaited(_cargarResumenesCalificacionesAdmin());
        }
        break;
      case 3:
        if (_controlador.especialidades.isEmpty) {
          unawaited(_controlador.cargarEspecialidades());
        }
        break;
      case 4:
        if (_controlador.citas.isEmpty) {
          unawaited(_controlador.cargarCitas(reiniciar: true));
        }
        unawaited(_cargarResumenAdelantosAdmin());
        break;
    }
  }

  void _abrirMantenimiento() {
    final resumen = _controlador.resumen;
    final adelantosPorRevisar = _adelantosCitas.values
        .where(
          (adelanto) =>
              adelanto.estadoAdelanto == 'comprobante_en_revision' ||
              adelanto.estadoAdelanto == 'observado',
        )
        .length;

    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PantallaMantenimientoAdministracion(
          servicioNotificaciones: widget.servicioNotificaciones,
          baseDatosOperativa: _debeCargar,
          usuariosRegistrados: resumen?.usuariosRegistrados ?? 0,
          profesionalesActivos: resumen?.profesionalesActivosAprobados ?? 0,
          profesionalesPendientes: _controlador.pendientes.length,
          citasPendientes: resumen?.citasPendientes ?? 0,
          citasFinalizadas: resumen?.citasFinalizadas ?? 0,
          adelantosPorRevisar: adelantosPorRevisar,
          cuentasBloqueadas: _controlador.totalUsuariosBloqueadosCargados,
          alAbrirSolicitudesPendientes: () =>
              _irAProfesionalesConFiltro('pendiente'),
          alAbrirCitasPendientes: () {
            setState(() {
              _indicePestana = 4;
              _paginaCitasVisible = 0;
            });
            unawaited(_controlador.cargarTodasCitas(estado: 'pendiente'));
            unawaited(_cargarResumenAdelantosAdmin());
          },
          alAbrirCuentasBloqueadas: () =>
              _irAUsuariosConFiltroEstado('inactivo'),
          alExportarCitas: () => unawaited(_exportarCitasDesdePoliticas()),
          alExportarUsuarios: () =>
              unawaited(_exportarUsuariosDesdePoliticas()),
        ),
      ),
    );
  }

  Future<void> _exportarCitasDesdePoliticas() async {
    if (_controlador.citas.isEmpty) {
      await _controlador.cargarTodasCitas();
      if (!mounted) return;
    }
    await _exportarCitasAdmin();
  }

  Future<void> _exportarUsuariosDesdePoliticas() async {
    if (_controlador.usuarios.isEmpty) {
      await _controlador.cargarUsuarios(reiniciar: true);
      if (!mounted) return;
    }
    await _exportarUsuariosAdmin();
  }

  Future<void> _cargarNotificacionesAdmin() async {
    if (!widget.servicioNotificaciones.estaDisponible) return;
    try {
      final lista = await widget.servicioNotificaciones.listarNotificaciones();
      if (!mounted) return;
      setState(() => _notificacionesServidor = lista);
    } catch (_) {
      // Si falla la red transitoriamente, conserva los avisos actuales.
    }
  }

  List<NotificacionSistema> _construirAvisosOperativosAdmin() {
    return _controlador.pendientes
        .map((profesional) {
          final especialidad =
              (profesional.especialidad?.trim().isNotEmpty ?? false)
              ? profesional.especialidad!.trim()
              : 'Psicología General';
          final idEvento = 'local_prof_pendiente_${profesional.idUsuario}';
          return NotificacionSistema(
            idEvento: idEvento,
            tipoEvento: 'nuevo_profesional_pendiente',
            titulo: 'Profesional pendiente de revisión',
            cuerpo:
                '${profesional.nombreCompleto} ($especialidad) espera aprobación.',
            datos: <String, dynamic>{
              'ruta': 'admin_profesionales',
              'id_usuario_profesional': profesional.idUsuario,
              if (profesional.idProfesional != null)
                'id_profesional': profesional.idProfesional!,
            },
            leida: _idsAvisosLocalesLeidos.contains(idEvento),
            creadoEn: profesional.creadoEn,
          );
        })
        .toList(growable: false);
  }

  int get _totalNotificacionesNoLeidasAdmin {
    final servidorNoLeidas = _notificacionesServidor
        .where((n) => !n.leida)
        .toList(growable: false);
    final idsCubiertos = <String>{};
    for (final n in servidorNoLeidas) {
      if (n.tipoEvento == 'nuevo_profesional_pendiente') {
        final idUsr = n.datos['id_usuario_profesional']?.toString().trim();
        final idProf = n.datos['id_profesional']?.toString().trim();
        if (idUsr != null && idUsr.isNotEmpty) idsCubiertos.add(idUsr);
        if (idProf != null && idProf.isNotEmpty) idsCubiertos.add(idProf);
      }
    }

    var total = servidorNoLeidas.length;
    for (final local in _construirAvisosOperativosAdmin()) {
      if (local.leida) continue;
      final idUsr = local.datos['id_usuario_profesional']?.toString().trim();
      final idProf = local.datos['id_profesional']?.toString().trim();
      final yaCubierto =
          (idUsr != null && idsCubiertos.contains(idUsr)) ||
          (idProf != null && idsCubiertos.contains(idProf));
      if (!yaCubierto) {
        total++;
      }
    }
    return total;
  }

  Future<void> _abrirCentroNotificacionesAdmin() async {
    NotificacionFlotanteBloom.cerrarActual(context);
    final avisosLocales = _construirAvisosOperativosAdmin();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => HojaNotificacionesSistema(
        servicio: widget.servicioNotificaciones,
        descripcionSinNotificaciones: 'Cuando haya nuevos profesionales por revisar, alertas de moderación o resúmenes operativos aparecerán aquí.',
        notificacionesIniciales: widget.servicioNotificaciones.estaDisponible
            ? null
            : const <NotificacionSistema>[],
        notificacionesAdicionales: avisosLocales,
        alMarcarUnaLeidaLocal: (item) {
          if (!mounted) return;
          setState(() => _idsAvisosLocalesLeidos.add(item.idEvento));
        },
        alMarcarTodasLeidasLocal: () {
          if (!mounted) return;
          setState(() {
            for (final item in avisosLocales) {
              _idsAvisosLocalesLeidos.add(item.idEvento);
            }
          });
        },
        alSeleccionarNotificacion: _navegarDesdeNotificacionAdmin,
      ),
    );
    if (mounted && widget.servicioNotificaciones.estaDisponible) {
      unawaited(_cargarNotificacionesAdmin());
    }
  }

  void _navegarDesdeNotificacionAdmin(NotificacionSistema item) {
    final ruta = item.destino.ruta;
    if (ruta == 'admin_profesionales') {
      _cambiarPestana(2);
      if (_debeCargar) {
        unawaited(_controlador.cargarProfesionales());
        unawaited(_controlador.cargarPendientes());
      }
    } else if (ruta == 'admin_usuarios') {
      _cambiarPestana(1);
      if (_debeCargar) {
        unawaited(_controlador.cargarUsuarios(reiniciar: true));
      }
    } else if (ruta == 'admin_citas_usuario') {
      _cambiarPestana(4);
      if (_debeCargar) {
        unawaited(_recargarCitasYAdelantosAdmin());
      }
    } else {
      _cambiarPestana(0);
      if (_debeCargar) {
        unawaited(_inicializarInicio());
      }
    }
  }

  Future<void> _aprobar(String idUsuario) async {
    final ok = await _controlador.decidirSolicitud(
      profesionalId: idUsuario,
      aprobar: true,
    );
    if (ok && mounted && _controlador.resumen != null) {
      unawaited(_controlador.cargarResumen());
    }
    if (ok && mounted && widget.servicioNotificaciones.estaDisponible) {
      unawaited(_cargarNotificacionesAdmin());
    }
  }

  Future<void> _rechazar({
    required String idUsuario,
    required String nombreCompleto,
  }) async {
    var textoMotivo = '';
    String? errorValidacionMotivo;
    final motivo = await showDialog<String>(
      context: context,
      builder: (contextoDialogo) => StatefulBuilder(
        builder: (contextoEstado, actualizarEstadoDialogo) => AlertDialog(
          backgroundColor: context.paleta.colorSuperficie,
          title: Text(
            contextoEstado.tr('Rechazar solicitud', 'Decline request'),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  contextoEstado.tr(
                    'Profesional: $nombreCompleto',
                    'Specialist: $nombreCompleto',
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    color: context.paleta.colorTextoSecundario,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  onChanged: (valor) {
                    textoMotivo = valor;
                    if (errorValidacionMotivo != null) {
                      actualizarEstadoDialogo(() {
                        errorValidacionMotivo = null;
                      });
                    }
                  },
                  decoration: InputDecoration(
                    labelText: contextoEstado.tr(
                      'Motivo de rechazo (mínimo 5 caracteres)',
                      'Reason for declining (min. 5 characters)',
                    ),
                    errorText: errorValidacionMotivo,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(contextoDialogo),
              child: Text(contextoEstado.tr('Cancelar', 'Cancel')),
            ),
            ElevatedButton(
              onPressed: () {
                final texto = textoMotivo.trim();
                if (texto.length < 5) {
                  actualizarEstadoDialogo(() {
                    errorValidacionMotivo = contextoEstado.tr(
                      'Indica un motivo de rechazo de al menos 5 caracteres.',
                      'Enter a reason of at least 5 characters.',
                    );
                  });
                  return;
                }
                Navigator.pop(contextoDialogo, texto);
              },
              child: Text(
                contextoEstado.tr('Confirmar rechazo', 'Confirm decline'),
              ),
            ),
          ],
        ),
      ),
    );

    if (motivo == null || !mounted) return;
    final ok = await _controlador.decidirSolicitud(
      profesionalId: idUsuario,
      aprobar: false,
      motivo: motivo,
    );
    if (ok && mounted && _controlador.resumen != null) {
      unawaited(_controlador.cargarResumen());
    }
    if (ok && mounted && widget.servicioNotificaciones.estaDisponible) {
      unawaited(_cargarNotificacionesAdmin());
    }
  }

  Future<void> _mostrarHistorialEstadoCuenta({
    required String usuarioId,
    required String nombreCuenta,
    required String correoCuenta,
  }) async {
    Future<({List<RegistroEstadoCuentaAdmin> registros, String? error})>
    cargarHistorial() async {
      try {
        final lista = await _controlador.consultarHistorialEstadoCuenta(
          usuarioId: usuarioId,
        );
        return (registros: lista, error: null);
      } catch (error) {
        return (
          registros: const <RegistroEstadoCuentaAdmin>[],
          error: error.toString(),
        );
      }
    }

    var futuraCarga = cargarHistorial();

    await showDialog<void>(
      context: context,
      builder: (contextoDialogo) => StatefulBuilder(
        builder: (contextoEstado, actualizarEstado) => AlertDialog(
          key: Key('dialogoHistorialEstadoCuenta_$usuarioId'),
          backgroundColor: context.paleta.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Row(
            children: [
              Icon(Icons.history_rounded, color: context.paleta.colorPrincipal),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Historial de estado de cuenta',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$nombreCuenta ($correoCuenta)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: context.paleta.colorTexto,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child:
                      FutureBuilder<
                        ({
                          List<RegistroEstadoCuentaAdmin> registros,
                          String? error,
                        })
                      >(
                        future: futuraCarga,
                        builder: (contextoFuturo, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return Padding(
                              padding: EdgeInsets.symmetric(vertical: 24),
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: context.paleta.colorPrincipal,
                                ),
                              ),
                            );
                          }
                          final resultado = snapshot.data;
                          if (resultado == null || resultado.error != null) {
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  resultado?.error ?? 'No se pudo consultar el historial de estado de cuenta.',
                                  style: TextStyle(
                                    color: context.paleta.colorError,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton.icon(
                                  key: const Key(
                                    'botonReintentarHistorialCuenta',
                                  ),
                                  onPressed: () {
                                    actualizarEstado(() {
                                      futuraCarga = cargarHistorial();
                                    });
                                  },
                                  icon: const Icon(
                                    Icons.refresh_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Reintentar'),
                                ),
                              ],
                            );
                          }
                          final registros = resultado.registros;
                          if (registros.isEmpty) {
                            return Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Text(
                                'Esta cuenta aún no registra eventos de desactivación ni reactivación.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: context.paleta.colorTextoSecundario,
                                ),
                              ),
                            );
                          }
                          return ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 340),
                            child: ListView.separated(
                              shrinkWrap: true,
                              itemCount: registros.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, indice) {
                                final item = registros[indice];
                                final esReactivacion = item.esReactivacion;
                                final colorEstado = esReactivacion
                                    ? context.paleta.colorExito
                                    : context.paleta.colorError;
                                final colorFondo = esReactivacion
                                    ? context.paleta.colorFondoExito
                                    : context.paleta.colorFondoError;
                                final fechaTexto = item.fechaEvento != null
                                    ? _formatearFechaHoraEvento(
                                        item.fechaEvento!,
                                      )
                                    : 'Fecha no disponible';

                                return Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: context.paleta.colorFondo,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: context.paleta.colorBorde,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: colorFondo,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              item.accion,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.bold,
                                                color: colorEstado,
                                              ),
                                            ),
                                          ),
                                          const Spacer(),
                                          Text(
                                            fechaTexto,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: TemaPsicobloom
                                                  .colorTextoSecundario,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Motivo: ${item.motivo}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                          color: context.paleta.colorTexto,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Administrador: ${item.nombreAdministrador}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: TemaPsicobloom
                                              .colorTextoSecundario,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(contextoDialogo).pop(),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      ),
    );
  }

  String _formatearFechaHoraEvento(DateTime fechaUtc) {
    final local = fechaUtc.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final h = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$d/$m/${local.year} $h:$min';
  }

  Future<void> _confirmarCambioEstadoCuenta({
    required String usuarioId,
    required String nombreCuenta,
    required String correoCuenta,
    required bool activar,
  }) async {
    var motivo = '';
    String? errorMotivo;
    final confirmado = await showDialog<String>(
      context: context,
      builder: (contextoDialogo) => StatefulBuilder(
        builder: (contextoEstado, actualizarEstado) => AlertDialog(
          backgroundColor: context.paleta.colorSuperficie,
          title: Text(activar ? 'Reactivar cuenta' : 'Desactivar cuenta'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cuenta afectada: $nombreCuenta ($correoCuenta)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  activar
                      ? 'La cuenta volverá a tener acceso según su rol. Si es profesional, conservará su estado de aprobación previo (no se aprueba automáticamente).'
                      : 'La cuenta quedará restringida en el servidor conservando su perfil, citas y relaciones históricas.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: context.paleta.colorTextoSecundario,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (valor) {
                    motivo = valor;
                    if (errorMotivo != null) {
                      actualizarEstado(() => errorMotivo = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Motivo administrativo (mín. 5 caracteres)',
                    errorText: errorMotivo,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(contextoDialogo),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: activar
                    ? context.paleta.colorSecundario
                    : context.paleta.colorError,
              ),
              onPressed: () {
                final limpio = motivo.trim();
                if (limpio.length < 5) {
                  actualizarEstado(
                    () => errorMotivo =
                        'Ingresa un motivo de al menos 5 caracteres.',
                  );
                  return;
                }
                if (limpio.length > 500) {
                  actualizarEstado(
                    () => errorMotivo =
                        'El motivo no puede superar los 500 caracteres.',
                  );
                  return;
                }
                Navigator.pop(contextoDialogo, limpio);
              },
              child: Text(activar ? 'Confirmar reactivación' : 'Desactivar'),
            ),
          ],
        ),
      ),
    );

    if (confirmado == null || !mounted) return;
    await _controlador.cambiarEstadoCuenta(
      usuarioId: usuarioId,
      activo: activar,
      motivo: confirmado,
    );
    if (!mounted) return;
    if (_controlador.mensajeError != null) {
      NotificacionFlotanteBloom.mostrar(
        context,
        mensaje: _controlador.mensajeError!,
        tipo: TipoNotificacionFlotante.error,
      );
    } else if (_controlador.mensajeExito != null) {
      NotificacionFlotanteBloom.mostrar(
        context,
        mensaje: _controlador.mensajeExito!,
        tipo: TipoNotificacionFlotante.exito,
      );
      if (widget.servicioNotificaciones.estaDisponible) {
        unawaited(_cargarNotificacionesAdmin());
      }
    }
  }

  Future<void> _mostrarDialogoCorreccionUsuario(
    UsuarioAdministracion usuario,
  ) async {
    final guardado = await showDialog<bool>(
      context: context,
      builder: (_) => _DialogoCorreccionUsuario(
        usuario: usuario,
        controlador: _controlador,
      ),
    );

    if (guardado == true && mounted) {
      unawaited(_controlador.cargarUsuarios(reiniciar: true));
    }
  }

  Future<void> _mostrarDialogoEspecialidad([Especialidad? existente]) async {
    final guardada = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _DialogoEspecialidad(existente: existente, controlador: _controlador),
    );

    // No hacer setState aquí - el controller ya notificó y la UI se actualiza sola
    // Mostrar SnackBar de confirmación si se guardó
    if (guardada == true && mounted) {
      final mensaje = existente == null
          ? 'Especialidad creada correctamente.'
          : 'Especialidad actualizada correctamente.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(mensaje),
          backgroundColor: context.paleta.colorExito,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_esAdministrador) {
      return Scaffold(
        body: FondoDecorativoBloom(
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 48,
                      color: context.paleta.colorError,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.tr('Acceso restringido', 'Restricted access'),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.tr(
                        'Esta sección está disponible únicamente para cuentas de administrador.',
                        'This section is available only for administrator accounts.',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.paleta.colorTextoSecundario,
                      ),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton(
                      onPressed: _cerrarSesion,
                      child: Text(context.tr('Cerrar sesión', 'Sign out')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      key: _claveScaffoldAdmin,
      backgroundColor: context.paleta.colorFondo,
      drawer: PanelMenuDesplegableAdministrador(
        perfil: _perfilActual,
        totalProfesionalesPendientes:
            _controlador.resumen?.profesionalesPendientes ??
            _controlador.pendientes.length,
        totalCitasPendientes: _controlador.resumen?.citasPendientes ?? 0,
        totalCuentasBloqueadas: _controlador.totalUsuariosBloqueadosCargados,
        notificacionesNoLeidas: _totalNotificacionesNoLeidasAdmin,
        estaCerrandoSesion: _estaCerrandoSesion,
        alAbrirPerfilAdmin: _abrirPerfilAdmin,
        alAbrirApariencia: _abrirAparienciaAdmin,
        alAbrirIdioma: _abrirIdiomaAdmin,
        alCambiarContrasena: _abrirCambiarClaveAdmin,
        alAbrirProfesionalesPendientes: () =>
            _irAProfesionalesConFiltro('pendiente'),
        alAbrirCuentasBloqueadas: () => _irAUsuariosConFiltroEstado('inactivo'),
        alAbrirBitacoraActividad: _abrirBitacoraActividadAdmin,
        alAbrirGestionRoles: _abrirGestionRolesAdmin,
        alAbrirValidacionDemo: _abrirValidacionDemoAdmin,
        alAbrirMantenimiento: _abrirMantenimiento,
        alAbrirNotificaciones: _abrirCentroNotificacionesAdmin,
        alAbrirApoyoCrisis: _abrirApoyoCrisisAdmin,
        alAbrirAjustes: _abrirAjustesAdmin,
        alSolicitarCierreSesion: _confirmarYCerrarSesion,
      ),
      body: FondoDecorativoBloom(
        child: SafeArea(
          child: Column(
            children: [
              _construirCabecera(),
              if (_controlador.mensajeError != null)
                _construirBanner(
                  mensaje: _controlador.mensajeError!,
                  esError: true,
                ),
              Expanded(
                child: IndexedStack(
                  index: _indicePestana,
                  children: [
                    _construirPestanaInicio(),
                    _construirPestanaUsuarios(),
                    _construirPestanaProfesionales(),
                    _construirPestanaEspecialidades(),
                    _construirPestanaCitas(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _indicePestana,
        onDestinationSelected: _cambiarPestana,
        backgroundColor: context.paleta.colorSuperficie,
        indicatorColor: context.paleta.colorLavanda,
        destinations: [
          NavigationDestination(
            key: const Key('navAdmin_inicio'),
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: context.tr('Inicio', 'Home'),
          ),
          NavigationDestination(
            key: const Key('navAdmin_usuarios'),
            icon: const Icon(Icons.people_outline_rounded),
            selectedIcon: const Icon(Icons.people_rounded),
            label: context.tr('Usuarios', 'Users'),
          ),
          NavigationDestination(
            key: const Key('navAdmin_profesionales'),
            icon: const Icon(Icons.medical_services_outlined),
            selectedIcon: const Icon(Icons.medical_services_rounded),
            label: context.tr('Equipo', 'Team'),
          ),
          NavigationDestination(
            key: const Key('navAdmin_especialidades'),
            icon: const Icon(Icons.menu_book_outlined),
            selectedIcon: const Icon(Icons.menu_book_rounded),
            label: context.tr('Áreas', 'Areas'),
          ),
          NavigationDestination(
            key: const Key('navAdmin_citas'),
            icon: const Icon(Icons.calendar_today_outlined),
            selectedIcon: const Icon(Icons.calendar_today_rounded),
            label: context.tr('Citas', 'Appts'),
          ),
        ],
      ),
    );
  }

  Widget _construirCabecera() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: context.tr(
              'Abrir menú de administración',
              'Open administration menu',
            ),
            child: IconButton(
              key: const Key('botonMenuAdministrador'),
              tooltip: context.tr('Abrir menú', 'Open menu'),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: () => _claveScaffoldAdmin.currentState?.openDrawer(),
              icon: Icon(
                Icons.menu_rounded,
                color: context.paleta.colorPrincipalOscuro,
                size: 26,
              ),
            ),
          ),
          const SizedBox(width: 2),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              'assets/imagenes/icono_psicobloom_definitivo.png',
              width: 34,
              height: 34,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: context.paleta.colorLavanda,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.admin_panel_settings_outlined,
                  color: context.paleta.colorPrincipal,
                  size: 20,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('Administración PsicoBloom', 'PsicoBloom Admin'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorPrincipalOscuro,
                  ),
                ),
                Text(
                  _perfilActual.nombreCompleto,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: context.paleta.colorTextoSecundario,
                  ),
                ),
              ],
            ),
          ),
          _construirBotonNotificacionesAdmin(),
        ],
      ),
    );
  }

  Widget _construirBotonNotificacionesAdmin() {
    final noLeidas = _totalNotificacionesNoLeidasAdmin;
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

    return Semantics(
      button: true,
      label: etiquetaAccesible,
      child: IconButton(
        key: const Key('botonNotificacionesAdmin'),
        tooltip: context.tr('Notificaciones', 'Notifications'),
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: _abrirCentroNotificacionesAdmin,
        icon: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(
              noLeidas > 0
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_none_rounded,
            ),
            if (noLeidas > 0)
              Positioned(
                right: -5,
                top: -4,
                child: Container(
                  key: const Key('badgeNotificacionesAdmin'),
                  constraints: const BoxConstraints(
                    minWidth: 17,
                    minHeight: 17,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: context.paleta.colorPrincipal,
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
                      height: 1.0,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _construirBanner({required String mensaje, required bool esError}) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: esError
            ? context.paleta.colorFondoError
            : context.paleta.colorFondoExito,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        mensaje,
        style: TextStyle(
          fontSize: 13,
          color: esError
              ? context.paleta.colorError
              : context.paleta.colorExito,
        ),
      ),
    );
  }

  Widget _construirPestanaInicio() {
    final resumen = _controlador.resumen;
    final totalPendientesRevision = _controlador.pendientes.isNotEmpty
        ? _controlador.pendientes.length
        : (resumen?.profesionalesPendientes ?? 0);

    return ContenedorRecargaBloom(
      alRecargar: _inicializarInicio,
      child: ListView(
        physics: ContenedorRecargaBloom.fisicaDesplazamiento,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        children: [
          Text(
            context.tr('Panel de administración', 'Administration dashboard'),
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: context.paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            context.tr(
              'Resumen general del sistema',
              'System overview & priority actions',
            ),
            style: TextStyle(
              fontSize: 13.5,
              color: context.paleta.colorTextoSecundario,
            ),
          ),
          if (totalPendientesRevision > 0) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('bannerAccionPrioritariaAdmin'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.paleta.colorFondoAdvertencia,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: context.paleta.colorAdvertencia.withValues(
                    alpha: 0.45,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: context.paleta.colorSuperficie,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.pending_actions_rounded,
                      color: context.paleta.colorAdvertencia,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('Acción requerida', 'Action required'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: context.paleta.colorAdvertencia,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          totalPendientesRevision == 1
                              ? context.tr(
                                  '1 profesional espera aprobación',
                                  '1 specialist awaits approval',
                                )
                              : context.tr(
                                  '$totalPendientesRevision profesionales esperan aprobación',
                                  '$totalPendientesRevision specialists await approval',
                                ),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: context.paleta.colorTexto,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    key: const Key('botonRevisarPendientesAdmin'),
                    onPressed: () => _irAProfesionalesConFiltro('pendiente'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.paleta.colorAdvertencia,
                      foregroundColor: context.paleta.colorSobrePrincipal,
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: Text(context.tr('Revisar', 'Review')),
                  ),
                ],
              ),
            ),
          ],
          if (_controlador.totalUsuariosBloqueadosCargados > 0) ...[
            const SizedBox(height: 10),
            Container(
              key: const Key('bannerCuentasBloqueadasAdmin'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: context.paleta.colorFondoError.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: context.paleta.colorError.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.person_off_outlined,
                    color: context.paleta.colorError,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _controlador.totalUsuariosBloqueadosCargados == 1
                          ? context.tr(
                              '1 cuenta bloqueada o deshabilitada',
                              '1 blocked or disabled account',
                            )
                          : context.tr(
                              '${_controlador.totalUsuariosBloqueadosCargados} cuentas bloqueadas o deshabilitadas',
                              '${_controlador.totalUsuariosBloqueadosCargados} blocked or disabled accounts',
                            ),
                      style: TextStyle(
                        fontSize: 12.8,
                        fontWeight: FontWeight.w700,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const Key('botonVerBloqueadosDesdeInicio'),
                    onPressed: () => _irAUsuariosConFiltroEstado('inactivo'),
                    child: Text(context.tr('Ver', 'View')),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (resumen != null) ...[
            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.55,
              children: [
                TarjetaKpiAdministracion(
                  icono: Icons.people_outline_rounded,
                  colorIcono: context.paleta.colorPrincipal,
                  colorFondoIcono: context.paleta.colorLavanda,
                  etiqueta: context.tr(
                    'Usuarios registrados',
                    'Registered users',
                  ),
                  valor: resumen.usuariosRegistrados,
                  alTocar: () => _irAUsuariosConFiltroEstado('todos'),
                ),
                TarjetaKpiAdministracion(
                  icono: Icons.verified_user_outlined,
                  colorIcono: context.paleta.colorSecundario,
                  colorFondoIcono: context.paleta.colorMenta,
                  etiqueta: context.tr(
                    'Profesionales activos',
                    'Active specialists',
                  ),
                  valor: resumen.profesionalesActivosAprobados,
                  alTocar: () => _irAProfesionalesConFiltro('aprobado'),
                ),
                TarjetaKpiAdministracion(
                  icono: Icons.pending_actions_outlined,
                  colorIcono: context.paleta.colorAdvertencia,
                  colorFondoIcono: context.paleta.colorFondoAdvertencia,
                  etiqueta: context.tr(
                    'Prof. pendientes',
                    'Pending specialists',
                  ),
                  valor: resumen.profesionalesPendientes,
                  alTocar: () => _irAProfesionalesConFiltro('pendiente'),
                ),
                TarjetaKpiAdministracion(
                  icono: Icons.flag_outlined,
                  colorIcono: context.paleta.colorPrincipalOscuro,
                  colorFondoIcono: context.paleta.colorLavanda,
                  etiqueta: context.tr(
                    'Solicitudes de cita',
                    'Pending requests',
                  ),
                  valor: resumen.citasPendientes,
                  alTocar: () => _irACitasConEstado('pendiente'),
                ),
                TarjetaKpiAdministracion(
                  icono: Icons.check_rounded,
                  colorIcono: context.paleta.colorExito,
                  colorFondoIcono: context.paleta.colorFondoExito,
                  etiqueta: context.tr('Citas confirmadas', 'Confirmed appts'),
                  valor: resumen.citasConfirmadas,
                  alTocar: () => _irACitasConEstado('confirmada'),
                ),
                TarjetaKpiAdministracion(
                  icono: Icons.task_alt_rounded,
                  colorIcono: context.paleta.colorInformacion,
                  colorFondoIcono: context.paleta.colorFondoInformacion,
                  etiqueta: context.tr('Citas finalizadas', 'Completed appts'),
                  valor: resumen.citasFinalizadas,
                  alTocar: () => _irACitasConEstado('finalizada'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            GraficoDonutCitas(
              resumen: resumen,
              alSeleccionarEstado: _irACitasConEstado,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('Actividad reciente', 'Recent activity'),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: context.paleta.colorTexto,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const Key('botonVerBitacoraCompletaAdmin'),
                  onPressed: _abrirBitacoraActividadAdmin,
                  icon: const Icon(Icons.history_rounded, size: 17),
                  label: Text(context.tr('Ver historial', 'View history')),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (resumen.actividadReciente.isEmpty)
              Text(
                context.tr(
                  'Sin actividad reciente registrada.',
                  'No recent activity recorded.',
                ),
                style: TextStyle(color: context.paleta.colorTextoSecundario),
              )
            else
              _construirActividadRecientePaginada(resumen.actividadReciente),
          ],
          if (resumen == null && _controlador.pendientes.isNotEmpty) ...[
            const SizedBox(height: 12),
            ..._controlador.pendientes.map(
              (solicitud) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.paleta.colorSuperficie,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: context.paleta.colorBorde),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      solicitud.nombreCompleto,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      solicitud.correo,
                      style: TextStyle(
                        fontSize: 13,
                        color: context.paleta.colorTextoSecundario,
                      ),
                    ),
                    if (solicitud.especialidad != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        context.tr(
                          'Especialidad: ${solicitud.especialidad}',
                          'Specialty: ${solicitud.especialidad}',
                        ),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                    if (solicitud.numeroRegistro != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        context.tr(
                          'Registro profesional: ${solicitud.numeroRegistro}',
                          'Professional license: ${solicitud.numeroRegistro}',
                        ),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _controlador.ocupado
                                ? null
                                : () => _rechazar(
                                    idUsuario: solicitud.idUsuario,
                                    nombreCompleto: solicitud.nombreCompleto,
                                  ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: context.paleta.colorError,
                              minimumSize: const Size(0, 44),
                            ),
                            child: Text(context.tr('Rechazar', 'Decline')),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _controlador.ocupado
                                ? null
                                : () => _aprobar(solicitud.idUsuario),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                            ),
                            child: Text(context.tr('Aprobar', 'Approve')),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (resumen == null &&
              _controlador.pendientes.isEmpty &&
              !_controlador.estaCargando) ...[
            const SizedBox(height: 12),
            Text(
              context.tr(
                'No hay solicitudes profesionales pendientes de revisión en este momento.',
                'There are no specialist applications pending review right now.',
              ),
              style: TextStyle(color: context.paleta.colorTextoSecundario),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _inicializarInicio,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(context.tr('Reintentar', 'Retry')),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirActividadRecientePaginada(
    List<EventoActividadAdmin> eventos,
  ) {
    final totalPaginas = eventos.isEmpty
        ? 1
        : ((eventos.length - 1) ~/ _elementosPorPaginaAdmin) + 1;
    final paginaSegura = _paginaActividadInicio.clamp(0, totalPaginas - 1);
    final inicio = paginaSegura * _elementosPorPaginaAdmin;
    final fin = (inicio + _elementosPorPaginaAdmin).clamp(0, eventos.length);
    final lote = eventos.sublist(inicio, fin);

    return PaginadorDeslizanteBloom<EventoActividadAdmin>(
      claveBase: 'paginadorActividadInicio',
      etiquetaSemantica: context.tr('Actividad reciente', 'Recent activity'),
      etiquetaElementosEs: 'Eventos',
      etiquetaElementosEn: 'Events',
      elementosPagina: lote,
      paginaActual: paginaSegura,
      totalElementos: eventos.length,
      elementosPorPagina: _elementosPorPaginaAdmin,
      alCambiarPagina: (nuevaPagina) {
        setState(() => _paginaActividadInicio = nuevaPagina);
      },
      constructorElemento: (context, evento, _) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        color: context.paleta.colorSuperficie,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: context.paleta.colorBorde),
        ),
        child: ListTile(
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => PantallaDetalleAccionAdmin(evento: evento),
            ),
          ),
          leading: CircleAvatar(
            backgroundColor: context.paleta.colorLavanda,
            child: Icon(
              evento.tipo == 'solicitud_cita'
                  ? Icons.calendar_month_outlined
                  : evento.tipo == 'nuevo_profesional'
                  ? Icons.medical_services_outlined
                  : Icons.history_rounded,
              color: context.paleta.colorPrincipal,
              size: 20,
            ),
          ),
          title: Text(
            evento.tituloLocalizado(context),
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
          ),
          subtitle: Text(
            evento.detalleLocalizado(context),
            style: const TextStyle(fontSize: 12.5),
          ),
          trailing: evento.fecha != null
              ? Text(
                  _formatearFechaCorta(evento.fecha!),
                  style: TextStyle(
                    fontSize: 11,
                    color: context.paleta.colorTextoSecundario,
                  ),
                )
              : null,
        ),
      ),
    );
  }

  Widget _construirPestanaUsuarios() {
    final filtrados = _controlador.usuariosFiltradosPorEstado;
    final totalPaginas = filtrados.isEmpty
        ? 1
        : ((filtrados.length - 1) ~/ _elementosPorPaginaAdmin) + 1;
    final paginaSegura = _paginaUsuariosVisible.clamp(0, totalPaginas - 1);
    final inicio = paginaSegura * _elementosPorPaginaAdmin;
    final fin = (inicio + _elementosPorPaginaAdmin).clamp(0, filtrados.length);
    final usuariosPagina = filtrados.isEmpty
        ? const <UsuarioAdministracion>[]
        : filtrados.sublist(inicio, fin);

    return ContenedorRecargaBloom(
      alRecargar: () async {
        setState(() => _paginaUsuariosVisible = 0);
        await _controlador.cargarTodosUsuarios();
      },
      child: ListView(
        physics: ContenedorRecargaBloom.fisicaDesplazamiento,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('Gestión de usuarios', 'User management'),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                    Text(
                      context.tr(
                        '${_controlador.usuarios.length} en vista · ${_controlador.totalUsuariosActivosCargados} activos · ${_controlador.totalUsuariosBloqueadosCargados} bloqueados',
                        '${_controlador.usuarios.length} loaded · ${_controlador.totalUsuariosActivosCargados} active · ${_controlador.totalUsuariosBloqueadosCargados} blocked',
                      ),
                      style: TextStyle(
                        fontSize: 12.2,
                        color: context.paleta.colorTextoSecundario,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                key: const Key('botonExportarUsuariosAdmin'),
                onPressed: (_controlador.usuarios.isEmpty || _exportandoArchivo)
                    ? null
                    : _exportarUsuariosAdmin,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.download_outlined, size: 18),
                label: Text(context.tr('Exportar', 'Export')),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('buscadorUsuariosAdmin'),
            controller: _controladorBusquedaUsuario,
            onSubmitted: (valor) {
              setState(() => _paginaUsuariosVisible = 0);
              _controlador.cargarTodosUsuarios(busqueda: valor);
            },
            decoration: InputDecoration(
              hintText: context.tr(
                'Buscar por nombre o correo',
                'Search by name or email',
              ),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_forward_rounded),
                tooltip: context.tr('Buscar', 'Search'),
                onPressed: () {
                  setState(() => _paginaUsuariosVisible = 0);
                  _controlador.cargarTodosUsuarios(
                    busqueda: _controladorBusquedaUsuario.text,
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final opcion in [
                ('todos', context.tr('Todos', 'All')),
                ('paciente', context.tr('Pacientes', 'Patients')),
                ('profesional', context.tr('Profesionales', 'Specialists')),
              ])
                ChoiceChip(
                  key: Key('filtroRolUsuario_${opcion.$1}'),
                  label: Text(opcion.$2),
                  selected: _controlador.filtroRolUsuario == opcion.$1,
                  selectedColor: context.paleta.colorLavanda,
                  onSelected: (_) {
                    setState(() => _paginaUsuariosVisible = 0);
                    _controlador.cargarTodosUsuarios(rol: opcion.$1);
                  },
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final opcionEstado in [
                ('todos', context.tr('Cualquier estado', 'Any status')),
                ('activo', context.tr('Activos', 'Active')),
                ('inactivo', context.tr('Bloqueados', 'Blocked')),
              ])
                ChoiceChip(
                  key: Key('filtroEstadoUsuario_${opcionEstado.$1}'),
                  label: Text(opcionEstado.$2),
                  selected: _controlador.filtroEstadoUsuario == opcionEstado.$1,
                  selectedColor: opcionEstado.$1 == 'inactivo'
                      ? context.paleta.colorFondoError
                      : context.paleta.colorMenta,
                  onSelected: (_) {
                    setState(() => _paginaUsuariosVisible = 0);
                    _controlador.establecerFiltroEstadoUsuario(opcionEstado.$1);
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_controlador.estaCargando && _controlador.usuarios.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (filtrados.isEmpty)
            _construirEstadoVacio(
              context.tr(
                'No hay usuarios para el filtro actual.',
                'No users match the selected filter.',
              ),
              () {
                setState(() => _paginaUsuariosVisible = 0);
                _controlador.cargarTodosUsuarios();
              },
            )
          else
            PaginadorDeslizanteBloom<UsuarioAdministracion>(
              claveBase: 'paginadorUsuariosAdmin',
              etiquetaSemantica: context.tr(
                'Listado de usuarios registrados',
                'Registered users list',
              ),
              etiquetaElementosEs: 'Usuarios',
              etiquetaElementosEn: 'Users',
              elementosPagina: usuariosPagina,
              paginaActual: paginaSegura,
              totalElementos: filtrados.length,
              elementosPorPagina: _elementosPorPaginaAdmin,
              estaCargando: _controlador.estaCargando,
              alCambiarPagina: (nuevaPagina) {
                setState(() => _paginaUsuariosVisible = nuevaPagina);
              },
              constructorElemento: (context, usuario, _) => Container(
                key: Key('tarjetaUsuarioAdmin_${usuario.id}'),
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.paleta.colorSuperficie,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: context.paleta.colorBorde),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        AvatarInicialesOFotoAdmin(
                          nombre: usuario.nombreCompleto,
                          fotoUrl: usuario.fotoUrl,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                usuario.nombreCompleto,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14.5,
                                ),
                              ),
                              Text(
                                usuario.correo,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: context.paleta.colorTextoSecundario,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  EtiquetaEstadoAdministracion(
                                    texto: usuario.rolLegible,
                                    colorTexto:
                                        context.paleta.colorPrincipalOscuro,
                                    colorFondo: context.paleta.colorLavanda,
                                  ),
                                  EtiquetaEstadoAdministracion.desdeCuenta(
                                    activa: usuario.cuentaActiva,
                                    rol: usuario.rol,
                                    aprobacion: usuario.aprobacion,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (usuario.motivoEstadoCuenta != null &&
                        usuario.motivoEstadoCuenta!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        key: Key('motivoEstadoUsuario_${usuario.id}'),
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: context.paleta.colorFondo,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: context.paleta.colorBorde),
                        ),
                        child: Text(
                          context.tr(
                            'Motivo registrado: ${usuario.motivoEstadoCuenta}',
                            'Recorded reason: ${usuario.motivoEstadoCuenta}',
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: context.paleta.colorTextoSecundario,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _controlador.ocupado
                                ? null
                                : () =>
                                      _mostrarDialogoCorreccionUsuario(usuario),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 42),
                            ),
                            child: Text(
                              context.tr('Corregir datos', 'Edit details'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            key: Key('botonEstadoCuenta_${usuario.id}'),
                            onPressed: _controlador.ocupado
                                ? null
                                : () => _confirmarCambioEstadoCuenta(
                                    usuarioId: usuario.id,
                                    nombreCuenta: usuario.nombreCompleto,
                                    correoCuenta: usuario.correo,
                                    activar: !usuario.cuentaActiva,
                                  ),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 42),
                              backgroundColor: usuario.cuentaActiva
                                  ? context.paleta.colorError
                                  : context.paleta.colorSecundario,
                            ),
                            child: Text(
                              usuario.cuentaActiva
                                  ? context.tr('Desactivar', 'Deactivate')
                                  : context.tr('Reactivar', 'Reactivate'),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        key: Key('botonHistorialCuenta_${usuario.id}'),
                        onPressed: _controlador.ocupado
                            ? null
                            : () => _mostrarHistorialEstadoCuenta(
                                usuarioId: usuario.id,
                                nombreCuenta: usuario.nombreCompleto,
                                correoCuenta: usuario.correo,
                              ),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                        ),
                        icon: const Icon(Icons.history_rounded, size: 17),
                        label: Text(
                          context.tr(
                            'Ver historial de estado',
                            'View status history',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _abrirDialogoEditarProfesional(
    ProfesionalAdministracion prof,
  ) async {
    if (_debeCargar && _controlador.especialidades.isEmpty) {
      await _controlador.cargarEspecialidades();
    }
    if (!mounted) return;
    final actualizado = await showDialog<bool>(
      context: context,
      builder: (_) => DialogoEditarProfesional(
        profesional: prof,
        especialidadesDisponibles: _controlador.especialidades,
        controlador: _controlador,
      ),
    );
    if (actualizado == true && mounted) {
      if (_debeCargar) {
        unawaited(_controlador.cargarProfesionales());
      }
      if (widget.servicioNotificaciones.estaDisponible) {
        unawaited(_cargarNotificacionesAdmin());
      }
    }
  }

  Widget _construirPestanaProfesionales() {
    return ContenedorRecargaBloom(
      alRecargar: () async {
        setState(() => _paginaProfesionalesVisible = 0);
        await Future.wait([
          _controlador.cargarProfesionales(),
          _cargarResumenesCalificacionesAdmin(),
        ]);
      },
      child: ListView(
        physics: ContenedorRecargaBloom.fisicaDesplazamiento,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        children: [
          // --- CABECERA RESPONSIVA (WCAG 1.4.10) ---
          Text(
            context.tr('Profesionales', 'Specialists'),
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: context.paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            context.tr(
              'Gestiona aprobación, activación y datos de profesionales.',
              'Manage approval, activation, and specialist profiles.',
            ),
            style: TextStyle(
              fontSize: 13,
              color: context.paleta.colorTextoSecundario,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('buscadorProfesionalesAdmin'),
            decoration: InputDecoration(
              hintText: context.tr(
                'Buscar por nombre, correo, registro...',
                'Search by name, email, or license...',
              ),
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              isDense: true,
            ),
            onSubmitted: (valor) => _filtrarProfesionalesLocal(valor.trim()),
            onChanged: (valor) {
              _filtrarProfesionalesLocal(valor.trim());
            },
          ),
          const SizedBox(height: 12),

          // --- FILTROS DE ESTADO ---
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final filtro in [
                ('todos', context.tr('Todos', 'All')),
                ('pendiente', context.tr('Pendientes', 'Pending')),
                ('aprobado', context.tr('Aprobados', 'Approved')),
                ('rechazado', context.tr('Rechazados', 'Declined')),
                ('deshabilitado', context.tr('Deshabilitados', 'Disabled')),
              ])
                ChoiceChip(
                  key: Key('filtroProfesional_${filtro.$1}'),
                  label: Text(filtro.$2),
                  selected: _controlador.filtroEstadoProfesional == filtro.$1,
                  selectedColor: context.paleta.colorLavanda,
                  onSelected: (_) {
                    setState(() => _paginaProfesionalesVisible = 0);
                    _controlador.cargarProfesionales(estado: filtro.$1);
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),

          // --- CONTADOR Y ESTADO DE CARGA ---
          if (_controlador.estaCargando && _profesionalesFiltrados.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_profesionalesFiltrados.isEmpty)
            _construirEstadoVacio(
              _controlador.profesionales.isEmpty
                  ? context.tr(
                      'No hay profesionales para este filtro.',
                      'No specialists match this filter.',
                    )
                  : context.tr(
                      'No hay profesionales que coincidan con la búsqueda.',
                      'No specialists match your search.',
                    ),
              () => _controlador.cargarProfesionales(),
            )
          else
            _construirListaProfesionales(),
        ],
      ),
    );
  }

  /// Lista filtrada localmente (búsqueda por texto)
  List<ProfesionalAdministracion> get _profesionalesFiltrados {
    final busqueda = _busquedaProfesionalLocal.toLowerCase();
    if (busqueda.isEmpty) return _controlador.profesionales;

    return _controlador.profesionales.where((prof) {
      final nombreCompleto = prof.nombreCompleto.toLowerCase();
      final correo = prof.correo.toLowerCase();
      final registro = (prof.numeroRegistro ?? '').toLowerCase();
      final especialidad = prof.especialidad.toLowerCase();
      return nombreCompleto.contains(busqueda) ||
          correo.contains(busqueda) ||
          registro.contains(busqueda) ||
          especialidad.contains(busqueda);
    }).toList();
  }

  String _busquedaProfesionalLocal = '';

  void _filtrarProfesionalesLocal(String valor) {
    setState(() {
      _busquedaProfesionalLocal = valor;
      _paginaProfesionalesVisible = 0;
    });
  }

  Widget _construirListaProfesionales() {
    final filtrados = _profesionalesFiltrados;
    final totalPaginas = filtrados.isEmpty
        ? 1
        : ((filtrados.length - 1) ~/ _elementosPorPaginaAdmin) + 1;
    final paginaSegura = _paginaProfesionalesVisible.clamp(0, totalPaginas - 1);
    final inicio = paginaSegura * _elementosPorPaginaAdmin;
    final fin = (inicio + _elementosPorPaginaAdmin).clamp(0, filtrados.length);
    final profesionalesPagina = filtrados.isEmpty
        ? const <ProfesionalAdministracion>[]
        : filtrados.sublist(inicio, fin);

    return Column(
      children: [
        // Contador
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.tr(
                    'Mostrando ${filtrados.length} de ${_controlador.profesionales.length} profesionales',
                    'Showing ${filtrados.length} of ${_controlador.profesionales.length} specialists',
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: context.paleta.colorTextoSecundario,
                  ),
                ),
              ),
              if (_busquedaProfesionalLocal.isNotEmpty)
                TextButton.icon(
                  onPressed: () => _filtrarProfesionalesLocal(''),
                  icon: const Icon(Icons.clear_rounded, size: 16),
                  label: Text(context.tr('Limpiar búsqueda', 'Clear search')),
                  style: TextButton.styleFrom(
                    foregroundColor: context.paleta.colorTextoSecundario,
                  ),
                ),
            ],
          ),
        ),

        // Lista paginada cada 5 perfiles con circulos numerados y deslizamiento horizontal
        PaginadorDeslizanteBloom<ProfesionalAdministracion>(
          claveBase: 'paginadorProfesionalesAdmin',
          etiquetaSemantica: context.tr(
            'Lista de profesionales',
            'Specialists list',
          ),
          etiquetaElementosEs: 'Profesionales',
          etiquetaElementosEn: 'Specialists',
          elementosPagina: profesionalesPagina,
          paginaActual: paginaSegura,
          totalElementos: filtrados.length,
          elementosPorPagina: _elementosPorPaginaAdmin,
          estaCargando: _controlador.estaCargando,
          alCambiarPagina: (nuevaPagina) {
            setState(() => _paginaProfesionalesVisible = nuevaPagina);
          },
          constructorElemento: (context, prof, _) => _TarjetaProfesionalAdmin(
            key: Key('tarjetaProfesionalAdmin_${prof.idUsuario}'),
            profesional: prof,
            resumenCalificacion: _calificacionDeProfesional(prof),
            errorCargaCalificaciones: _errorCargaCalificacionesAdmin,
            especialidadesDisponibles: _controlador.especialidades,
            controlador: _controlador,
            servicioAdministracion: widget.servicioAdministracion,
            onAprobar: () => _aprobar(prof.idUsuario),
            onRechazar: () => _rechazar(
              idUsuario: prof.idUsuario,
              nombreCompleto: prof.nombreCompleto,
            ),
            onCambiarEstadoCuenta: () => _confirmarCambioEstadoCuenta(
              usuarioId: prof.idUsuario,
              nombreCuenta: prof.nombreCompleto,
              correoCuenta: prof.correo,
              activar: !prof.cuentaActiva,
            ),
            onEditar: () => _abrirDialogoEditarProfesional(prof),
            onHistorialEstadoCuenta: () => _mostrarHistorialEstadoCuenta(
              usuarioId: prof.idUsuario,
              nombreCuenta: prof.nombreCompleto,
              correoCuenta: prof.correo,
            ),
          ),
        ),
      ],
    );
  }

  Widget _construirPestanaEspecialidades() {
    return ContenedorRecargaBloom(
      alRecargar: _controlador.cargarEspecialidades,
      child: ListView(
        physics: ContenedorRecargaBloom.fisicaDesplazamiento,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('Especialidades', 'Specialties'),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                    Text(
                      context.tr(
                        'Gestiona las especialidades disponibles en la aplicación.',
                        'Manage the clinical specialties available in the app.',
                      ),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: context.paleta.colorTextoSecundario,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                key: const Key('botonNuevaEspecialidad'),
                onPressed: _controlador.ocupado
                    ? null
                    : () => _mostrarDialogoEspecialidad(),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(context.tr('Nueva', 'New')),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_controlador.estaCargando && _controlador.especialidades.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_controlador.especialidades.isEmpty)
            _construirEstadoVacio(
              context.tr(
                'No hay especialidades registradas.',
                'No specialties registered.',
              ),
              () => _controlador.cargarEspecialidades(),
            )
          else
            ..._controlador.especialidades.map(
              (esp) => Container(
                key: Key('tarjetaEspecialidadAdmin_${esp.id}'),
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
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
                        color: context.paleta.colorLavanda,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.menu_book_outlined,
                        color: context.paleta.colorPrincipal,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            esp.nombre,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14.5,
                            ),
                          ),
                          if (esp.descripcion.isNotEmpty)
                            Text(
                              esp.descripcion,
                              style: TextStyle(
                                fontSize: 12,
                                color: context.paleta.colorTextoSecundario,
                              ),
                            ),
                        ],
                      ),
                    ),
                    EtiquetaEstadoAdministracion(
                      texto: esp.activa ? 'Activo' : 'Desactivado',
                      colorTexto: esp.activa
                          ? context.paleta.colorExito
                          : context.paleta.colorError,
                      colorFondo: esp.activa
                          ? context.paleta.colorFondoExito
                          : context.paleta.colorFondoError,
                    ),
                    IconButton(
                      tooltip: context.tr(
                        'Editar especialidad',
                        'Edit specialty',
                      ),
                      onPressed: _controlador.ocupado
                          ? null
                          : () => _mostrarDialogoEspecialidad(esp),
                      icon: const Icon(Icons.edit_outlined, size: 20),
                    ),
                    Switch(
                      key: Key('switchEspecialidad_${esp.id}'),
                      value: esp.activa,
                      onChanged: _controlador.ocupado
                          ? null
                          : (nuevo) => _controlador.cambiarEstadoEspecialidad(
                              idEspecialidad: esp.id,
                              activa: nuevo,
                            ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _exportarUsuariosAdmin() async {
    if (_exportandoArchivo) return;
    final filtrados = _controlador.usuariosFiltradosPorEstado;
    final seleccion =
        await DialogosArchivosAgendaBloom.mostrarSelectorExportacionAdmin(
          context: context,
          titulo: context.tr(
            'Exportar reporte de usuarios',
            'Export users report',
          ),
          subtitulo: context.tr(
            'Incluye conteo de activos, bloqueados, roles y motivos.',
            'Includes active/blocked counts, roles, and reasons.',
          ),
          totalRegistros: filtrados.length,
          prefijoClaveOpcion: 'opcionFormatoUsuariosAdmin',
        );
    if (seleccion == null || !mounted) return;

    setState(() => _exportandoArchivo = true);
    try {
      final enIngles =
          ControladorIdiomaPsicobloom.instancia.value ==
          IdiomaPsicobloom.ingles;
      final filtroEtiqueta =
          '${_controlador.filtroRolUsuario} / ${_controlador.filtroEstadoUsuario}';
      final archivo =
          ServicioExportacionAgendaCitas.generarReporteUsuariosAdministracion(
            formato: seleccion.formato,
            usuarios: filtrados,
            nombreAdministrador: _perfilActual.nombreCompleto,
            filtroAplicado: filtroEtiqueta,
            seudonimizado: seleccion.seudonimizado,
            enIngles: enIngles,
          );

      final guardador =
          widget.guardadorArchivoExportacion ??
          ServicioExportacionAgendaCitas.guardarArchivoEnDispositivo;
      await guardador(
        nombreArchivo: archivo.nombreArchivo,
        bytes: archivo.bytes,
        tipoMime: archivo.formato.tipoMime,
        tituloDialogo: context.tr(
          'Guardar reporte de usuarios',
          'Save users report',
        ),
      );
      if (!mounted) return;
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: context.tr(
          'Reporte generado: ${archivo.nombreArchivo} (${archivo.totalRegistros} usuarios).',
          'Report generated: ${archivo.nombreArchivo} (${archivo.totalRegistros} users).',
        ),
      );
    } catch (_) {
      if (!mounted) return;
      AvisoTemporalBloom.mostrarError(
        context,
        mensaje: context.tr(
          'No se pudo guardar el archivo de usuarios.',
          'Could not save the users report file.',
        ),
      );
    } finally {
      if (mounted) setState(() => _exportandoArchivo = false);
    }
  }

  Future<void> _exportarCitasAdmin() async {
    if (_exportandoArchivo) return;
    final filtradas = _citasFiltradasPorBusqueda;
    final seleccion =
        await DialogosArchivosAgendaBloom.mostrarSelectorExportacionAdmin(
          context: context,
          titulo: context.tr(
            'Exportar reporte de citas',
            'Export appointments report',
          ),
          subtitulo: context.tr(
            'Descarga completa en CSV, Excel o PDF (sin notas clínicas).',
            'Complete download in CSV, Excel, or PDF (no clinical notes).',
          ),
          totalRegistros: filtradas.length,
          prefijoClaveOpcion: 'opcionFormatoCitasAdmin',
        );
    if (seleccion == null || !mounted) return;

    setState(() => _exportandoArchivo = true);
    try {
      final enIngles =
          ControladorIdiomaPsicobloom.instancia.value ==
          IdiomaPsicobloom.ingles;
      final filtroEtiqueta = _construirEtiquetaFiltroCitas(enIngles);
      final archivo =
          ServicioExportacionAgendaCitas.generarReporteCitasAdministracion(
            formato: seleccion.formato,
            citas: filtradas,
            adelantosPorCita: _adelantosCitas,
            nombreAdministrador: _perfilActual.nombreCompleto,
            filtroAplicado: filtroEtiqueta,
            seudonimizado: seleccion.seudonimizado,
            enIngles: enIngles,
          );

      final guardador =
          widget.guardadorArchivoExportacion ??
          ServicioExportacionAgendaCitas.guardarArchivoEnDispositivo;
      await guardador(
        nombreArchivo: archivo.nombreArchivo,
        bytes: archivo.bytes,
        tipoMime: archivo.formato.tipoMime,
        tituloDialogo: context.tr(
          'Guardar reporte de citas',
          'Save appointments report',
        ),
      );
      if (!mounted) return;
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: context.tr(
          'Reporte generado: ${archivo.nombreArchivo} (${archivo.totalRegistros} citas).',
          'Report generated: ${archivo.nombreArchivo} (${archivo.totalRegistros} appointments).',
        ),
      );
    } catch (_) {
      if (!mounted) return;
      AvisoTemporalBloom.mostrarError(
        context,
        mensaje: context.tr(
          'No se pudo guardar el archivo de citas.',
          'Could not save the appointments report file.',
        ),
      );
    } finally {
      if (mounted) setState(() => _exportandoArchivo = false);
    }
  }

  String _construirEtiquetaFiltroCitas(bool enIngles) {
    final partes = <String>[_controlador.filtroEstadoCita];
    if (_controlador.fechaDesdeCita != null) {
      partes.add(
        enIngles
            ? 'from ${_controlador.fechaDesdeCita}'
            : 'desde ${_controlador.fechaDesdeCita}',
      );
    }
    if (_controlador.fechaHastaCita != null) {
      partes.add(
        enIngles
            ? 'to ${_controlador.fechaHastaCita}'
            : 'hasta ${_controlador.fechaHastaCita}',
      );
    }
    return partes.join(' · ');
  }

  List<CitaAdministracion> get _citasFiltradasPorBusqueda {
    final termino = _busquedaCita.trim().toLowerCase();
    if (termino.isEmpty) return _controlador.citas;
    return _controlador.citas
        .where((cita) {
          return cita.pacienteNombre.toLowerCase().contains(termino) ||
              cita.profesionalNombre.toLowerCase().contains(termino) ||
              cita.fecha.toLowerCase().contains(termino);
        })
        .toList(growable: false);
  }

  Future<void> _seleccionarFechaFiltroCita({required bool esDesde}) async {
    final fechaInicialTexto = esDesde
        ? _controlador.fechaDesdeCita
        : _controlador.fechaHastaCita;
    final inicial =
        (fechaInicialTexto != null
            ? DateTime.tryParse(fechaInicialTexto)
            : null) ??
        DateTime.now();

    final elegida = await showDatePicker(
      context: context,
      initialDate: inicial,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime(2030, 12, 31),
    );
    if (elegida == null || !mounted) return;

    final fechaIso =
        '${elegida.year.toString().padLeft(4, '0')}-${elegida.month.toString().padLeft(2, '0')}-${elegida.day.toString().padLeft(2, '0')}';

    setState(() => _paginaCitasVisible = 0);
    await _controlador.cargarTodasCitas(
      fechaDesde: esDesde ? fechaIso : null,
      fechaHasta: esDesde ? null : fechaIso,
    );
  }

  Widget _construirPestanaCitas() {
    final filtradas = _citasFiltradasPorBusqueda;
    final totalPaginas = filtradas.isEmpty
        ? 1
        : ((filtradas.length - 1) ~/ _elementosPorPaginaAdmin) + 1;
    final paginaSegura = _paginaCitasVisible.clamp(0, totalPaginas - 1);
    final inicio = paginaSegura * _elementosPorPaginaAdmin;
    final fin = (inicio + _elementosPorPaginaAdmin).clamp(0, filtradas.length);
    final citasPagina = filtradas.isEmpty
        ? const <CitaAdministracion>[]
        : filtradas.sublist(inicio, fin);
    final tieneRangoFechas =
        _controlador.fechaDesdeCita != null ||
        _controlador.fechaHastaCita != null;

    return ContenedorRecargaBloom(
      alRecargar: () async {
        setState(() => _paginaCitasVisible = 0);
        await _recargarCitasYAdelantosAdmin();
      },
      child: ListView(
        physics: ContenedorRecargaBloom.fisicaDesplazamiento,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('Citas', 'Appointments'),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                    Text(
                      context.tr(
                        'Supervisión operativa (toca una cita para ver su detalle).',
                        'Operational oversight (tap an appointment for details).',
                      ),
                      style: TextStyle(
                        fontSize: 12.2,
                        color: context.paleta.colorTextoSecundario,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                key: const Key('botonExportarCitasCsv'),
                onPressed: (filtradas.isEmpty || _exportandoArchivo)
                    ? null
                    : _exportarCitasAdmin,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.download_outlined, size: 18),
                label: Text(context.tr('Exportar', 'Export')),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('buscadorCitasAdmin'),
            controller: _controladorBusquedaCita,
            onChanged: (valor) {
              setState(() {
                _busquedaCita = valor;
                _paginaCitasVisible = 0;
              });
            },
            decoration: InputDecoration(
              hintText: context.tr(
                'Buscar por paciente, profesional o fecha',
                'Search by patient, specialist, or date',
              ),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _busquedaCita.isNotEmpty
                  ? IconButton(
                      tooltip: context.tr('Limpiar', 'Clear'),
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _controladorBusquedaCita.clear();
                        setState(() {
                          _busquedaCita = '';
                          _paginaCitasVisible = 0;
                        });
                      },
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          // Rango de fechas en barra equilibrada de 2 columnas (44px WCAG 2.5.8)
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('filtroFechaDesdeCitaAdmin'),
                  onPressed: () => _seleccionarFechaFiltroCita(esDesde: true),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    backgroundColor: _controlador.fechaDesdeCita != null
                        ? context.paleta.colorLavanda.withValues(alpha: 0.65)
                        : context.paleta.colorSuperficie,
                    foregroundColor: _controlador.fechaDesdeCita != null
                        ? context.paleta.colorPrincipalOscuro
                        : context.paleta.colorTexto,
                    side: BorderSide(
                      color: _controlador.fechaDesdeCita != null
                          ? context.paleta.colorPrincipal
                          : context.paleta.colorBorde,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: Icon(
                    Icons.date_range_outlined,
                    size: 17,
                    color: context.paleta.colorPrincipal,
                  ),
                  label: Text(
                    _controlador.fechaDesdeCita != null
                        ? _controlador.fechaDesdeCita!
                        : context.tr('Desde', 'From'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('filtroFechaHastaCitaAdmin'),
                  onPressed: () => _seleccionarFechaFiltroCita(esDesde: false),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    backgroundColor: _controlador.fechaHastaCita != null
                        ? context.paleta.colorLavanda.withValues(alpha: 0.65)
                        : context.paleta.colorSuperficie,
                    foregroundColor: _controlador.fechaHastaCita != null
                        ? context.paleta.colorPrincipalOscuro
                        : context.paleta.colorTexto,
                    side: BorderSide(
                      color: _controlador.fechaHastaCita != null
                          ? context.paleta.colorPrincipal
                          : context.paleta.colorBorde,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: Icon(
                    Icons.event_outlined,
                    size: 17,
                    color: context.paleta.colorPrincipal,
                  ),
                  label: Text(
                    _controlador.fechaHastaCita != null
                        ? _controlador.fechaHastaCita!
                        : context.tr('Hasta', 'To'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              if (tieneRangoFechas) ...[
                const SizedBox(width: 6),
                IconButton(
                  key: const Key('botonLimpiarFechasCitaAdmin'),
                  tooltip: context.tr('Limpiar fechas', 'Clear dates'),
                  style: IconButton.styleFrom(
                    backgroundColor: context.paleta.colorSuperficie,
                    side: BorderSide(color: context.paleta.colorBorde),
                    minimumSize: const Size(44, 44),
                  ),
                  onPressed: () {
                    setState(() => _paginaCitasVisible = 0);
                    _controlador.cargarTodasCitas(limpiarFechas: true);
                  },
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: context.paleta.colorTextoSecundario,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          // Barra horizontal limpia de estados en una sola fila (sin chips huerfanos)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final estado in [
                  ('todas', context.tr('Todas', 'All')),
                  ('pendiente', context.tr('Pendiente', 'Pending')),
                  ('confirmada', context.tr('Confirmada', 'Confirmed')),
                  ('finalizada', context.tr('Finalizada', 'Completed')),
                  ('cancelada', context.tr('Cancelada', 'Cancelled')),
                  ('rechazada', context.tr('Rechazada', 'Declined')),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      key: Key('filtroCitaAdmin_${estado.$1}'),
                      label: Text(estado.$2),
                      selected: _controlador.filtroEstadoCita == estado.$1,
                      selectedColor: context.paleta.colorPrincipal,
                      backgroundColor: context.paleta.colorSuperficie,
                      checkmarkColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: BorderSide(
                          color: _controlador.filtroEstadoCita == estado.$1
                              ? context.paleta.colorPrincipal
                              : context.paleta.colorBorde,
                        ),
                      ),
                      labelStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _controlador.filtroEstadoCita == estado.$1
                            ? Colors.white
                            : context.paleta.colorTexto,
                      ),
                      onSelected: (_) {
                        setState(() => _paginaCitasVisible = 0);
                        _controlador.cargarTodasCitas(estado: estado.$1);
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (_controlador.estaCargando && _controlador.citas.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (filtradas.isEmpty)
            _construirEstadoVacio(
              context.tr(
                'No hay citas para el filtro seleccionado.',
                'No appointments match the selected filter.',
              ),
              () {
                setState(() => _paginaCitasVisible = 0);
                _controlador.cargarTodasCitas();
              },
            )
          else
            PaginadorDeslizanteBloom<CitaAdministracion>(
              claveBase: 'paginadorCitasAdmin',
              etiquetaSemantica: context.tr(
                'Listado de citas supervisadas',
                'Supervised appointments list',
              ),
              etiquetaElementosEs: 'Citas',
              etiquetaElementosEn: 'Appointments',
              elementosPagina: citasPagina,
              paginaActual: paginaSegura,
              totalElementos: filtradas.length,
              elementosPorPagina: _elementosPorPaginaAdmin,
              estaCargando: _controlador.estaCargando,
              alCambiarPagina: (nuevaPagina) {
                setState(() => _paginaCitasVisible = nuevaPagina);
              },
              constructorElemento: (context, cita, _) {
                final adelanto = _adelantosCitas[cita.idCita];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: context.paleta.colorSuperficie,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      key: Key('tarjetaCitaAdmin_${cita.idCita}'),
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => HojaDetalleCitaAdmin.mostrar(
                        context,
                        cita: cita,
                        adelanto: adelanto,
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: context.paleta.colorBorde),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${cita.fecha} · ${cita.horaInicio} - ${cita.horaFin}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color:
                                          context.paleta.colorTextoSecundario,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${cita.pacienteNombre} → ${cita.profesionalNombre}',
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.bold,
                                      color: context.paleta.colorTexto,
                                    ),
                                  ),
                                  if (_errorAdelantosAdmin != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        context.tr(
                                          'Adelanto: estado no disponible (desliza para reintentar)',
                                          'Deposit: status unavailable (pull to retry)',
                                        ),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color:
                                              context.paleta.colorAdvertencia,
                                        ),
                                      ),
                                    )
                                  else if (adelanto != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        context.tr(
                                          'Adelanto: ${adelanto.etiquetaEstado}',
                                          'Deposit: ${adelanto.etiquetaEstado}',
                                        ),
                                        key: Key(
                                          'estadoAdelantoAdmin_${cita.idCita}',
                                        ),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: adelanto.revisionDemorada
                                              ? context.paleta.colorAdvertencia
                                              : context
                                                    .paleta
                                                    .colorPrincipalOscuro,
                                        ),
                                      ),
                                    ),
                                  if (cita.motivoRespuesta != null &&
                                      cita.motivoRespuesta!.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: Text(
                                        context.tr(
                                          'Motivo: ${cita.motivoRespuesta}',
                                          'Reason: ${cita.motivoRespuesta}',
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: context
                                              .paleta
                                              .colorTextoSecundario,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                EtiquetaEstadoAdministracion.desdeCita(
                                  cita.estado,
                                ),
                                const SizedBox(height: 6),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: context.paleta.colorTextoSecundario,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _construirEstadoVacio(String mensaje, VoidCallback alReintentar) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        children: [
          Text(
            mensaje,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.paleta.colorTextoSecundario),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: alReintentar,
            child: Text(context.tr('Reintentar', 'Retry')),
          ),
        ],
      ),
    );
  }

  String _formatearFechaCorta(DateTime fecha) {
    final local = fecha.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final h = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$d/$m $h:$min';
  }
}

/// Tarjeta mejorada para mostrar un profesional en la administración
/// con mejor organización visual, indicador de completitud y edición completa.
class _TarjetaProfesionalAdmin extends StatelessWidget {
  final ProfesionalAdministracion profesional;
  final ResumenCalificacionProfesionalDto? resumenCalificacion;
  final bool errorCargaCalificaciones;
  final List<Especialidad> especialidadesDisponibles;
  final ControladorAdministracion controlador;
  final ServicioAdministracion servicioAdministracion;
  final VoidCallback onAprobar;
  final VoidCallback onRechazar;
  final VoidCallback onCambiarEstadoCuenta;
  final VoidCallback onEditar;
  final VoidCallback onHistorialEstadoCuenta;

  const _TarjetaProfesionalAdmin({
    super.key,
    required this.profesional,
    this.resumenCalificacion,
    this.errorCargaCalificaciones = false,
    required this.especialidadesDisponibles,
    required this.controlador,
    required this.servicioAdministracion,
    required this.onAprobar,
    required this.onRechazar,
    required this.onCambiarEstadoCuenta,
    required this.onEditar,
    required this.onHistorialEstadoCuenta,
  });

  @override
  Widget build(BuildContext context) {
    final tieneDatosCompletos =
        profesional.numeroRegistro != null &&
        profesional.numeroRegistro!.isNotEmpty &&
        profesional.descripcion != null &&
        profesional.descripcion!.isNotEmpty &&
        profesional.telefonoContacto != null &&
        profesional.telefonoContacto!.isNotEmpty &&
        profesional.direccionConsultorio != null &&
        profesional.direccionConsultorio!.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
        boxShadow: [
          BoxShadow(
            color: context.paleta.colorPrincipal.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AvatarInicialesOFotoAdmin(
                  nombre: profesional.nombreCompleto,
                  fotoUrl: profesional.fotoUrl,
                  diametro: 48,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profesional.nombreCompleto,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15.5,
                          color: context.paleta.colorTexto,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: context.paleta.colorLavanda,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              profesional.especialidad,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: context.paleta.colorPrincipalOscuro,
                              ),
                            ),
                          ),
                          EtiquetaEstadoAdministracion.desdeCuenta(
                            activa: profesional.cuentaActiva,
                            rol: 'profesional',
                            aprobacion: profesional.aprobacion,
                          ),
                          _IndicadorCompletitud(completo: tieneDatosCompletos),
                        ],
                      ),
                      if (profesional.aprobacion == 'aprobado') ...[
                        const SizedBox(height: 6),
                        ResumenCalificacionProfesional(
                          key: Key(
                            'calificacionAdmin_${profesional.idUsuario}',
                          ),
                          promedio: resumenCalificacion?.promedioCalificacion,
                          cantidad:
                              resumenCalificacion?.cantidadCalificaciones ?? 0,
                          errorCarga: errorCargaCalificaciones,
                          compacto: true,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: context.paleta.colorBorde),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _InfoItem(
                        icono: Icons.email_outlined,
                        etiqueta: context.tr('Correo', 'Email'),
                        valor: profesional.correo,
                      ),
                    ),
                    if (profesional.numeroRegistro != null &&
                        profesional.numeroRegistro!.isNotEmpty)
                      Expanded(
                        child: _InfoItem(
                          icono: Icons.badge_outlined,
                          etiqueta: context.tr('Registro', 'License'),
                          valor: profesional.numeroRegistro!,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _InfoItem(
                        icono: Icons.devices_outlined,
                        etiqueta: context.tr('Modalidad', 'Modality'),
                        valor: TraduccionesPsicobloom.etiquetaModalidad(
                          profesional.modalidad,
                        ),
                      ),
                    ),
                    if (profesional.telefonoContacto != null &&
                        profesional.telefonoContacto!.isNotEmpty)
                      Expanded(
                        child: _InfoItem(
                          icono: Icons.phone_outlined,
                          etiqueta: context.tr('Teléfono', 'Phone'),
                          valor: profesional.telefonoContacto!,
                        ),
                      ),
                  ],
                ),
                if (profesional.direccionConsultorio != null &&
                    profesional.direccionConsultorio!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _InfoItem(
                    icono: Icons.location_on_outlined,
                    etiqueta: context.tr('Consultorio', 'Office'),
                    valor: profesional.direccionConsultorio!,
                    anchoCompleto: true,
                  ),
                ],
                if (profesional.aniosExperiencia != null &&
                    profesional.aniosExperiencia! > 0) ...[
                  const SizedBox(height: 12),
                  _InfoItem(
                    icono: Icons.work_history_outlined,
                    etiqueta: context.tr('Experiencia', 'Experience'),
                    valor: context.tr(
                      '${profesional.aniosExperiencia} años',
                      '${profesional.aniosExperiencia} years',
                    ),
                    anchoCompleto: true,
                  ),
                ],
                if (profesional.descripcion != null &&
                    profesional.descripcion!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: context.paleta.colorFondo,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: context.paleta.colorBorde),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.description_outlined,
                              size: 16,
                              color: context.paleta.colorTextoSecundario,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                context.tr(
                                  'Descripción profesional',
                                  'Professional bio',
                                ),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: context.paleta.colorTextoSecundario,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          profesional.descripcion!,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: context.paleta.colorTexto,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (profesional.motivoEstadoCuenta != null &&
                    profesional.motivoEstadoCuenta!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    key: Key(
                      'motivoEstadoProfesional_${profesional.idUsuario}',
                    ),
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: context.paleta.colorFondo,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: context.paleta.colorBorde),
                    ),
                    child: Text(
                      'Motivo de cuenta: ${profesional.motivoEstadoCuenta}',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.paleta.colorTextoSecundario,
                      ),
                    ),
                  ),
                ],
                if (profesional.motivoRechazo != null &&
                    profesional.motivoRechazo!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: context.paleta.colorFondoError,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: context.paleta.colorError),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.block_outlined,
                              size: 16,
                              color: context.paleta.colorError,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Motivo de rechazo',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: context.paleta.colorError,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          profesional.motivoRechazo!,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: context.paleta.colorError,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          Divider(height: 1, color: context.paleta.colorBorde),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                OutlinedButton.icon(
                  key: Key(
                    'botonEditarProfesionalAdmin_${profesional.idUsuario}',
                  ),
                  onPressed: controlador.ocupado ? null : onEditar,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(context.tr('Editar datos', 'Edit profile')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.paleta.colorPrincipal,
                    side: BorderSide(color: context.paleta.colorPrincipal),
                    minimumSize: const Size(120, 40),
                  ),
                ),
                if (profesional.cuentaActiva &&
                    profesional.aprobacion != 'aprobado')
                  ElevatedButton.icon(
                    key: Key('botonAprobarProf_${profesional.idUsuario}'),
                    onPressed: controlador.ocupado ? null : onAprobar,
                    icon: const Icon(Icons.check_circle_outlined, size: 18),
                    label: Text(context.tr('Aprobar', 'Approve')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.paleta.colorExito,
                      minimumSize: const Size(110, 40),
                    ),
                  ),
                if (profesional.cuentaActiva &&
                    profesional.aprobacion == 'pendiente')
                  OutlinedButton.icon(
                    key: Key('botonRechazarProf_${profesional.idUsuario}'),
                    onPressed: controlador.ocupado ? null : onRechazar,
                    icon: const Icon(Icons.cancel_outlined, size: 18),
                    label: Text(context.tr('Rechazar', 'Decline')),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.paleta.colorError,
                      side: BorderSide(color: context.paleta.colorError),
                      minimumSize: const Size(110, 40),
                    ),
                  ),
                OutlinedButton.icon(
                  key: Key('botonEstadoCuentaProf_${profesional.idUsuario}'),
                  onPressed: controlador.ocupado ? null : onCambiarEstadoCuenta,
                  icon: Icon(
                    profesional.cuentaActiva
                        ? Icons.block_outlined
                        : Icons.check_circle_outlined,
                    size: 18,
                  ),
                  label: Text(
                    profesional.cuentaActiva
                        ? context.tr('Desactivar', 'Deactivate')
                        : context.tr('Reactivar', 'Reactivate'),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: profesional.cuentaActiva
                        ? context.paleta.colorError
                        : context.paleta.colorSecundario,
                    side: BorderSide(
                      color: profesional.cuentaActiva
                          ? context.paleta.colorError
                          : context.paleta.colorSecundario,
                    ),
                    minimumSize: const Size(120, 40),
                  ),
                ),
                TextButton.icon(
                  key: Key('botonHistorialCuentaProf_${profesional.idUsuario}'),
                  onPressed: controlador.ocupado
                      ? null
                      : onHistorialEstadoCuenta,
                  icon: const Icon(Icons.manage_history_rounded, size: 18),
                  label: Text(
                    context.tr('Historial de cuenta', 'Account history'),
                  ),
                ),
                OutlinedButton.icon(
                  key: Key(
                    'botonAuditoriaProfesionalAdmin_${profesional.idUsuario}',
                  ),
                  onPressed: controlador.ocupado
                      ? null
                      : () => DialogoHistorialAuditoria.mostrar(
                          context,
                          profesional: profesional,
                          controlador: controlador,
                        ),
                  icon: const Icon(Icons.history_rounded, size: 18),
                  label: Text(context.tr('Historial de cambios', 'Audit log')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.paleta.colorPrincipal,
                    side: BorderSide(color: context.paleta.colorPrincipal),
                    minimumSize: const Size(110, 40),
                  ),
                ),
                OutlinedButton.icon(
                  key: Key(
                    'botonVistaPreviaProfesionalAdmin_${profesional.idUsuario}',
                  ),
                  onPressed: controlador.ocupado
                      ? null
                      : () => DialogoVistaPreviaPaciente.mostrar(
                          context,
                          profesional: profesional,
                          controlador: controlador,
                          servicio: servicioAdministracion,
                          resumenCalificacion: resumenCalificacion,
                          errorCargaCalificaciones: errorCargaCalificaciones,
                        ),
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: Text(
                    context.tr('Ver como paciente', 'View as patient'),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.paleta.colorSecundario,
                    side: BorderSide(color: context.paleta.colorSecundario),
                    minimumSize: const Size(140, 40),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Indicador visual de completitud del perfil profesional en el panel Admin.
class _IndicadorCompletitud extends StatelessWidget {
  final bool completo;

  const _IndicadorCompletitud({required this.completo});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: completo
          ? context.tr('Perfil completo', 'Complete profile')
          : context.tr(
              'Perfil incompleto: faltan datos (registro, descripción, teléfono o dirección)',
              'Incomplete profile: missing data (license, bio, phone, or office address)',
            ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: completo
              ? context.paleta.colorFondoExito
              : context.paleta.colorFondoAdvertencia,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              completo
                  ? Icons.check_circle_rounded
                  : Icons.warning_amber_rounded,
              size: 14,
              color: completo
                  ? context.paleta.colorExito
                  : context.paleta.colorAdvertencia,
            ),
            const SizedBox(width: 4),
            Text(
              completo
                  ? context.tr('Completo', 'Complete')
                  : context.tr('Incompleto', 'Incomplete'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: completo
                    ? context.paleta.colorExito
                    : context.paleta.colorAdvertencia,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dato estructurado reutilizable (icono + etiqueta + valor) dentro de tarjetas Admin.
class _InfoItem extends StatelessWidget {
  final IconData icono;
  final String etiqueta;
  final String valor;
  final bool anchoCompleto;

  const _InfoItem({
    required this.icono,
    required this.etiqueta,
    required this.valor,
    this.anchoCompleto = false,
  });

  @override
  Widget build(BuildContext context) {
    final contenido = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 15, color: context.paleta.colorTextoSecundario),
            const SizedBox(width: 6),
            Text(
              etiqueta,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: context.paleta.colorTextoSecundario,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          valor,
          maxLines: anchoCompleto ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12.5, color: context.paleta.colorTexto),
        ),
      ],
    );

    if (anchoCompleto) {
      return SizedBox(width: double.infinity, child: contenido);
    }
    return contenido;
  }
}

/// Diálogo con ciclo de vida propio para corregir datos básicos de una cuenta.
class _DialogoCorreccionUsuario extends StatefulWidget {
  const _DialogoCorreccionUsuario({
    required this.usuario,
    required this.controlador,
  });

  final UsuarioAdministracion usuario;
  final ControladorAdministracion controlador;

  @override
  State<_DialogoCorreccionUsuario> createState() =>
      _DialogoCorreccionUsuarioState();
}

class _DialogoCorreccionUsuarioState extends State<_DialogoCorreccionUsuario> {
  late final TextEditingController _ctrlNombre;
  late final TextEditingController _ctrlApellido;
  late final TextEditingController _ctrlRegistro;
  String? _errorLocal;

  @override
  void initState() {
    super.initState();
    _ctrlNombre = TextEditingController(text: widget.usuario.nombre);
    _ctrlApellido = TextEditingController(text: widget.usuario.apellido);
    _ctrlRegistro = TextEditingController();
  }

  @override
  void dispose() {
    _ctrlNombre.dispose();
    _ctrlApellido.dispose();
    _ctrlRegistro.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_ctrlNombre.text.trim().length < 2 ||
        _ctrlApellido.text.trim().length < 2) {
      setState(
        () =>
            _errorLocal = 'Nombre y apellido requieren al menos 2 caracteres.',
      );
      return;
    }
    final ok = await widget.controlador.corregirDatosUsuario(
      usuarioId: widget.usuario.id,
      nombre: _ctrlNombre.text,
      apellido: _ctrlApellido.text,
      numeroRegistro: widget.usuario.rol == 'profesional'
          ? _ctrlRegistro.text
          : null,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => _errorLocal = widget.controlador.mensajeError);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: context.paleta.colorSuperficie,
      title: Text(
        context.tr('Corregir datos de cuenta', 'Edit account details'),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _ctrlNombre,
              decoration: InputDecoration(
                labelText: context.tr('Nombre', 'First name'),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _ctrlApellido,
              decoration: InputDecoration(
                labelText: context.tr('Apellido', 'Last name'),
              ),
            ),
            if (widget.usuario.rol == 'profesional') ...[
              const SizedBox(height: 10),
              TextField(
                controller: _ctrlRegistro,
                decoration: InputDecoration(
                  labelText: context.tr(
                    'Número de registro (opcional)',
                    'License number (optional)',
                  ),
                ),
              ),
            ],
            if (_errorLocal != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorLocal!,
                style: TextStyle(
                  color: context.paleta.colorError,
                  fontSize: 12.5,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.tr('Cancelar', 'Cancel')),
        ),
        ElevatedButton(
          onPressed: _guardar,
          child: Text(context.tr('Guardar', 'Save')),
        ),
      ],
    );
  }
}

/// Diálogo con ciclo de vida propio para crear o editar una especialidad.
class _DialogoEspecialidad extends StatefulWidget {
  const _DialogoEspecialidad({required this.controlador, this.existente});

  final Especialidad? existente;
  final ControladorAdministracion controlador;

  @override
  State<_DialogoEspecialidad> createState() => _DialogoEspecialidadState();
}

class _DialogoEspecialidadState extends State<_DialogoEspecialidad> {
  late final TextEditingController _ctrlNombre;
  late final TextEditingController _ctrlDescripcion;
  String? _errorLocal;

  @override
  void initState() {
    super.initState();
    _ctrlNombre = TextEditingController(text: widget.existente?.nombre ?? '');
    _ctrlDescripcion = TextEditingController(
      text: widget.existente?.descripcion ?? '',
    );
  }

  @override
  void dispose() {
    _ctrlNombre.dispose();
    _ctrlDescripcion.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final limpio = _ctrlNombre.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (limpio.length < 3) {
      setState(
        () => _errorLocal = 'El nombre debe tener al menos 3 caracteres.',
      );
      return;
    }
    final duplicadoLocal = widget.controlador.especialidades.any(
      (e) =>
          e.nombre.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase() ==
              limpio.toLowerCase() &&
          e.id != widget.existente?.id,
    );
    if (duplicadoLocal) {
      setState(
        () => _errorLocal =
            'Ya existe una especialidad registrada con ese nombre.',
      );
      return;
    }
    final ok = await widget.controlador.guardarEspecialidad(
      idEspecialidad: widget.existente?.id,
      nombre: limpio,
      descripcion: _ctrlDescripcion.text,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => _errorLocal = widget.controlador.mensajeError);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: context.paleta.colorSuperficie,
      title: Text(
        widget.existente == null
            ? context.tr('Nueva especialidad', 'New specialty')
            : context.tr('Editar especialidad', 'Edit specialty'),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('campoNombreEspecialidad'),
              controller: _ctrlNombre,
              decoration: InputDecoration(
                labelText: context.tr(
                  'Nombre de la especialidad',
                  'Specialty name',
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('campoDescripcionEspecialidad'),
              controller: _ctrlDescripcion,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: context.tr(
                  'Descripción (opcional)',
                  'Description (optional)',
                ),
              ),
            ),
            if (_errorLocal != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorLocal!,
                style: TextStyle(
                  color: context.paleta.colorError,
                  fontSize: 12.5,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.tr('Cancelar', 'Cancel')),
        ),
        ElevatedButton(
          key: const Key('botonGuardarEspecialidad'),
          onPressed: _guardar,
          child: Text(context.tr('Guardar', 'Save')),
        ),
      ],
    );
  }
}
