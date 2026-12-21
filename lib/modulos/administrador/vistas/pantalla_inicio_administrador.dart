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
import 'package:boom/modulos/administrador/vistas/dialogo_validacion_automatica_admin.dart';
import 'package:boom/modulos/administrador/vistas/dialogo_vista_previa_paciente.dart';
import 'package:boom/modulos/administrador/vistas/panel_menu_desplegable_administrador.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_administradores_admin.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_historial_acciones_admin.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_perfil_administrador.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_opciones_acceso.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/componentes/dialogo_cambiar_clave.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/componentes/hoja_notificaciones_sistema.dart';
import 'package:boom/nucleo/componentes/notificacion_flotante_bloom.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_ajustes_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_apariencia_psicobloom.dart';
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

  const PantallaInicioAdministrador({
    super.key,
    required this.perfilInicial,
    this.servicioSesion = const ServicioSesion(),
    this.servicioAdministracion = const ServicioAdministracion(),
    this.servicioAdelantos = const ServicioAdelantosCitas(),
    this.pestanaInicial = 0,
    this.servicioNotificaciones = const ServicioNotificacionesSistema(),
  });

  @override
  State<PantallaInicioAdministrador> createState() =>
      _PantallaInicioAdministradorState();
}

class _PantallaInicioAdministradorState
    extends State<PantallaInicioAdministrador> {
  late final ControladorAdministracion _controlador;
  final TextEditingController _controladorBusquedaUsuario =
      TextEditingController();

  int _indicePestana = 0;
  bool _estaCerrandoSesion = false;
  bool _viendoAccionesAutomaticas = false;
  String _filtroAccionesAutomaticas = 'todas';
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
      unawaited(_controlador.cargarPerfilPropio());
    }
    if (_esAdministrador && widget.servicioNotificaciones.estaDisponible) {
      unawaited(_cargarNotificacionesAdmin());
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
        await _controlador.cargarUsuarios(rol: 'paciente', reiniciar: true);
        break;
      case 2:
        await _cargarProfesionalesYValidacionAutomatica();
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
          unawaited(
            _controlador.cargarUsuarios(rol: 'paciente', reiniciar: true),
          );
        }
        break;
      case 2:
        unawaited(_cargarProfesionalesYValidacionAutomatica(soloSiVacio: true));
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

  Future<void> _cargarProfesionalesYValidacionAutomatica({
    bool soloSiVacio = false,
  }) async {
    if (!soloSiVacio || _controlador.profesionales.isEmpty) {
      await _controlador.cargarProfesionales();
    }
    if (!mounted) return;
    if (!soloSiVacio || _controlador.estadoValidacionDemo == null) {
      await _controlador.cargarValidacionDemo();
    }
  }

  void _abrirDialogoValidacionAutomatica() {
    unawaited(
      DialogoValidacionAutomaticaAdmin.mostrar(
        context,
        controlador: _controlador,
        debeCargar: _debeCargar,
      ),
    );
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

  Future<void> _revisarDecisionProfesional(
    ProfesionalAdministracion profesional,
  ) async {
    final resultado = await showDialog<({String decision, String motivo})>(
      context: context,
      builder: (_) =>
          _DialogoRevisarDecisionProfesional(profesional: profesional),
    );
    if (resultado == null || !mounted) return;
    if (resultado.decision == 'mantener' ||
        resultado.decision == profesional.aprobacion) {
      return;
    }

    final ok = await _controlador.decidirSolicitud(
      profesionalId: profesional.idUsuario,
      aprobar: resultado.decision == 'aprobado',
      motivo: resultado.motivo,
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
    String? usuarioId,
    required String nombreCuenta,
    required String correoCuenta,
  }) async {
    Future<({List<RegistroEstadoCuentaAdmin> registros, String? error})>
    cargarHistorial() async {
      try {
        final lista = usuarioId == null
            ? await _controlador.consultarAccionesAdministrativas()
            : await _controlador.consultarHistorialEstadoCuenta(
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
                  usuarioId == null
                      ? context.tr(
                          'Historial de acciones administrativas',
                          'Administrative action history',
                        )
                      : 'Historial de estado de cuenta',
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
                  correoCuenta.trim().isEmpty
                      ? nombreCuenta
                      : '$nombreCuenta ($correoCuenta)',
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

    final perfilMenu = _controlador.perfilPropio;
    final nombreMenu = perfilMenu?.nombreCompleto.isNotEmpty == true
        ? perfilMenu!.nombreCompleto
        : widget.perfilInicial.nombreCompleto;
    final correoMenu = perfilMenu?.correo.isNotEmpty == true
        ? perfilMenu!.correo
        : widget.perfilInicial.correo;
    final fotoMenu = perfilMenu?.fotoUrl ?? widget.perfilInicial.fotoUrl;

    return Scaffold(
      backgroundColor: context.paleta.colorFondo,
      drawer: PanelMenuDesplegableAdministrador(
        nombreCompleto: nombreMenu,
        correo: correoMenu,
        fotoUrl: fotoMenu,
        notificacionesNoLeidas: _totalNotificacionesNoLeidasAdmin,
        estaCerrandoSesion: _estaCerrandoSesion,
        alAbrirMiPerfil: () {
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => PantallaPerfilAdministrador(
                controlador: _controlador,
                perfilInicial: widget.perfilInicial,
                debeCargar: _debeCargar,
              ),
            ),
          );
        },
        alAbrirApariencia: () {
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const PantallaAparienciaPsicobloom(),
            ),
          );
        },
        alAbrirIdioma: () {
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const PantallaIdiomaPsicobloom(),
            ),
          );
        },
        alCambiarContrasena: () {
          DialogoCambiarClave.mostrar(context);
        },
        alAbrirSolicitudesProfesionales: () => _cambiarPestana(2),
        alAbrirGestionUsuarios: () => _cambiarPestana(1),
        alAbrirHistorialAcciones: () {
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => PantallaHistorialAccionesAdmin(
                controlador: _controlador,
                debeCargar: _debeCargar,
              ),
            ),
          );
        },
        alAbrirAdministradores: () {
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => PantallaAdministradoresAdmin(
                controlador: _controlador,
                idUsuarioActual: widget.perfilInicial.id,
                debeCargar: _debeCargar,
              ),
            ),
          );
        },
        alAbrirValidacionDemo: _abrirDialogoValidacionAutomatica,
        alAbrirNotificaciones: _abrirCentroNotificacionesAdmin,
        alAbrirAjustes: () {
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) =>
                  const PantallaAjustesPsicobloom(rol: 'administrador'),
            ),
          );
        },
        alSolicitarCierreSesion: _cerrarSesion,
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
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((estados) {
            final estaSeleccionado = estados.contains(WidgetState.selected);
            final anchoPantalla = MediaQuery.sizeOf(context).width;
            return TextStyle(
              fontSize: anchoPantalla < 390 ? 10.5 : 11.5,
              fontWeight: estaSeleccionado ? FontWeight.w600 : FontWeight.w500,
              overflow: TextOverflow.ellipsis,
            );
          }),
        ),
        child: NavigationBar(
          selectedIndex: _indicePestana,
          onDestinationSelected: _cambiarPestana,
          backgroundColor: context.paleta.colorSuperficie,
          indicatorColor: context.paleta.colorLavanda,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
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
              label: context.tr('Pacientes', 'Patients'),
            ),
            NavigationDestination(
              key: const Key('navAdmin_profesionales'),
              icon: const Icon(Icons.medical_services_outlined),
              selectedIcon: const Icon(Icons.medical_services_rounded),
              label: context.tr('Profesionales', 'Professionals'),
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
      ),
    );
  }

  Widget _construirCabecera() {
    return LayoutBuilder(
      builder: (context, restricciones) {
        final esCompacta = restricciones.maxWidth < 380;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            esCompacta ? 8 : 12,
            10,
            esCompacta ? 8 : 16,
            6,
          ),
          child: Row(
            children: [
              Builder(
                builder: (contextoBoton) => IconButton(
                  key: const Key('botonMenuAdministrador'),
                  tooltip: context.tr('Menú', 'Menu'),
                  padding: EdgeInsets.all(esCompacta ? 6 : 8),
                  constraints: const BoxConstraints(
                    minWidth: 40,
                    minHeight: 40,
                  ),
                  onPressed: () => Scaffold.of(contextoBoton).openDrawer(),
                  icon: const Icon(Icons.menu_rounded),
                ),
              ),
              if (!esCompacta) ...[
                Container(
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
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PsicoBloom',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorPrincipal,
                      ),
                    ),
                    Text(
                      context.tr('Administración', 'Administration'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: context.paleta.colorTextoSecundario,
                      ),
                    ),
                  ],
                ),
              ),
              _construirBotonNotificacionesAdmin(),
              IconButton(
                key: const Key('botonCerrarSesionAdministrador'),
                tooltip: context.tr('Cerrar sesión', 'Sign out'),
                padding: EdgeInsets.all(esCompacta ? 6 : 8),
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                onPressed: _estaCerrandoSesion ? null : _cerrarSesion,
                icon: const Icon(Icons.logout_rounded),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _construirBotonNotificacionesAdmin() {
    final noLeidas = _totalNotificacionesNoLeidasAdmin;
    final etiquetaAccesible = noLeidas == 0
        ? 'Notificaciones, sin avisos pendientes'
        : noLeidas == 1
        ? 'Notificaciones, 1 aviso pendiente'
        : 'Notificaciones, $noLeidas avisos pendientes';

    return Semantics(
      button: true,
      label: etiquetaAccesible,
      child: IconButton(
        key: const Key('botonNotificacionesAdmin'),
        tooltip: 'Notificaciones',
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
          const SizedBox(height: 14),
          if (resumen != null) ...[
            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.25,
              children: [
                TarjetaKpiAdministracion(
                  icono: Icons.people_outline_rounded,
                  colorIcono: context.paleta.colorPrincipal,
                  colorFondoIcono: context.paleta.colorLavanda,
                  etiqueta: 'Usuarios registrados',
                  valor: resumen.usuariosRegistrados,
                  alTocar: () => _cambiarPestana(1),
                ),
                TarjetaKpiAdministracion(
                  icono: Icons.verified_user_outlined,
                  colorIcono: context.paleta.colorSecundario,
                  colorFondoIcono: context.paleta.colorMenta,
                  etiqueta: 'Profesionales activos',
                  valor: resumen.profesionalesActivosAprobados,
                  alTocar: () => _cambiarPestana(2),
                ),
                TarjetaKpiAdministracion(
                  icono: Icons.pending_actions_outlined,
                  colorIcono: context.paleta.colorAdvertencia,
                  colorFondoIcono: context.paleta.colorFondoAdvertencia,
                  etiqueta: 'Prof. pendientes',
                  valor: resumen.profesionalesPendientes,
                  alTocar: () => _cambiarPestana(2),
                ),
                TarjetaKpiAdministracion(
                  icono: Icons.flag_outlined,
                  colorIcono: context.paleta.colorPrincipalOscuro,
                  colorFondoIcono: context.paleta.colorLavanda,
                  etiqueta: 'Solicitudes de cita',
                  valor: resumen.citasPendientes,
                  alTocar: () => _cambiarPestana(4),
                ),
                TarjetaKpiAdministracion(
                  icono: Icons.check_rounded,
                  colorIcono: context.paleta.colorExito,
                  colorFondoIcono: context.paleta.colorFondoExito,
                  etiqueta: 'Citas confirmadas',
                  valor: resumen.citasConfirmadas,
                  alTocar: () => _cambiarPestana(4),
                ),
                TarjetaKpiAdministracion(
                  icono: Icons.close_rounded,
                  colorIcono: context.paleta.colorError,
                  colorFondoIcono: context.paleta.colorFondoError,
                  etiqueta: 'Citas canceladas',
                  valor: resumen.citasCanceladas,
                  alTocar: () => _cambiarPestana(4),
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
                      style: TextStyle(
                        fontSize: 13,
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

  Future<void> _copiarCorreoUsuario(String correo) async {
    await Clipboard.setData(ClipboardData(text: correo));
    if (!mounted) return;
    AvisoTemporalBloom.mostrarExito(
      context,
      mensaje: 'Correo copiado: $correo',
    );
  }

  Widget _construirPestanaUsuarios() {
    return ContenedorRecargaBloom(
      alRecargar: () =>
          _controlador.cargarUsuarios(rol: 'paciente', reiniciar: true),
      child: ListView(
        physics: ContenedorRecargaBloom.fisicaDesplazamiento,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        children: [
          Text(
            'Gestión de Pacientes',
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
            onSubmitted: (valor) => _controlador.cargarUsuarios(
              busqueda: valor,
              rol: 'paciente',
              reiniciar: true,
            ),
            decoration: InputDecoration(
              hintText: 'Buscar por nombre o correo',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_forward_rounded),
                tooltip: 'Buscar',
                onPressed: () => _controlador.cargarUsuarios(
                  busqueda: _controladorBusquedaUsuario.text,
                  rol: 'paciente',
                  reiniciar: true,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${_controlador.totalUsuarios} pacientes registrados',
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
              'No hay pacientes para mostrar.',
              () =>
                  _controlador.cargarUsuarios(rol: 'paciente', reiniciar: true),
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
                              Row(
                                children: [
                                  Expanded(
                                    child: SelectableText(
                                      usuario.correo,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color:
                                            context.paleta.colorTextoSecundario,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    key: Key(
                                      'botonCopiarCorreoUsuario_${usuario.id}',
                                    ),
                                    tooltip: 'Copiar correo',
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 32,
                                      minHeight: 32,
                                    ),
                                    onPressed: () =>
                                        _copiarCorreoUsuario(usuario.correo),
                                    icon: Icon(
                                      Icons.copy_rounded,
                                      size: 16,
                                      color:
                                          context.paleta.colorTextoSecundario,
                                    ),
                                  ),
                                ],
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
                          'Motivo registrado: ${usuario.motivoEstadoCuenta}',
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
                        OutlinedButton(
                          key: Key('botonEditarUsuario_${usuario.id}'),
                          onPressed: _controlador.ocupado
                              ? null
                              : () => _mostrarDialogoCorreccionUsuario(usuario),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          child: const Text(
                            'Editar',
                            maxLines: 1,
                            softWrap: false,
                          ),
                        ),
                        ElevatedButton(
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
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            backgroundColor: usuario.cuentaActiva
                                ? context.paleta.colorError
                                : context.paleta.colorSecundario,
                          ),
                          child: Text(
                            usuario.cuentaActiva ? 'Desactivar' : 'Reactivar',
                            maxLines: 1,
                            softWrap: false,
                          ),
                        ),
                        TextButton.icon(
                          key: Key('botonHistorialCuenta_${usuario.id}'),
                          onPressed: _controlador.ocupado
                              ? null
                              : () => _mostrarHistorialEstadoCuenta(
                                  usuarioId: usuario.id,
                                  nombreCuenta: usuario.nombreCompleto,
                                  correoCuenta: usuario.correo,
                                ),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          icon: const Icon(Icons.history_rounded, size: 17),
                          label: const Text(
                            'Historial de cuenta',
                            maxLines: 1,
                            softWrap: false,
                          ),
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
                  : () => _controlador.cargarUsuarios(
                      rol: 'paciente',
                      reiniciar: false,
                    ),
              child: const Text('Cargar más pacientes'),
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
      alRecargar: () => _viendoAccionesAutomaticas
          ? _controlador.cargarValidacionDemo()
          : _controlador.cargarProfesionales(),
      child: ListView(
        physics: ContenedorRecargaBloom.fisicaDesplazamiento,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        children: [
          // --- CABECERA CON TÍTULO Y BUSCADOR ---
          LayoutBuilder(
            builder: (context, restricciones) {
              final bloqueTitulo = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Gestión de Profesionales',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: context.paleta.colorTexto,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _viendoAccionesAutomaticas
                        ? 'Casos de demostración de validación automática.'
                        : 'Gestiona aprobación, activación y datos de profesionales.',
                    style: TextStyle(
                      fontSize: 13,
                      color: context.paleta.colorTextoSecundario,
                    ),
                  ),
                ],
              );

              if (_viendoAccionesAutomaticas) {
                return bloqueTitulo;
              }

              final campoBuscador = TextField(
                key: const Key('buscadorProfesionalesAdmin'),
                decoration: InputDecoration(
                  hintText: 'Buscar por nombre, correo, registro...',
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
                onSubmitted: (valor) =>
                    _filtrarProfesionalesLocal(valor.trim()),
                onChanged: (valor) {
                  if (valor.trim().isEmpty) {
                    _filtrarProfesionalesLocal('');
                  }
                },
              );

              if (restricciones.maxWidth < 600) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    bloqueTitulo,
                    const SizedBox(height: 10),
                    campoBuscador,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: bloqueTitulo),
                  const SizedBox(width: 12),
                  SizedBox(width: 280, child: campoBuscador),
                ],
              );
            },
          ),
          const SizedBox(height: 12),

          // --- FILTROS DE ESTADO Y ACCIONES AUTOMÁTICAS ---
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
                  selected:
                      !_viendoAccionesAutomaticas &&
                      _controlador.filtroEstadoProfesional == filtro.$1,
                  selectedColor: context.paleta.colorLavanda,
                  onSelected: (_) {
                    setState(() => _viendoAccionesAutomaticas = false);
                    _controlador.cargarProfesionales(estado: filtro.$1);
                  },
                ),
              ChoiceChip(
                key: const Key('filtroProfesional_accionesAutomaticas'),
                label: const Text('Acciones automáticas'),
                selected: _viendoAccionesAutomaticas,
                selectedColor: context.paleta.colorLavanda,
                onSelected: (_) {
                  setState(() => _viendoAccionesAutomaticas = true);
                  if (_controlador.estadoValidacionDemo == null) {
                    unawaited(_controlador.cargarValidacionDemo());
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 12),

          // --- ÁREA PRINCIPAL: DEMOSTRACIÓN O PROFESIONALES REALES ---
          if (_viendoAccionesAutomaticas)
            _construirSeccionAccionesAutomaticas()
          else if (_controlador.estaCargando && _profesionalesFiltrados.isEmpty)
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

  Widget _construirSeccionAccionesAutomaticas() {
    final resumen = _controlador.estadoValidacionDemo;
    final solicitudes =
        resumen?.solicitudes ?? const <SolicitudValidacionDemo>[];
    final solicitudesFiltradas = solicitudes.where((solicitud) {
      switch (_filtroAccionesAutomaticas) {
        case 'pendientes':
          return !solicitud.decisionManualAplicada &&
              (solicitud.estado == 'pendiente' ||
                  solicitud.estado == 'Requiere revisión');
        case 'corregidas':
          return solicitud.decisionManualAplicada;
        case 'reales':
          return false;
        case 'demo':
        case 'todas':
        default:
          return true;
      }
    }).toList();

    return Container(
      key: const Key('seccionAccionesAutomaticasProfesionales'),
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Acciones automáticas',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Historial de evaluaciones. Los casos de demostración no modifican cuentas reales.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: context.paleta.colorTextoSecundario,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const Key('botonRecargarAccionesAutomaticas'),
                tooltip: 'Actualizar acciones automáticas',
                onPressed: _controlador.estaCargando
                    ? null
                    : () => _controlador.cargarValidacionDemo(),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final filtro in const [
                ('todas', 'Todas'),
                ('pendientes', 'Pendientes'),
                ('corregidas', 'Corregidas'),
                ('demo', 'Demostración'),
                ('reales', 'Solicitudes reales'),
              ])
                ChoiceChip(
                  key: Key('filtroAccionAutomatica_${filtro.$1}'),
                  label: Text(filtro.$2),
                  selected: _filtroAccionesAutomaticas == filtro.$1,
                  selectedColor: context.paleta.colorLavanda,
                  onSelected: (_) {
                    setState(() => _filtroAccionesAutomaticas = filtro.$1);
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (resumen == null && _controlador.estaCargando)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            )
          else if (resumen == null)
            OutlinedButton.icon(
              key: const Key('botonCargarAccionesAutomaticas'),
              onPressed: () => _controlador.cargarValidacionDemo(),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Cargar resultados'),
            )
          else if (_filtroAccionesAutomaticas == 'reales')
            Text(
              'No hay evaluaciones automáticas vinculadas a solicitudes reales.',
              style: TextStyle(
                fontSize: 13,
                color: context.paleta.colorTextoSecundario,
              ),
            )
          else if (solicitudesFiltradas.isEmpty)
            Text(
              'No hay evaluaciones para el filtro seleccionado.',
              style: TextStyle(
                fontSize: 13,
                color: context.paleta.colorTextoSecundario,
              ),
            )
          else
            ...solicitudesFiltradas.map((solicitud) {
              final motivoMostrar =
                  (solicitud.motivoManual != null &&
                      solicitud.motivoManual!.isNotEmpty)
                  ? solicitud.motivoManual!
                  : (solicitud.motivoResultado ?? '');
              final fechaReferencia =
                  solicitud.corregidaEn ?? solicitud.evaluadaEn;
              return Container(
                key: Key('tarjetaAccionAutomatica_${solicitud.id}'),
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
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          solicitud.nombreCompleto,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        EtiquetaEstadoAdministracion(
                          key: Key('etiquetaOrigenAccion_${solicitud.id}'),
                          texto: 'Demostración',
                          colorTexto: context.paleta.colorTextoSecundario,
                          colorFondo: context.paleta.colorSuperficie,
                        ),
                        EtiquetaEstadoAdministracion(
                          texto: solicitud.estado,
                          colorTexto: context.paleta.colorPrincipalOscuro,
                          colorFondo: context.paleta.colorLavanda,
                        ),
                        EtiquetaEstadoAdministracion(
                          texto: solicitud.decisionManualAplicada
                              ? 'Intervención administrativa'
                              : 'Resultado automático',
                          colorTexto: solicitud.decisionManualAplicada
                              ? context.paleta.colorPrincipalOscuro
                              : context.paleta.colorTextoSecundario,
                          colorFondo: solicitud.decisionManualAplicada
                              ? context.paleta.colorLavanda
                              : context.paleta.colorSuperficie,
                        ),
                      ],
                    ),
                    if (solicitud.decisionManualAplicada &&
                        solicitud.estadoOriginal != null &&
                        solicitud.estadoOriginal!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Resultado original: ${solicitud.estadoOriginal}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: context.paleta.colorTextoSecundario,
                        ),
                      ),
                    ],
                    if (solicitud.decisionManualAplicada) ...[
                      const SizedBox(height: 4),
                      Text(
                        solicitud.estado == 'Aprobada en demostración'
                            ? 'Decisión manual del administrador (demostración); no es coincidencia automática ni verificación oficial.'
                            : 'Decisión manual del administrador (demostración); reemplaza el resultado automático previo.',
                        style: TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: context.paleta.colorTextoSecundario,
                        ),
                      ),
                    ],
                    if (motivoMostrar.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Motivo: $motivoMostrar',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: context.paleta.colorTexto,
                        ),
                      ),
                    ],
                    if (fechaReferencia != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Fecha: ${_formatearFechaHoraCortaAdmin(fechaReferencia)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.paleta.colorTextoSecundario,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        key: Key('botonCorregirResultado_${solicitud.id}'),
                        onPressed: _controlador.ocupado
                            ? null
                            : () => _abrirDialogoCorregirValidacionAutomatica(
                                solicitud,
                              ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        icon: const Icon(Icons.edit_note_rounded, size: 18),
                        label: const Text(
                          'Corregir resultado',
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  String _formatearFechaHoraCortaAdmin(DateTime fecha) {
    final local = fecha.toLocal();
    final dia = local.day.toString().padLeft(2, '0');
    final mes = local.month.toString().padLeft(2, '0');
    final hora = local.hour.toString().padLeft(2, '0');
    final minuto = local.minute.toString().padLeft(2, '0');
    return '$dia/$mes/${local.year} $hora:$minuto';
  }

  Future<void> _abrirDialogoCorregirValidacionAutomatica(
    SolicitudValidacionDemo solicitud,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _DialogoCorregirValidacionAutomatica(
        solicitud: solicitud,
        controlador: _controlador,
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
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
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

        // Lista de tarjetas mejoradas
        ..._profesionalesFiltrados.map(
          (prof) => _TarjetaProfesionalAdmin(
            key: Key('tarjetaProfesionalAdmin_${prof.idUsuario}'),
            profesional: prof,
            especialidadesDisponibles: _controlador.especialidades,
            controlador: _controlador,
            servicioAdministracion: widget.servicioAdministracion,
            onAprobar: () => _aprobar(prof.idUsuario),
            onRechazar: () => _rechazar(
              idUsuario: prof.idUsuario,
              nombreCompleto: prof.nombreCompleto,
            ),
            onRevisarDecision: () => _revisarDecisionProfesional(prof),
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
                      'Especialidades',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                    Text(
                      'Administra las especialidades',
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
              (esp) => _TarjetaEspecialidadAdmin(
                key: Key('tarjetaEspecialidadAdmin_${esp.id}'),
                especialidad: esp,
                ocupado: _controlador.ocupado,
                alEditar: () => _mostrarDialogoEspecialidad(esp),
                alCambiarEstado: (nuevo) =>
                    _controlador.cambiarEstadoEspecialidad(
                      idEspecialidad: esp.id,
                      activa: nuevo,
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
          Row(
            children: [
              Expanded(
                child: Column(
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

/// Tarjeta mejorada para mostrar un profesional en la administración
/// con mejor organización visual, indicador de completitud y edición completa.
class _TarjetaProfesionalAdmin extends StatelessWidget {
  final ProfesionalAdministracion profesional;
  final List<Especialidad> especialidadesDisponibles;
  final ControladorAdministracion controlador;
  final ServicioAdministracion servicioAdministracion;
  final VoidCallback onAprobar;
  final VoidCallback onRechazar;
  final VoidCallback onRevisarDecision;
  final VoidCallback onCambiarEstadoCuenta;
  final VoidCallback onEditar;
  final VoidCallback onHistorialEstadoCuenta;

  const _TarjetaProfesionalAdmin({
    super.key,
    required this.profesional,
    required this.especialidadesDisponibles,
    required this.controlador,
    required this.servicioAdministracion,
    required this.onAprobar,
    required this.onRechazar,
    required this.onRevisarDecision,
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
                        etiqueta: 'Correo',
                        valor: profesional.correo,
                      ),
                    ),
                    if (profesional.numeroRegistro != null &&
                        profesional.numeroRegistro!.isNotEmpty)
                      Expanded(
                        child: _InfoItem(
                          icono: Icons.badge_outlined,
                          etiqueta: 'Registro',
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
                        etiqueta: 'Modalidad',
                        valor: profesional.modalidad,
                      ),
                    ),
                    if (profesional.telefonoContacto != null &&
                        profesional.telefonoContacto!.isNotEmpty)
                      Expanded(
                        child: _InfoItem(
                          icono: Icons.phone_outlined,
                          etiqueta: 'Teléfono',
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
                    etiqueta: 'Consultorio',
                    valor: profesional.direccionConsultorio!,
                    anchoCompleto: true,
                  ),
                ],
                if (profesional.aniosExperiencia != null &&
                    profesional.aniosExperiencia! > 0) ...[
                  const SizedBox(height: 12),
                  _InfoItem(
                    icono: Icons.work_history_outlined,
                    etiqueta: 'Experiencia',
                    valor: '${profesional.aniosExperiencia} años',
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
                            Text(
                              'Descripción profesional',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: context.paleta.colorTextoSecundario,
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
                const SizedBox(height: 12),
                Container(
                  key: Key('estadoEvaluacionReal_${profesional.idUsuario}'),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: context.paleta.colorFondo,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: context.paleta.colorBorde),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.fact_check_outlined,
                        size: 16,
                        color: context.paleta.colorTextoSecundario,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Evaluación automática: Sin evaluación automática',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: context.paleta.colorTextoSecundario,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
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
                  label: const Text('Editar datos'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.paleta.colorPrincipal,
                    side: BorderSide(color: context.paleta.colorPrincipal),
                    minimumSize: const Size(120, 40),
                  ),
                ),
                if (profesional.cuentaActiva)
                  OutlinedButton.icon(
                    key: Key(
                      'botonRevisarDecisionProf_${profesional.idUsuario}',
                    ),
                    onPressed: controlador.ocupado ? null : onRevisarDecision,
                    icon: const Icon(Icons.rule_folder_outlined, size: 18),
                    label: const Text('Revisar decisión'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.paleta.colorPrincipal,
                      side: BorderSide(color: context.paleta.colorPrincipal),
                      minimumSize: const Size(130, 40),
                    ),
                  ),
                if (profesional.cuentaActiva &&
                    profesional.aprobacion != 'aprobado')
                  ElevatedButton.icon(
                    key: Key('botonAprobarProf_${profesional.idUsuario}'),
                    onPressed: controlador.ocupado ? null : onAprobar,
                    icon: const Icon(Icons.check_circle_outlined, size: 18),
                    label: const Text('Aprobar'),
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
                    label: const Text('Rechazar'),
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
                    profesional.cuentaActiva ? 'Desactivar' : 'Reactivar',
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
                  label: const Text('Historial de cuenta'),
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
                  label: const Text('Historial de cambios'),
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
                        ),
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('Ver como paciente'),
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
      message: completo ? 'Perfil completo' : 'Perfil incompleto: faltan datos (registro, descripción, teléfono o dirección)',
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
              completo ? 'Completo' : 'Incompleto',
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

class _TarjetaEspecialidadAdmin extends StatefulWidget {
  final Especialidad especialidad;
  final bool ocupado;
  final VoidCallback alEditar;
  final ValueChanged<bool> alCambiarEstado;

  const _TarjetaEspecialidadAdmin({
    super.key,
    required this.especialidad,
    required this.ocupado,
    required this.alEditar,
    required this.alCambiarEstado,
  });

  @override
  State<_TarjetaEspecialidadAdmin> createState() =>
      _TarjetaEspecialidadAdminState();
}

class _TarjetaEspecialidadAdminState extends State<_TarjetaEspecialidadAdmin> {
  bool _expandida = false;

  @override
  Widget build(BuildContext context) {
    final esp = widget.especialidad;
    final tieneDescripcionLarga = esp.descripcion.length > 90;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                child: Text(
                  esp.nombre,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          if (esp.descripcion.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              esp.descripcion,
              maxLines: tieneDescripcionLarga && !_expandida ? 2 : null,
              overflow: tieneDescripcionLarga && !_expandida
                  ? TextOverflow.ellipsis
                  : TextOverflow.visible,
              style: TextStyle(
                fontSize: 12.5,
                color: context.paleta.colorTextoSecundario,
              ),
            ),
            if (tieneDescripcionLarga)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: Key('botonVerMasEspecialidad_${esp.id}'),
                  onPressed: () => setState(() => _expandida = !_expandida),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 32),
                  ),
                  child: Text(_expandida ? 'Ver menos' : 'Ver más'),
                ),
              ),
          ],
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
              IconButton(
                tooltip: 'Editar especialidad',
                onPressed: widget.ocupado ? null : widget.alEditar,
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),
              Switch(
                key: Key('switchEspecialidad_${esp.id}'),
                value: esp.activa,
                onChanged: widget.ocupado ? null : widget.alCambiarEstado,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DialogoCorregirValidacionAutomatica extends StatefulWidget {
  final SolicitudValidacionDemo solicitud;
  final ControladorAdministracion controlador;

  const _DialogoCorregirValidacionAutomatica({
    required this.solicitud,
    required this.controlador,
  });

  @override
  State<_DialogoCorregirValidacionAutomatica> createState() =>
      _DialogoCorregirValidacionAutomaticaState();
}

class _DialogoCorregirValidacionAutomaticaState
    extends State<_DialogoCorregirValidacionAutomatica> {
  static const _estadosDisponibles = <String>[
    'Aprobada en demostración',
    'Requiere revisión',
    'pendiente',
  ];

  late String _estadoSeleccionado;
  late final TextEditingController _controladorMotivo;
  String? _errorLocal;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _estadoSeleccionado = _estadosDisponibles.contains(widget.solicitud.estado)
        ? widget.solicitud.estado
        : _estadosDisponibles.first;
    _controladorMotivo = TextEditingController(
      text: widget.solicitud.motivoManual ?? '',
    );
  }

  @override
  void dispose() {
    _controladorMotivo.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final motivo = _controladorMotivo.text.trim();
    if (motivo.length < 5) {
      setState(
        () => _errorLocal = 'Ingresa un motivo de al menos 5 caracteres.',
      );
      return;
    }
    setState(() {
      _errorLocal = null;
      _guardando = true;
    });
    final ok = await widget.controlador.corregirResultadoValidacionAutomatica(
      idSolicitud: widget.solicitud.id,
      nuevoEstado: _estadoSeleccionado,
      motivo: motivo,
    );
    if (!mounted) return;
    setState(() => _guardando = false);
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _errorLocal =
            widget.controlador.mensajeError ??
            'No se pudo guardar la corrección.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('dialogoCorregirValidacionAutomatica'),
      backgroundColor: context.paleta.colorSuperficie,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      title: const Text('Corregir resultado'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.solicitud.nombreCompleto,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: const Key('selectorEstadoCorreccionAutomatica'),
                  initialValue: _estadoSeleccionado,
                  isExpanded: true,
                  itemHeight: null,
                  decoration: const InputDecoration(
                    labelText: 'Nuevo resultado',
                  ),
                  selectedItemBuilder: (_) => _estadosDisponibles
                      .map(
                        (estado) => Align(
                          alignment: Alignment.centerLeft,
                          child: Text(estado, softWrap: true, maxLines: 2),
                        ),
                      )
                      .toList(),
                  items: _estadosDisponibles
                      .map(
                        (estado) => DropdownMenuItem<String>(
                          value: estado,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(estado, softWrap: true),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: _guardando
                      ? null
                      : (valor) {
                          if (valor != null) {
                            setState(() => _estadoSeleccionado = valor);
                          }
                        },
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('campoMotivoCorreccionAutomatica'),
                  controller: _controladorMotivo,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Motivo de la corrección',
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
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          key: const Key('botonGuardarCorreccionAutomatica'),
          onPressed: _guardando ? null : _guardar,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _DialogoRevisarDecisionProfesional extends StatefulWidget {
  final ProfesionalAdministracion profesional;

  const _DialogoRevisarDecisionProfesional({required this.profesional});

  @override
  State<_DialogoRevisarDecisionProfesional> createState() =>
      _DialogoRevisarDecisionProfesionalState();
}

class _DialogoRevisarDecisionProfesionalState
    extends State<_DialogoRevisarDecisionProfesional> {
  String _decisionSeleccionada = 'mantener';
  final TextEditingController _controladorMotivo = TextEditingController();
  String? _errorLocal;

  @override
  void dispose() {
    _controladorMotivo.dispose();
    super.dispose();
  }

  String _etiquetaAprobacion(String estado) {
    switch (estado) {
      case 'aprobado':
        return 'Aprobado';
      case 'rechazado':
        return 'Rechazado';
      default:
        return 'Pendiente';
    }
  }

  void _confirmar() {
    if (_decisionSeleccionada == 'mantener' ||
        _decisionSeleccionada == widget.profesional.aprobacion) {
      Navigator.pop(context);
      return;
    }
    final motivo = _controladorMotivo.text.trim();
    if (motivo.length < 5) {
      setState(() {
        _errorLocal = 'Ingresa un motivo de al menos 5 caracteres.';
      });
      return;
    }
    Navigator.pop(context, (decision: _decisionSeleccionada, motivo: motivo));
  }

  @override
  Widget build(BuildContext context) {
    final prof = widget.profesional;
    final requiereMotivo =
        _decisionSeleccionada != 'mantener' &&
        _decisionSeleccionada != prof.aprobacion;

    return AlertDialog(
      key: const Key('dialogoRevisarDecisionProfesional'),
      backgroundColor: context.paleta.colorSuperficie,
      title: const Text('Revisar decisión'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              prof.nombreCompleto,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'Estado actual: ${_etiquetaAprobacion(prof.aprobacion)}',
              style: TextStyle(
                fontSize: 13,
                color: context.paleta.colorTextoSecundario,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Evaluación automática: Sin evaluación automática',
              style: TextStyle(
                fontSize: 12.5,
                color: context.paleta.colorTextoSecundario,
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const Key('selectorDecisionRealProfesional'),
              initialValue: _decisionSeleccionada,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Acción'),
              items: [
                const DropdownMenuItem<String>(
                  value: 'mantener',
                  child: Text('Mantener decisión actual'),
                ),
                if (prof.aprobacion != 'aprobado')
                  const DropdownMenuItem<String>(
                    value: 'aprobado',
                    child: Text('Aprobar solicitud'),
                  ),
                if (prof.aprobacion != 'rechazado')
                  const DropdownMenuItem<String>(
                    value: 'rechazado',
                    child: Text('Rechazar solicitud'),
                  ),
              ],
              onChanged: (valor) {
                if (valor != null) {
                  setState(() {
                    _decisionSeleccionada = valor;
                    _errorLocal = null;
                  });
                }
              },
            ),
            if (requiereMotivo) ...[
              const SizedBox(height: 10),
              TextField(
                key: const Key('campoMotivoDecisionRealProfesional'),
                controller: _controladorMotivo,
                maxLines: 3,
                onChanged: (_) {
                  if (_errorLocal != null) {
                    setState(() => _errorLocal = null);
                  }
                },
                decoration: InputDecoration(
                  labelText: 'Motivo del cambio (mínimo 5 caracteres)',
                  errorText: _errorLocal,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          key: const Key('botonConfirmarDecisionRealProfesional'),
          onPressed: _confirmar,
          child: Text(requiereMotivo ? 'Confirmar' : 'Cerrar'),
        ),
      ],
    );
  }
}
