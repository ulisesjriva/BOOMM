import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/adelanto_cita.dart';
import 'package:boom/modelos/especialidad.dart';
import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/controladores/controlador_administracion.dart';
import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';
import 'package:boom/modulos/administrador/vistas/componentes_administracion.dart';
import 'package:boom/modulos/administrador/vistas/dialogo_editar_profesional.dart';
import 'package:boom/modulos/administrador/vistas/dialogo_historial_auditoria.dart';
import 'package:boom/modulos/administrador/vistas/hoja_detalle_cuenta_admin.dart';
import 'package:boom/modulos/administrador/vistas/panel_menu_desplegable_administrador.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_mantenimiento_administracion.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_reportes_soporte_admin.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_opciones_acceso.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/componentes/hoja_notificaciones_sistema.dart';
import 'package:boom/nucleo/componentes/notificacion_flotante_bloom.dart';
import 'package:boom/nucleo/componentes/tarjeta_preferencias_notificaciones.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_exportacion_agenda_citas.dart';
import 'package:boom/nucleo/servicios/servicio_soporte_reportes.dart';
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
  final ServicioSoporteReportes servicioSoporte;
  final GuardadorArchivoExportacion guardadorArchivo;
  final DestinoNotificacionPush? destinoNotificacionInicial;

  const PantallaInicioAdministrador({
    super.key,
    required this.perfilInicial,
    this.servicioSesion = const ServicioSesion(),
    this.servicioAdministracion = const ServicioAdministracion(),
    this.servicioAdelantos = const ServicioAdelantosCitas(),
    this.pestanaInicial = 0,
    this.servicioNotificaciones = const ServicioNotificacionesSistema(),
    this.servicioSoporte = const ServicioSoporteReportes(),
    this.guardadorArchivo =
        ServicioExportacionAgendaCitas.guardarArchivoEnDispositivo,
    this.destinoNotificacionInicial,
  });

  @override
  State<PantallaInicioAdministrador> createState() =>
      _PantallaInicioAdministradorState();
}

class _PantallaInicioAdministradorState
    extends State<PantallaInicioAdministrador> {
  final GlobalKey<ScaffoldState> _claveScaffold = GlobalKey<ScaffoldState>();
  late final ControladorAdministracion _controlador;
  final TextEditingController _controladorBusquedaUsuario =
      TextEditingController();

  int _indicePestana = 0;
  bool _estaCerrandoSesion = false;
  Map<String, ResumenAdelantoCita> _adelantosCitas = const {};
  String? _errorAdelantosAdmin;
  String? _ultimoMensajeExitoMostrado;
  List<NotificacionSistema> _notificacionesServidor =
      const <NotificacionSistema>[];
  final Set<String> _idsAvisosLocalesLeidos = <String>{};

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
      _controlador.cargarCitas(reiniciar: true),
      _cargarResumenAdelantosAdmin(),
    ]);
  }

  bool get _esAdministrador => widget.perfilInicial.rol == 'administrador';

  bool get _debeCargar =>
      ConfiguracionSupabase.estaConfigurado ||
      widget.servicioAdministracion.ejecutorRpc != null ||
      widget.servicioAdministracion.runtimeType != ServicioAdministracion;

  @override
  void initState() {
    super.initState();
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
    if (_esAdministrador && widget.servicioSoporte.estaDisponible) {
      unawaited(
        ServicioSoporteReportes.refrescarPendientesAdmin(
          widget.servicioSoporte,
        ),
      );
    }
    if (_esAdministrador &&
        widget.destinoNotificacionInicial?.esDestinoSoporteAdmin == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          _abrirReportesSoporteAdmin(
            idReporteInicial: widget.destinoNotificacionInicial!.idReporte,
          ),
        );
      });
    }
  }

  Future<void> _inicializarInicioConPestanaInicial() async {
    await _inicializarInicio();
    if (mounted && _indicePestana != 0) {
      await _cargarDatosPestana(_indicePestana);
    }
  }

  Future<void> _cargarDatosPestana(int indice) async {
    switch (indice) {
      case 1:
        await _controlador.cargarUsuarios(reiniciar: true);
        break;
      case 2:
        await _controlador.cargarProfesionales();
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
    _controlador.removeListener(_actualizarVista);
    _controlador.dispose();
    super.dispose();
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
          unawaited(_controlador.cargarUsuarios(reiniciar: true));
        }
        break;
      case 2:
        if (_controlador.profesionales.isEmpty) {
          unawaited(_controlador.cargarProfesionales());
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
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PantallaMantenimientoAdministracion(
          servicioNotificaciones: widget.servicioNotificaciones,
          alAbrirEspecialidades: () => _cambiarPestana(3),
          alAbrirProfesionalesDeshabilitados: () {
            setState(() => _indicePestana = 2);
            unawaited(
              _controlador.cargarProfesionales(estado: 'deshabilitado'),
            );
          },
          alAbrirUsuariosParaCorreccion: () => _cambiarPestana(1),
          alAbrirReportesSoporte: () => unawaited(_abrirReportesSoporteAdmin()),
        ),
      ),
    );
  }

  Future<void> _abrirReportesSoporteAdmin({String? idReporteInicial}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PantallaReportesSoporteAdmin(
          servicio: widget.servicioSoporte,
          idReporteInicial: idReporteInicial,
        ),
      ),
    );
    if (mounted && widget.servicioSoporte.estaDisponible) {
      unawaited(
        ServicioSoporteReportes.refrescarPendientesAdmin(
          widget.servicioSoporte,
        ),
      );
    }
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

  Future<void> _abrirCentroNotificacionesAdmin({
    BuildContext? contextoAncla,
  }) async {
    NotificacionFlotanteBloom.cerrarActual(context);
    final avisosLocales = _construirAvisosOperativosAdmin();
    await HojaNotificacionesSistema.mostrarPopover(
      context,
      contextoAncla: contextoAncla,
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
    );
    if (mounted && widget.servicioNotificaciones.estaDisponible) {
      unawaited(_cargarNotificacionesAdmin());
    }
  }

  void _mostrarCuentaAdministrador() {
    final perfil = widget.perfilInicial;
    showDialog<void>(
      context: context,
      builder: (contextoDialogo) {
        final paleta = contextoDialogo.paleta;
        return AlertDialog(
          key: const Key('dialogoCuentaAdministrador'),
          backgroundColor: paleta.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Row(
            children: [
              AvatarInicialesOFotoAdmin(
                nombre: perfil.nombreCompleto,
                diametro: 44,
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Cuenta del administrador',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                perfil.nombreCompleto,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: paleta.colorTexto,
                ),
              ),
              if (perfil.correo.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  perfil.correo,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: paleta.colorTextoSecundario,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  EtiquetaEstadoAdministracion(
                    texto: 'Administrador',
                    colorTexto: paleta.colorPrincipalOscuro,
                    colorFondo: paleta.colorLavanda,
                  ),
                  EtiquetaEstadoAdministracion.desdeCuenta(
                    activa: perfil.cuentaActiva,
                    rol: perfil.rol,
                    aprobacion: perfil.aprobacion,
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton.icon(
              key: const Key('botonCambiarClaveAdmin'),
              onPressed: () {
                Navigator.of(contextoDialogo).pop();
                unawaited(PantallaCambiarClave.abrir(context));
              },
              icon: const Icon(Icons.lock_reset_rounded, size: 18),
              label: const Text('Cambiar contraseña'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(contextoDialogo).pop(),
              child: const Text('Cerrar'),
            ),
          ],
        );
      },
    );
  }

  void _mostrarPreferenciasNotificacionesAdmin() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (contextoHoja) {
        final paleta = contextoHoja.paleta;
        return Container(
          key: const Key('hojaPreferenciasNotificacionesAdmin'),
          decoration: BoxDecoration(
            color: paleta.colorSuperficie,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: paleta.colorBorde,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Preferencias de notificaciones',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cerrar',
                        onPressed: () => Navigator.of(contextoHoja).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TarjetaPreferenciasNotificaciones(
                    key: const Key(
                      'tarjetaPreferenciasNotificacionesMenuAdmin',
                    ),
                    rol: 'administrador',
                    servicio: widget.servicioNotificaciones,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _navegarDesdeNotificacionAdmin(NotificacionSistema item) {
    if (item.destino.esDestinoSoporteAdmin) {
      unawaited(
        _abrirReportesSoporteAdmin(idReporteInicial: item.destino.idReporte),
      );
      return;
    }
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

  Future<void> _confirmarYAprobarProfesional({
    required String idUsuario,
    required String nombreCompleto,
  }) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        backgroundColor: context.paleta.colorSuperficie,
        title: const Text('Confirmar aprobación'),
        content: Text(
          '¿Deseas aprobar la solicitud profesional de $nombreCompleto?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contextoDialogo, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            key: const Key('botonConfirmarAprobacionProfAdmin'),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.paleta.colorExito,
            ),
            onPressed: () => Navigator.pop(contextoDialogo, true),
            child: const Text('Confirmar aprobación'),
          ),
        ],
      ),
    );

    if (confirmado != true || !mounted) return;
    await _aprobar(idUsuario);
  }

  void _abrirDetalleUsuario(UsuarioAdministracion usuario) {
    unawaited(
      HojaDetalleUsuarioAdmin.mostrar(
        context,
        usuario: usuario,
        controlador: _controlador,
        onCorregirDatos: (item) =>
            unawaited(_mostrarDialogoCorreccionUsuario(item)),
        onCambiarEstadoCuenta: (item) => unawaited(
          _confirmarCambioEstadoCuenta(
            usuarioId: item.id,
            nombreCuenta: item.nombreCompleto,
            correoCuenta: item.correo,
            activar: !item.cuentaActiva,
          ),
        ),
        onVerHistorialEstado: (item) => unawaited(
          _mostrarHistorialEstadoCuenta(
            usuarioId: item.id,
            nombreCuenta: item.nombreCompleto,
            correoCuenta: item.correo,
          ),
        ),
        onAprobarProfesional: (item) => unawaited(
          _confirmarYAprobarProfesional(
            idUsuario: item.id,
            nombreCompleto: item.nombreCompleto,
          ),
        ),
        onRechazarProfesional: (item) => unawaited(
          _rechazar(idUsuario: item.id, nombreCompleto: item.nombreCompleto),
        ),
      ),
    );
  }

  void _abrirDetalleProfesional(ProfesionalAdministracion prof) {
    unawaited(
      HojaDetalleProfesionalAdmin.mostrar(
        context,
        profesional: prof,
        controlador: _controlador,
        servicioAdministracion: widget.servicioAdministracion,
        onAprobar: (item) => unawaited(
          _confirmarYAprobarProfesional(
            idUsuario: item.idUsuario,
            nombreCompleto: item.nombreCompleto,
          ),
        ),
        onRechazar: (item) => unawaited(
          _rechazar(
            idUsuario: item.idUsuario,
            nombreCompleto: item.nombreCompleto,
          ),
        ),
        onCambiarEstadoCuenta: (item) => unawaited(
          _confirmarCambioEstadoCuenta(
            usuarioId: item.idUsuario,
            nombreCuenta: item.nombreCompleto,
            correoCuenta: item.correo,
            activar: !item.cuentaActiva,
          ),
        ),
        onEditar: (item) => unawaited(_abrirDialogoEditarProfesional(item)),
        onHistorialEstadoCuenta: (item) => unawaited(
          _mostrarHistorialEstadoCuenta(
            usuarioId: item.idUsuario,
            nombreCuenta: item.nombreCompleto,
            correoCuenta: item.correo,
          ),
        ),
      ),
    );
  }

  /// Pide el CSV al servidor, lo convierte en un archivo `.csv` real (UTF-8 con
  /// BOM) y abre el guardado/compartido nativo. Si falla, ofrece el respaldo.
  Future<void> _exportarProfesionalesCsv() async {
    final estado = _controlador.filtroEstadoProfesional;
    final csv = await _controlador.exportarProfesionalesCsv(estado: estado);
    if (!mounted) return;
    if (csv == null) {
      NotificacionFlotanteBloom.mostrar(
        context,
        mensaje:
            _controlador.mensajeError ??
            'No se pudo exportar el CSV de profesionales.',
        tipo: TipoNotificacionFlotante.error,
      );
      return;
    }
    final archivo = ServicioAdministracion.construirArchivoProfesionalesCsv(
      csv: csv,
      estado: estado,
    );
    await _guardarArchivoProfesionalesCsv(archivo, csv);
  }

  Future<void> _guardarArchivoProfesionalesCsv(
    ArchivoCsvProfesionales archivo,
    String csv,
  ) async {
    try {
      final destino = await widget.guardadorArchivo(
        nombreArchivo: archivo.nombreArchivo,
        bytes: archivo.bytes,
        tipoMime: 'text/csv',
        tituloDialogo: 'Guardar CSV de profesionales',
      );
      if (!mounted) return;
      // Si el usuario cancela el guardado no se muestra ningún aviso.
      if (destino == null) return;
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: 'Archivo ${archivo.nombreArchivo} generado correctamente.',
        clave: const Key('avisoCsvProfesionalesGenerado'),
      );
    } catch (_) {
      if (!mounted) return;
      await _mostrarRespaldoCsvProfesionales(archivo, csv);
    }
  }

  Future<void> _mostrarRespaldoCsvProfesionales(
    ArchivoCsvProfesionales archivo,
    String csv,
  ) async {
    final accion = await showDialog<String>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        key: const Key('dialogoCsvProfesionalesAdmin'),
        backgroundColor: context.paleta.colorSuperficie,
        title: const Text('Exportación CSV de profesionales'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'No se pudo abrir el guardado del archivo ${archivo.nombreArchivo}. '
                'Puedes reintentar o copiar el texto.',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: context.paleta.colorFondo,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: context.paleta.colorBorde),
                ),
                child: SelectableText(
                  csv,
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const Key('botonCopiarTextoCsvProfesionales'),
            onPressed: () => Navigator.pop(contextoDialogo, 'copiar'),
            child: const Text('Copiar texto'),
          ),
          ElevatedButton(
            key: const Key('botonGuardarCompartirCsvProfesionales'),
            onPressed: () => Navigator.pop(contextoDialogo, 'guardar'),
            child: const Text('Guardar / Compartir archivo'),
          ),
          TextButton(
            key: const Key('botonCerrarCsvProfesionales'),
            onPressed: () => Navigator.pop(contextoDialogo, 'cerrar'),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (accion == 'copiar') {
      await Clipboard.setData(ClipboardData(text: csv)).catchError((_) {});
      if (!mounted) return;
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: 'Texto CSV copiado al portapapeles.',
        clave: const Key('avisoCsvProfesionalesCopiado'),
      );
    } else if (accion == 'guardar') {
      await _guardarArchivoProfesionalesCsv(archivo, csv);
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
          title: const Text('Rechazar solicitud'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Profesional: $nombreCompleto',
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
                    labelText: 'Motivo de rechazo (mínimo 5 caracteres)',
                    errorText: errorValidacionMotivo,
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
              onPressed: () {
                final texto = textoMotivo.trim();
                if (texto.length < 5) {
                  actualizarEstadoDialogo(() {
                    errorValidacionMotivo =
                        'Indica un motivo de rechazo de al menos 5 caracteres.';
                  });
                  return;
                }
                Navigator.pop(contextoDialogo, texto);
              },
              child: const Text('Confirmar rechazo'),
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
      key: _claveScaffold,
      backgroundColor: context.paleta.colorFondo,
      drawer: PanelMenuDesplegableAdministrador(
        perfil: widget.perfilInicial,
        totalProfesionalesPendientes:
            _controlador.resumen?.profesionalesPendientes ??
            _controlador.pendientes.length,
        totalCitasPendientes: _controlador.resumen?.citasPendientes ?? 0,
        notificacionesNoLeidas: _totalNotificacionesNoLeidasAdmin,
        estaCerrandoSesion: _estaCerrandoSesion,
        alAbrirPerfilCuenta: _mostrarCuentaAdministrador,
        alAbrirApariencia: _abrirAparienciaAdmin,
        alAbrirIdioma: _abrirIdiomaAdmin,
        alCambiarContrasena: () =>
            unawaited(PantallaCambiarClave.abrir(context)),
        alAbrirReportesSoporte: () => unawaited(_abrirReportesSoporteAdmin()),
        alAbrirSolicitudesProfesionales: () {
          setState(() => _indicePestana = 2);
          unawaited(_controlador.cargarProfesionales(estado: 'pendiente'));
        },
        alAbrirEspecialidades: () => _cambiarPestana(3),
        alAbrirGestionEstados: () =>
            PantallaMantenimientoAdministracion.mostrarGestionEstados(context),
        alAbrirRegistrosPrueba: () =>
            PantallaMantenimientoAdministracion.mostrarRegistrosDePrueba(
              context,
            ),
        alAbrirProfesionalesDeshabilitados: () {
          setState(() => _indicePestana = 2);
          unawaited(_controlador.cargarProfesionales(estado: 'deshabilitado'));
        },
        alAbrirCorreccionesInformacion: () => _cambiarPestana(1),
        alAbrirNotificaciones: () =>
            unawaited(_abrirCentroNotificacionesAdmin()),
        alAbrirPreferenciasNotificaciones:
            _mostrarPreferenciasNotificacionesAdmin,
        alAbrirMantenimiento: _abrirMantenimiento,
        alAbrirApoyoCrisis: _abrirApoyoCrisisAdmin,
        alAbrirAjustes: _abrirAjustesAdmin,
        alCerrarSesion: () => unawaited(_cerrarSesion()),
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
            label: context.tr('Profes.', 'Profs.'),
          ),
          NavigationDestination(
            key: const Key('navAdmin_especialidades'),
            icon: const Icon(Icons.menu_book_outlined),
            selectedIcon: const Icon(Icons.menu_book_rounded),
            label: context.tr('Especial.', 'Spec.'),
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
          perfil: widget.perfilInicial,
          servicioNotificaciones: widget.servicioNotificaciones,
          mostrarZonaCuenta: false,
        ),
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
              onPressed: () => _claveScaffold.currentState?.openDrawer(),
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
              'assets/imagenes/icono_psicobloom.png',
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
                Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      context.tr(
                        'Administración PsicoBloom',
                        'PsicoBloom Administration',
                      ),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorPrincipalOscuro,
                      ),
                    ),
                  ),
                ),
                Text(
                  widget.perfilInicial.nombreCompleto,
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
          ValueListenableBuilder<int>(
            valueListenable: ServicioSoporteReportes.contadorPendientesAdmin,
            builder: (context, pendientes, _) => IconButton(
              key: const Key('botonReportesSoporteAdmin'),
              tooltip: context.tr('Reportes y soporte', 'Reports & support'),
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              onPressed: () => unawaited(_abrirReportesSoporteAdmin()),
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(Icons.support_agent_rounded),
                  if (pendientes > 0)
                    Positioned(
                      right: -5,
                      top: -4,
                      child: Container(
                        key: const Key('badgeReportesPendientesAdmin'),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: context.paleta.colorPrincipal,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white, width: 1.2),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          pendientes > 9 ? '9+' : '$pendientes',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            height: 1.0,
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

  Widget _construirBotonNotificacionesAdmin() {
    final noLeidas = _totalNotificacionesNoLeidasAdmin;
    final etiquetaAccesible = noLeidas == 0
        ? 'Notificaciones, sin avisos pendientes'
        : noLeidas == 1
        ? 'Notificaciones, 1 aviso pendiente'
        : 'Notificaciones, $noLeidas avisos pendientes';

    return Builder(
      builder: (contextoCampana) => Semantics(
        button: true,
        label: etiquetaAccesible,
        child: IconButton(
          key: const Key('botonNotificacionesAdmin'),
          tooltip: 'Notificaciones',
          onPressed: () => unawaited(
            _abrirCentroNotificacionesAdmin(contextoAncla: contextoCampana),
          ),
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

    return ContenedorRecargaBloom(
      alRecargar: _inicializarInicio,
      child: ListView(
        physics: ContenedorRecargaBloom.fisicaDesplazamiento,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        children: [
          Text(
            'Panel de administración',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: context.paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Resumen general del sistema',
            style: TextStyle(
              fontSize: 13.5,
              color: context.paleta.colorTextoSecundario,
            ),
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<int>(
            valueListenable: ServicioSoporteReportes.contadorPendientesAdmin,
            builder: (context, pendientes, _) => Material(
              color: context.paleta.colorLavanda.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                key: const Key('tarjetaReportesSoporteAdmin'),
                borderRadius: BorderRadius.circular(14),
                onTap: () => unawaited(_abrirReportesSoporteAdmin()),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: context.paleta.colorPrincipal.withValues(
                        alpha: 0.25,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.support_agent_rounded,
                        color: context.paleta.colorPrincipal,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          pendientes > 0
                              ? 'Reportes y soporte ($pendientes pendientes)'
                              : 'Reportes y soporte',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: context.paleta.colorTexto,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: context.paleta.colorPrincipalOscuro,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (resumen != null) ...[
            Column(
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: TarjetaKpiAdministracion(
                          icono: Icons.people_outline_rounded,
                          colorIcono: context.paleta.colorPrincipal,
                          colorFondoIcono: context.paleta.colorLavanda,
                          etiqueta: 'Usuarios registrados',
                          valor: resumen.usuariosRegistrados,
                          alTocar: () => _cambiarPestana(1),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TarjetaKpiAdministracion(
                          icono: Icons.verified_user_outlined,
                          colorIcono: context.paleta.colorSecundario,
                          colorFondoIcono: context.paleta.colorMenta,
                          etiqueta: 'Profesionales activos',
                          valor: resumen.profesionalesActivosAprobados,
                          alTocar: () => _cambiarPestana(2),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: TarjetaKpiAdministracion(
                          icono: Icons.pending_actions_outlined,
                          colorIcono: context.paleta.colorAdvertencia,
                          colorFondoIcono: context.paleta.colorFondoAdvertencia,
                          etiqueta: 'Prof. pendientes',
                          valor: resumen.profesionalesPendientes,
                          alTocar: () => _cambiarPestana(2),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TarjetaKpiAdministracion(
                          icono: Icons.flag_outlined,
                          colorIcono: context.paleta.colorPrincipalOscuro,
                          colorFondoIcono: context.paleta.colorLavanda,
                          etiqueta: 'Solicitudes de cita',
                          valor: resumen.citasPendientes,
                          alTocar: () => _cambiarPestana(4),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: TarjetaKpiAdministracion(
                          icono: Icons.check_rounded,
                          colorIcono: context.paleta.colorExito,
                          colorFondoIcono: context.paleta.colorFondoExito,
                          etiqueta: 'Citas confirmadas',
                          valor: resumen.citasConfirmadas,
                          alTocar: () => _cambiarPestana(4),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TarjetaKpiAdministracion(
                          icono: Icons.close_rounded,
                          colorIcono: context.paleta.colorError,
                          colorFondoIcono: context.paleta.colorFondoError,
                          etiqueta: 'Citas canceladas',
                          valor: resumen.citasCanceladas,
                          alTocar: () => _cambiarPestana(4),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            GraficoDonutCitas(resumen: resumen),
            const SizedBox(height: 16),
            Text(
              'Actividad reciente',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: context.paleta.colorTexto,
              ),
            ),
            const SizedBox(height: 10),
            if (resumen.actividadReciente.isEmpty)
              Text(
                'Sin actividad reciente registrada.',
                style: TextStyle(color: context.paleta.colorTextoSecundario),
              )
            else
              ...resumen.actividadReciente.map(
                (evento) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  color: context.paleta.colorSuperficie,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: context.paleta.colorBorde),
                  ),
                  child: ListTile(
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
                      evento.titulo,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      evento.detalle,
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
              ),
          ],
          if (_controlador.pendientes.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Profesionales pendientes de revisión',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: context.paleta.colorTexto,
              ),
            ),
            const SizedBox(height: 10),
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.paleta.colorTextoSecundario,
                      ),
                    ),
                    if (solicitud.especialidad != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Especialidad: ${solicitud.especialidad}',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                    if (solicitud.numeroRegistro != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Registro profesional: ${solicitud.numeroRegistro}',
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
                              minimumSize: const Size(0, 42),
                            ),
                            child: const Text('Rechazar'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _controlador.ocupado
                                ? null
                                : () => _aprobar(solicitud.idUsuario),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 42),
                            ),
                            child: const Text('Aprobar'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ] else if (!_controlador.estaCargando) ...[
            const SizedBox(height: 12),
            Text(
              'No hay solicitudes profesionales pendientes de revisión en este momento.',
              style: TextStyle(color: context.paleta.colorTextoSecundario),
            ),
            if (resumen == null) ...[
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _inicializarInicio,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Reintentar'),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _construirPestanaUsuarios() {
    return ContenedorRecargaBloom(
      alRecargar: () => _controlador.cargarUsuarios(reiniciar: true),
      child: ListView(
        physics: ContenedorRecargaBloom.fisicaDesplazamiento,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        children: [
          Text(
            'Gestión de usuarios',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: context.paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('buscadorUsuariosAdmin'),
            controller: _controladorBusquedaUsuario,
            onSubmitted: (valor) =>
                _controlador.cargarUsuarios(busqueda: valor, reiniciar: true),
            decoration: InputDecoration(
              hintText: 'Buscar por nombre o correo',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_forward_rounded),
                tooltip: 'Buscar',
                onPressed: () => _controlador.cargarUsuarios(
                  busqueda: _controladorBusquedaUsuario.text,
                  reiniciar: true,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final opcion in const [
                ('todos', 'Todos'),
                ('paciente', 'Pacientes'),
                ('profesional', 'Profesionales'),
              ])
                ChoiceChip(
                  key: Key('filtroRolUsuario_${opcion.$1}'),
                  label: Text(opcion.$2),
                  selected: _controlador.filtroRolUsuario == opcion.$1,
                  selectedColor: context.paleta.colorLavanda,
                  onSelected: (_) => _controlador.cargarUsuarios(
                    rol: opcion.$1,
                    reiniciar: true,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${_controlador.totalUsuarios} usuarios registrados',
            style: TextStyle(
              fontSize: 12.5,
              color: context.paleta.colorTextoSecundario,
            ),
          ),
          const SizedBox(height: 10),
          if (_controlador.estaCargando && _controlador.usuarios.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_controlador.usuarios.isEmpty)
            _construirEstadoVacio(
              'No hay usuarios para el filtro actual.',
              () => _controlador.cargarUsuarios(reiniciar: true),
            )
          else
            ..._controlador.usuarios.map(
              (usuario) => Container(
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AvatarInicialesOFotoAdmin(
                          nombre: usuario.nombreCompleto,
                          fotoUrl: usuario.fotoUrl,
                          diametro: 46,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                usuario.nombreCompleto,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14.5,
                                  color: context.paleta.colorTexto,
                                ),
                              ),
                              if (usuario.correo.trim().isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  usuario.correo,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.paleta.colorTextoSecundario,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 6),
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
                        usuario.motivoEstadoCuenta!.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        key: Key('motivoEstadoTarjetaUsuario_${usuario.id}'),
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
                          'Motivo registrado: ${usuario.motivoEstadoCuenta!.trim()}',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.paleta.colorTextoSecundario,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ElevatedButton(
                          key: Key('botonVerDetalleUsuarioAdmin_${usuario.id}'),
                          onPressed: () => _abrirDetalleUsuario(usuario),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          child: const Text('Ver detalle'),
                        ),
                        OutlinedButton(
                          key: Key('botonCorregirUsuarioTarjeta_${usuario.id}'),
                          onPressed: _controlador.ocupado
                              ? null
                              : () => _mostrarDialogoCorreccionUsuario(usuario),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          child: const Text('Corregir datos'),
                        ),
                        OutlinedButton(
                          key: Key('botonEstadoCuentaTarjeta_${usuario.id}'),
                          onPressed: _controlador.ocupado
                              ? null
                              : () => _confirmarCambioEstadoCuenta(
                                  usuarioId: usuario.id,
                                  nombreCuenta: usuario.nombreCompleto,
                                  correoCuenta: usuario.correo,
                                  activar: !usuario.cuentaActiva,
                                ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            foregroundColor: usuario.cuentaActiva
                                ? context.paleta.colorError
                                : context.paleta.colorSecundario,
                            side: BorderSide(
                              color: usuario.cuentaActiva
                                  ? context.paleta.colorError
                                  : context.paleta.colorSecundario,
                            ),
                          ),
                          child: Text(
                            usuario.cuentaActiva ? 'Desactivar' : 'Reactivar',
                          ),
                        ),
                        TextButton.icon(
                          key: Key('botonHistorialCuentaTarjeta_${usuario.id}'),
                          onPressed: _controlador.ocupado
                              ? null
                              : () => _mostrarHistorialEstadoCuenta(
                                  usuarioId: usuario.id,
                                  nombreCuenta: usuario.nombreCompleto,
                                  correoCuenta: usuario.correo,
                                ),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          icon: const Icon(Icons.history_rounded, size: 17),
                          label: const Text('Historial'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          if (_controlador.hayMasUsuarios) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _controlador.estaCargando
                  ? null
                  : () => _controlador.cargarUsuarios(reiniciar: false),
              child: const Text('Cargar más usuarios'),
            ),
          ],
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
      alRecargar: () => _controlador.cargarProfesionales(),
      child: ListView(
        physics: ContenedorRecargaBloom.fisicaDesplazamiento,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        children: [
          // --- CABECERA CON TÍTULO, EXPORTACIÓN Y BUSCADOR ---
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Profesionales',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: context.paleta.colorTexto,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Gestiona aprobación, activación y datos de profesionales.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: context.paleta.colorTextoSecundario,
                    ),
                  ),
                ],
              ),
              OutlinedButton.icon(
                key: const Key('botonExportarProfesionalesCsv'),
                onPressed: _controlador.ocupado
                    ? null
                    : _exportarProfesionalesCsv,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.download_outlined, size: 18),
                label: const Text('Exportar CSV'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('buscadorProfesionalesAdmin'),
            decoration: InputDecoration(
              hintText: 'Buscar por nombre, correo, registro o especialidad...',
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
            onChanged: _filtrarProfesionalesLocal,
          ),
          const SizedBox(height: 12),

          // --- FILTROS DE ESTADO ---
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final filtro in const [
                ('todos', 'Todos'),
                ('pendiente', 'Pendientes'),
                ('aprobado', 'Aprobados'),
                ('rechazado', 'Rechazados'),
                ('deshabilitado', 'Deshabilitados'),
              ])
                ChoiceChip(
                  key: Key('filtroProfesional_${filtro.$1}'),
                  label: Text(filtro.$2),
                  selected: _controlador.filtroEstadoProfesional == filtro.$1,
                  selectedColor: context.paleta.colorLavanda,
                  onSelected: (_) =>
                      _controlador.cargarProfesionales(estado: filtro.$1),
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
                  ? 'No hay profesionales para este filtro.'
                  : 'No hay profesionales que coincidan con la búsqueda.',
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
    setState(() => _busquedaProfesionalLocal = valor);
  }

  Widget _construirListaProfesionales() {
    return Column(
      children: [
        // Contador
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Mostrando ${_profesionalesFiltrados.length} de ${_controlador.profesionales.length} profesionales',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: context.paleta.colorTextoSecundario,
                  ),
                ),
                if (_busquedaProfesionalLocal.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => _filtrarProfesionalesLocal(''),
                    icon: const Icon(Icons.clear_rounded, size: 16),
                    label: const Text('Limpiar búsqueda'),
                    style: TextButton.styleFrom(
                      foregroundColor: context.paleta.colorTextoSecundario,
                    ),
                  ),
              ],
            ),
          ),
        ),

        // Lista de tarjetas completas con accesos directos frecuentes y Ver detalle
        ..._profesionalesFiltrados.map(
          (prof) => _TarjetaProfesionalAdmin(
            key: Key('tarjetaProfesionalAdmin_${prof.idUsuario}'),
            profesional: prof,
            ocupado: _controlador.ocupado,
            onAprobar: () => _confirmarYAprobarProfesional(
              idUsuario: prof.idUsuario,
              nombreCompleto: prof.nombreCompleto,
            ),
            onRechazar: () => _rechazar(
              idUsuario: prof.idUsuario,
              nombreCompleto: prof.nombreCompleto,
            ),
            onEditar: () => _abrirDialogoEditarProfesional(prof),
            onHistorial: () => DialogoHistorialAuditoria.mostrar(
              context,
              profesional: prof,
              controlador: _controlador,
            ),
            onVerDetalle: () => _abrirDetalleProfesional(prof),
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
                      'Especialidades',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                    Text(
                      'Gestiona las especialidades disponibles en la aplicación.',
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
                label: const Text('Nueva'),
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
              'No hay especialidades registradas.',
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                              if (esp.descripcion.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  esp.descripcion,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.paleta.colorTextoSecundario,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        Switch(
                          key: Key('switchEspecialidad_${esp.id}'),
                          value: esp.activa,
                          onChanged: _controlador.ocupado
                              ? null
                              : (nuevo) =>
                                    _controlador.cambiarEstadoEspecialidad(
                                      idEspecialidad: esp.id,
                                      activa: nuevo,
                                    ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        EtiquetaEstadoAdministracion(
                          texto: esp.activa ? 'Activo' : 'Desactivado',
                          colorTexto: esp.activa
                              ? context.paleta.colorExito
                              : context.paleta.colorError,
                          colorFondo: esp.activa
                              ? context.paleta.colorFondoExito
                              : context.paleta.colorFondoError,
                        ),
                        TextButton.icon(
                          onPressed: _controlador.ocupado
                              ? null
                              : () => _mostrarDialogoEspecialidad(esp),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, 36),
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 17),
                          label: const Text('Editar'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _exportarCitasCsv() async {
    final csv = _controlador.generarCsvCitas();
    unawaited(Clipboard.setData(ClipboardData(text: csv)).catchError((_) {}));
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        backgroundColor: context.paleta.colorSuperficie,
        title: const Text('Exportación CSV lista'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Se generó el CSV con ${_controlador.citas.length} citas y se intentó copiar al portapapeles.',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: context.paleta.colorFondo,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: context.paleta.colorBorde),
                ),
                child: SelectableText(
                  csv,
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(contextoDialogo),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  Widget _construirPestanaCitas() {
    return ContenedorRecargaBloom(
      alRecargar: _recargarCitasYAdelantosAdmin,
      child: ListView(
        physics: ContenedorRecargaBloom.fisicaDesplazamiento,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Citas',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: context.paleta.colorTexto,
                    ),
                  ),
                  Text(
                    'Consulta y supervisa todas las citas registradas.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: context.paleta.colorTextoSecundario,
                    ),
                  ),
                ],
              ),
              OutlinedButton.icon(
                key: const Key('botonExportarCitasCsv'),
                onPressed: _controlador.citas.isEmpty
                    ? null
                    : _exportarCitasCsv,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.download_outlined, size: 18),
                label: const Text('Exportar'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final estado in const [
                ('todas', 'Todas'),
                ('pendiente', 'Pendiente'),
                ('confirmada', 'Confirmada'),
                ('finalizada', 'Finalizada'),
                ('cancelada', 'Cancelada'),
                ('rechazada', 'Rechazada'),
              ])
                ChoiceChip(
                  key: Key('filtroCitaAdmin_${estado.$1}'),
                  label: Text(estado.$2),
                  selected: _controlador.filtroEstadoCita == estado.$1,
                  selectedColor: context.paleta.colorLavanda,
                  onSelected: (_) => _controlador.cargarCitas(
                    estado: estado.$1,
                    reiniciar: true,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Mostrando ${_controlador.citas.length} de ${_controlador.totalCitas} citas',
            style: TextStyle(
              fontSize: 12.5,
              color: context.paleta.colorTextoSecundario,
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
          else if (_controlador.citas.isEmpty)
            _construirEstadoVacio(
              'No hay citas para el filtro seleccionado.',
              () => _controlador.cargarCitas(reiniciar: true),
            )
          else
            ..._controlador.citas.map(
              (cita) => Container(
                key: Key('tarjetaCitaAdmin_${cita.idCita}'),
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.paleta.colorSuperficie,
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
                              color: context.paleta.colorTextoSecundario,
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
                              padding: EdgeInsets.only(top: 4),
                              child: Text(
                                'Adelanto: estado no disponible (desliza para reintentar)',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: context.paleta.colorAdvertencia,
                                ),
                              ),
                            )
                          else if (_adelantosCitas[cita.idCita] != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'Adelanto: ${_adelantosCitas[cita.idCita]!.etiquetaEstado}',
                                key: Key('estadoAdelantoAdmin_${cita.idCita}'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      _adelantosCitas[cita.idCita]!
                                          .revisionDemorada
                                      ? context.paleta.colorAdvertencia
                                      : context.paleta.colorPrincipalOscuro,
                                ),
                              ),
                            ),
                          if (cita.motivoRespuesta != null &&
                              cita.motivoRespuesta!.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(
                                'Motivo: ${cita.motivoRespuesta}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.paleta.colorTextoSecundario,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    EtiquetaEstadoAdministracion.desdeCita(cita.estado),
                  ],
                ),
              ),
            ),
          if (_controlador.hayMasCitas) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _controlador.estaCargando
                  ? null
                  : () => _controlador.cargarCitas(reiniciar: false),
              child: const Text('Cargar más citas'),
            ),
          ],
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
            child: const Text('Reintentar'),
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

/// Tarjeta informativa de un profesional en el panel Administrador.
/// Muestra datos clave, motivo de rechazo real (cuando aplica), accesos
/// directos frecuentes y el boton "Ver detalle" para la ficha completa.
class _TarjetaProfesionalAdmin extends StatelessWidget {
  final ProfesionalAdministracion profesional;
  final bool ocupado;
  final VoidCallback onAprobar;
  final VoidCallback onRechazar;
  final VoidCallback onEditar;
  final VoidCallback onHistorial;
  final VoidCallback onVerDetalle;

  const _TarjetaProfesionalAdmin({
    super.key,
    required this.profesional,
    required this.ocupado,
    required this.onAprobar,
    required this.onRechazar,
    required this.onEditar,
    required this.onHistorial,
    required this.onVerDetalle,
  });

  IconData _iconoModalidad(String modalidad) {
    final texto = modalidad.trim().toLowerCase();
    if (texto.contains('virtual')) return Icons.videocam_outlined;
    if (texto.contains('hibrid') || texto.contains('híbrid')) {
      return Icons.devices_outlined;
    }
    return Icons.location_on_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final tieneDatosCompletos =
        (profesional.numeroRegistro?.trim().isNotEmpty ?? false) &&
        (profesional.descripcion?.trim().isNotEmpty ?? false) &&
        (profesional.telefonoContacto?.trim().isNotEmpty ?? false) &&
        (profesional.direccionConsultorio?.trim().isNotEmpty ?? false);
    final mostrarMotivoRechazo =
        profesional.aprobacion.trim().toLowerCase() == 'rechazado' &&
        (profesional.motivoRechazo?.trim().isNotEmpty ?? false);
    final mostrarMotivoEstado =
        !profesional.cuentaActiva &&
        (profesional.motivoEstadoCuenta?.trim().isNotEmpty ?? false);
    final puedeAprobar =
        profesional.cuentaActiva && profesional.aprobacion != 'aprobado';
    final puedeRechazar =
        profesional.cuentaActiva && profesional.aprobacion == 'pendiente';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                        fontSize: 15,
                        color: paleta.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        EtiquetaEstadoAdministracion(
                          texto: 'Profesional',
                          colorTexto: paleta.colorPrincipalOscuro,
                          colorFondo: paleta.colorLavanda,
                        ),
                        EtiquetaEstadoAdministracion.desdeProfesional(
                          cuentaActiva: profesional.cuentaActiva,
                          aprobacion: profesional.aprobacion,
                        ),
                        _IndicadorCompletitudTarjeta(
                          completo: tieneDatosCompletos,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                profesional.especialidad,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: paleta.colorPrincipalOscuro,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _iconoModalidad(profesional.modalidad),
                    size: 15,
                    color: paleta.colorTextoSecundario,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    profesional.modalidad,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: paleta.colorTextoSecundario,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              if (profesional.correo.trim().isNotEmpty)
                _DatoCompactoTarjetaAdmin(
                  icono: Icons.email_outlined,
                  texto: profesional.correo.trim(),
                ),
              if (profesional.telefonoContacto?.trim().isNotEmpty ?? false)
                _DatoCompactoTarjetaAdmin(
                  icono: Icons.phone_outlined,
                  texto: profesional.telefonoContacto!.trim(),
                ),
              if (profesional.numeroRegistro?.trim().isNotEmpty ?? false)
                _DatoCompactoTarjetaAdmin(
                  icono: Icons.badge_outlined,
                  texto: profesional.numeroRegistro!.trim(),
                ),
            ],
          ),
          if (mostrarMotivoRechazo) ...[
            const SizedBox(height: 10),
            Container(
              key: Key('motivoRechazoTarjeta_${profesional.idUsuario}'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: paleta.colorFondoError,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: paleta.colorError),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.block_outlined,
                    size: 15,
                    color: paleta.colorError,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Motivo de rechazo: ${profesional.motivoRechazo!.trim()}',
                      style: TextStyle(
                        fontSize: 12,
                        color: paleta.colorError,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (mostrarMotivoEstado) ...[
            const SizedBox(height: 8),
            Container(
              key: Key('motivoEstadoTarjetaProf_${profesional.idUsuario}'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: paleta.colorFondo,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: paleta.colorBorde),
              ),
              child: Text(
                'Motivo de cuenta: ${profesional.motivoEstadoCuenta!.trim()}',
                style: TextStyle(
                  fontSize: 12,
                  color: paleta.colorTextoSecundario,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Divider(height: 1, color: paleta.colorBorde),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ElevatedButton(
                key: Key(
                  'botonVerDetalleProfesionalAdmin_${profesional.idUsuario}',
                ),
                onPressed: onVerDetalle,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: const Text('Ver detalle'),
              ),
              if (puedeAprobar)
                ElevatedButton.icon(
                  key: Key('botonAprobarTarjetaProf_${profesional.idUsuario}'),
                  onPressed: ocupado ? null : onAprobar,
                  icon: const Icon(Icons.check_circle_outlined, size: 17),
                  label: const Text('Aprobar'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: paleta.colorExito,
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
              if (puedeRechazar)
                OutlinedButton.icon(
                  key: Key('botonRechazarTarjetaProf_${profesional.idUsuario}'),
                  onPressed: ocupado ? null : onRechazar,
                  icon: const Icon(Icons.cancel_outlined, size: 17),
                  label: const Text('Rechazar'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: paleta.colorError,
                    side: BorderSide(color: paleta.colorError),
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
              OutlinedButton.icon(
                key: Key('botonEditarTarjetaProf_${profesional.idUsuario}'),
                onPressed: ocupado ? null : onEditar,
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text('Editar'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
              ),
              TextButton.icon(
                key: Key('botonHistorialTarjetaProf_${profesional.idUsuario}'),
                onPressed: ocupado ? null : onHistorial,
                icon: const Icon(Icons.history_rounded, size: 17),
                label: const Text('Historial'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DatoCompactoTarjetaAdmin extends StatelessWidget {
  const _DatoCompactoTarjetaAdmin({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 14, color: paleta.colorTextoSecundario),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            texto,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: paleta.colorTextoSecundario),
          ),
        ),
      ],
    );
  }
}

class _IndicadorCompletitudTarjeta extends StatelessWidget {
  const _IndicadorCompletitudTarjeta({required this.completo});

  final bool completo;

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: completo ? paleta.colorFondoExito : paleta.colorFondoAdvertencia,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            completo ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
            size: 13,
            color: completo ? paleta.colorExito : paleta.colorAdvertencia,
          ),
          const SizedBox(width: 4),
          Text(
            completo ? 'Completo' : 'Incompleto',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: completo ? paleta.colorExito : paleta.colorAdvertencia,
            ),
          ),
        ],
      ),
    );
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
      title: const Text('Corregir datos de cuenta'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _ctrlNombre,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _ctrlApellido,
              decoration: const InputDecoration(labelText: 'Apellido'),
            ),
            if (widget.usuario.rol == 'profesional') ...[
              const SizedBox(height: 10),
              TextField(
                controller: _ctrlRegistro,
                decoration: const InputDecoration(
                  labelText: 'Número de registro (opcional)',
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
          child: const Text('Cancelar'),
        ),
        ElevatedButton(onPressed: _guardar, child: const Text('Guardar')),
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
        widget.existente == null ? 'Nueva especialidad' : 'Editar especialidad',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('campoNombreEspecialidad'),
              controller: _ctrlNombre,
              decoration: const InputDecoration(
                labelText: 'Nombre de la especialidad',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('campoDescripcionEspecialidad'),
              controller: _ctrlDescripcion,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Descripción (opcional)',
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
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          key: const Key('botonGuardarEspecialidad'),
          onPressed: _guardar,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
