import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/hoja_historial_notificaciones.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_push.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

enum _FiltroBandejaNotificaciones { todas, leidas, noLeidas }

enum _TipoAccionTarjetaNotificacion {
  ninguna,
  calificar,
  abrirCita,
  abrirMensaje,
  verReporte,
}

/// Bandeja modal de notificaciones (Etapa 3) reutilizada por Paciente,
/// Administrador y otros roles. Consume las RPC v2 de Supabase, sincroniza
/// el contador real de no leidas, permite filtros rapidos, texto completo
/// visible con acciones fijas por tipo, ocultacion individual directa y
/// acceso al historial.
class HojaNotificacionesSistema extends StatefulWidget {
  final String subtituloSinPendientes;
  final String descripcionSinNotificaciones;
  final ServicioNotificacionesSistema servicio;
  final List<NotificacionSistema>? notificacionesIniciales;
  final List<NotificacionSistema> notificacionesAdicionales;
  final ValueChanged<NotificacionSistema> alSeleccionarNotificacion;
  final ValueChanged<NotificacionSistema>? alMarcarUnaLeidaLocal;
  final VoidCallback? alMarcarTodasLeidasLocal;
  final ValueChanged<int>? alCambiarNoLeidas;
  final bool habilitarOcultacion;
  final bool mostrarAccesoHistorial;

  const HojaNotificacionesSistema({
    super.key,
    required this.alSeleccionarNotificacion,
    this.servicio = const ServicioNotificacionesSistema(),
    this.notificacionesIniciales,
    this.notificacionesAdicionales = const <NotificacionSistema>[],
    this.subtituloSinPendientes = 'Estás al día con tus avisos',
    this.descripcionSinNotificaciones =
        'Cuando haya novedades sobre tus citas o cuenta aparecerán aquí.',
    this.alMarcarUnaLeidaLocal,
    this.alMarcarTodasLeidasLocal,
    this.alCambiarNoLeidas,
    this.habilitarOcultacion = true,
    this.mostrarAccesoHistorial = true,
  });

  /// Abre un contenedor tipo popover anclado en la esquina superior derecha,
  /// justo debajo del icono de la campana (o bajo el AppBar si no se indica ancla).
  static Future<void> mostrarContenedorPopover(
    BuildContext context, {
    required WidgetBuilder constructorContenido,
    GlobalKey? claveAncla,
    BuildContext? contextoAncla,
  }) {
    double? topAncla;
    double? centroAnclaX;
    final candidatoAncla = claveAncla?.currentContext ?? contextoAncla;
    if (candidatoAncla != null) {
      final objetoRender = candidatoAncla.findRenderObject();
      if (objetoRender is RenderBox &&
          objetoRender.attached &&
          objetoRender.hasSize &&
          objetoRender.size.width <= 140 &&
          objetoRender.size.height <= 120) {
        final origen = objetoRender.localToGlobal(Offset.zero);
        topAncla = origen.dy + objetoRender.size.height + 2;
        centroAnclaX = origen.dx + (objetoRender.size.width / 2);
      }
    }

    final etiquetaBarrera = context.tr(
      'Cerrar notificaciones',
      'Close notifications',
    );

    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: etiquetaBarrera,
      barrierColor: Colors.black.withValues(alpha: 0.20),
      transitionDuration: const Duration(milliseconds: 160),
      transitionBuilder: (_, animacion, _, hijo) {
        final curva = CurvedAnimation(
          parent: animacion,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curva,
          child: ScaleTransition(
            alignment: Alignment.topRight,
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curva),
            child: hijo,
          ),
        );
      },
      pageBuilder: (contextoDialogo, _, _) {
        final paleta = contextoDialogo.paleta;
        final tamanoPantalla = MediaQuery.sizeOf(contextoDialogo);
        final rellenoSeguro = MediaQuery.paddingOf(contextoDialogo);
        const margenDerecho = 10.0;
        final maxDisponible = (tamanoPantalla.width - 20.0).clamp(220.0, 380.0);
        final anchoPopover = (tamanoPantalla.width * 0.90).clamp(
          220.0,
          maxDisponible,
        );
        final topBase = topAncla ?? (rellenoSeguro.top + kToolbarHeight + 2.0);
        final limiteSuperiorMax = (tamanoPantalla.height - 240.0).clamp(
          rellenoSeguro.top + 8.0,
          tamanoPantalla.height,
        );
        final topFinal = topBase.clamp(
          rellenoSeguro.top + 8.0,
          limiteSuperiorMax,
        );
        final disponibleVertical =
            tamanoPantalla.height - topFinal - rellenoSeguro.bottom - 10.0;
        final altoMaximo = disponibleVertical.clamp(220.0, 620.0);

        final derechaPopoverX = tamanoPantalla.width - margenDerecho;
        final offsetDerechaPico = centroAnclaX != null
            ? (derechaPopoverX - centroAnclaX - 8.0).clamp(
                14.0,
                (anchoPopover - 30.0).clamp(14.0, anchoPopover),
              )
            : 18.0;

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                key: const Key('barreraPopoverNotificaciones'),
                behavior: HitTestBehavior.translucent,
                onTap: () => Navigator.of(contextoDialogo).maybePop(),
              ),
            ),
            Positioned(
              top: topFinal,
              right: margenDerecho,
              width: anchoPopover,
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  key: const Key('popoverNotificacionesSuperiorDerecho'),
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: EdgeInsets.only(right: offsetDerechaPico),
                        child: CustomPaint(
                          key: const Key('picoSuperiorPopoverNotificaciones'),
                          size: const Size(16, 8),
                          painter: _PintorPicoPopoverNotificaciones(
                            colorFondo: paleta.colorSuperficie,
                            colorBorde: paleta.colorBorde,
                          ),
                        ),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: altoMaximo - 8),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.16),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: constructorContenido(contextoDialogo),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Abre la bandeja del sistema como popover flotante en la esquina superior derecha.
  static Future<void> mostrarPopover(
    BuildContext context, {
    required ValueChanged<NotificacionSistema> alSeleccionarNotificacion,
    ServicioNotificacionesSistema servicio =
        const ServicioNotificacionesSistema(),
    List<NotificacionSistema>? notificacionesIniciales,
    List<NotificacionSistema> notificacionesAdicionales =
        const <NotificacionSistema>[],
    String subtituloSinPendientes = 'Estás al día con tus avisos',
    String descripcionSinNotificaciones =
        'Cuando haya novedades sobre tus citas o cuenta aparecerán aquí.',
    ValueChanged<NotificacionSistema>? alMarcarUnaLeidaLocal,
    VoidCallback? alMarcarTodasLeidasLocal,
    ValueChanged<int>? alCambiarNoLeidas,
    bool habilitarOcultacion = true,
    bool mostrarAccesoHistorial = true,
    GlobalKey? claveAncla,
    BuildContext? contextoAncla,
  }) {
    return mostrarContenedorPopover(
      context,
      claveAncla: claveAncla,
      contextoAncla: contextoAncla,
      constructorContenido: (_) => HojaNotificacionesSistema(
        servicio: servicio,
        notificacionesIniciales: notificacionesIniciales,
        notificacionesAdicionales: notificacionesAdicionales,
        subtituloSinPendientes: subtituloSinPendientes,
        descripcionSinNotificaciones: descripcionSinNotificaciones,
        alMarcarUnaLeidaLocal: alMarcarUnaLeidaLocal,
        alMarcarTodasLeidasLocal: alMarcarTodasLeidasLocal,
        alCambiarNoLeidas: alCambiarNoLeidas,
        alSeleccionarNotificacion: alSeleccionarNotificacion,
        habilitarOcultacion: habilitarOcultacion,
        mostrarAccesoHistorial: mostrarAccesoHistorial,
      ),
    );
  }

  @override
  State<HojaNotificacionesSistema> createState() =>
      _HojaNotificacionesSistemaState();
}

class _HojaNotificacionesSistemaState extends State<HojaNotificacionesSistema> {
  List<NotificacionSistema> _notificaciones = const <NotificacionSistema>[];
  final Set<String> _idsOcultando = <String>{};
  _FiltroBandejaNotificaciones _filtroActivo =
      _FiltroBandejaNotificaciones.todas;
  int? _conteoRemotoNoLeidas;
  bool _estaCargando = true;
  bool _estaVaciando = false;
  String? _mensajeError;

  @override
  void initState() {
    super.initState();
    ServicioNotificacionesPush.versionEventosFcm.addListener(_alRecibirFcm);
    if (widget.notificacionesIniciales != null) {
      _notificaciones = _combinarConAdicionales(
        widget.notificacionesIniciales!,
      );
      _estaCargando = false;
    } else if (widget.servicio.estaDisponible) {
      unawaited(_cargarNotificaciones());
    } else {
      _notificaciones = _combinarConAdicionales(const <NotificacionSistema>[]);
      _estaCargando = false;
    }
  }

  @override
  void dispose() {
    ServicioNotificacionesPush.versionEventosFcm.removeListener(_alRecibirFcm);
    super.dispose();
  }

  void _alRecibirFcm() {
    if (!mounted || !widget.servicio.estaDisponible) return;
    unawaited(_cargarNotificaciones());
  }

  /// Combina notificaciones del servidor y avisos operativos locales sin duplicar
  /// por idEvento ni repetir solicitudes pendientes de profesionales ya notificadas.
  List<NotificacionSistema> _combinarConAdicionales(
    List<NotificacionSistema> base,
  ) {
    final resultado = List<NotificacionSistema>.from(base);
    final idsExistentes = resultado.map((n) => n.idEvento).toSet();
    final idsProfesionalesNotificados = <String>{};

    for (final n in resultado) {
      if (n.tipoEvento == 'nuevo_profesional_pendiente' && !n.leida) {
        final idUsr = n.datos['id_usuario_profesional']?.toString().trim();
        final idProf = n.datos['id_profesional']?.toString().trim();
        if (idUsr != null && idUsr.isNotEmpty) {
          idsProfesionalesNotificados.add(idUsr);
        }
        if (idProf != null && idProf.isNotEmpty) {
          idsProfesionalesNotificados.add(idProf);
        }
      }
    }

    for (final adicional in widget.notificacionesAdicionales) {
      if (idsExistentes.contains(adicional.idEvento)) continue;
      if (adicional.idEvento.startsWith('local_prof_pendiente_')) {
        final idUsr = adicional.datos['id_usuario_profesional']
            ?.toString()
            .trim();
        final idProf = adicional.datos['id_profesional']?.toString().trim();
        final yaCubiertoPorServidor =
            (idUsr != null && idsProfesionalesNotificados.contains(idUsr)) ||
            (idProf != null && idsProfesionalesNotificados.contains(idProf));
        if (yaCubiertoPorServidor) continue;
      }
      resultado.add(adicional);
      idsExistentes.add(adicional.idEvento);
    }

    return resultado;
  }

  int get _noLeidasLocales => _notificaciones
      .where((n) => !n.leida && n.idEvento.startsWith('local_'))
      .length;

  int get _noLeidasRemotasEnLista => _notificaciones
      .where((n) => !n.leida && !n.idEvento.startsWith('local_'))
      .length;

  int get _totalNoLeidas =>
      (_conteoRemotoNoLeidas ?? _noLeidasRemotasEnLista) + _noLeidasLocales;

  int get _totalVisibles => _notificaciones.length;

  int get _totalLeidasVisibles => _notificaciones.where((n) => n.leida).length;

  int get _totalNoLeidasVisibles =>
      _notificaciones.where((n) => !n.leida).length;

  bool get _tieneRemotasVisibles =>
      _notificaciones.any((n) => !n.idEvento.startsWith('local_'));

  List<NotificacionSistema> get _notificacionesFiltradas {
    switch (_filtroActivo) {
      case _FiltroBandejaNotificaciones.todas:
        return _notificaciones;
      case _FiltroBandejaNotificaciones.leidas:
        return _notificaciones.where((n) => n.leida).toList(growable: false);
      case _FiltroBandejaNotificaciones.noLeidas:
        return _notificaciones.where((n) => !n.leida).toList(growable: false);
    }
  }

  Future<void> _cargarNotificaciones() async {
    setState(() {
      _estaCargando = true;
      _mensajeError = null;
    });
    try {
      final resultados = await Future.wait<dynamic>([
        widget.servicio.listarNotificacionesV2(
          limite: 30,
          incluirOcultas: false,
          offset: 0,
        ),
        widget.servicio.contarNoLeidas().catchError((_) => -1),
      ]);
      if (!mounted) return;
      final lista = resultados[0] as List<NotificacionSistema>;
      final conteoServidor = resultados[1] as int;
      final combinadas = _combinarConAdicionales(lista);
      setState(() {
        _notificaciones = combinadas;
        _conteoRemotoNoLeidas = conteoServidor >= 0
            ? conteoServidor
            : combinadas
                  .where((n) => !n.leida && !n.idEvento.startsWith('local_'))
                  .length;
      });
      widget.alCambiarNoLeidas?.call(_totalNoLeidas);
    } catch (_) {
      if (!mounted) return;
      if (widget.notificacionesAdicionales.isNotEmpty) {
        setState(() {
          _notificaciones = _combinarConAdicionales(
            const <NotificacionSistema>[],
          );
          _conteoRemotoNoLeidas = 0;
          _mensajeError = null;
        });
        widget.alCambiarNoLeidas?.call(_totalNoLeidas);
      } else {
        setState(() {
          _mensajeError = context.tr(
            'No se pudieron cargar tus notificaciones en este momento.',
            'Could not load your notifications right now.',
          );
        });
      }
    } finally {
      if (mounted) {
        setState(() => _estaCargando = false);
      }
    }
  }

  Future<void> _refrescarConteoServidor() async {
    if (!widget.servicio.estaDisponible) return;
    try {
      final conteo = await widget.servicio.contarNoLeidas();
      if (!mounted) return;
      setState(() => _conteoRemotoNoLeidas = conteo);
      widget.alCambiarNoLeidas?.call(_totalNoLeidas);
    } catch (_) {
      // Conserva el conteo actual ante un fallo transitorio de red.
    }
  }

  Future<void> _marcarTodasLeidas() async {
    final tieneRemotasSinLeer = _notificaciones.any(
      (n) => !n.leida && !n.idEvento.startsWith('local_'),
    );
    final respaldoLista = _notificaciones;
    final respaldoConteo = _conteoRemotoNoLeidas;

    setState(() {
      _notificaciones = _notificaciones
          .map((item) => item.copiarCon(leida: true))
          .toList(growable: false);
      _conteoRemotoNoLeidas = 0;
    });
    widget.alMarcarTodasLeidasLocal?.call();
    widget.alCambiarNoLeidas?.call(0);
    if (tieneRemotasSinLeer && widget.servicio.estaDisponible) {
      try {
        await widget.servicio.marcarTodasLeidas();
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _notificaciones = respaldoLista;
          _conteoRemotoNoLeidas = respaldoConteo;
        });
        widget.alCambiarNoLeidas?.call(_totalNoLeidas);
        AvisoTemporalBloom.mostrarError(
          context,
          mensaje: context.tr(
            'No se pudieron marcar todas como leídas. Inténtalo nuevamente.',
            'Could not mark all notifications as read. Please try again.',
          ),
        );
        return;
      }
    }
    if (!mounted) return;
    AvisoTemporalBloom.mostrarExito(
      context,
      mensaje: context.tr(
        'Todas las notificaciones fueron marcadas como leídas.',
        'All notifications were marked as read.',
      ),
    );
  }

  Future<void> _marcarUnaLeida(NotificacionSistema item) async {
    if (item.leida) return;
    final esLocal = item.idEvento.startsWith('local_');
    setState(() {
      _notificaciones = _notificaciones
          .map(
            (n) => n.idEvento == item.idEvento ? n.copiarCon(leida: true) : n,
          )
          .toList(growable: false);
      if (!esLocal &&
          _conteoRemotoNoLeidas != null &&
          _conteoRemotoNoLeidas! > 0) {
        _conteoRemotoNoLeidas = _conteoRemotoNoLeidas! - 1;
      }
    });
    widget.alCambiarNoLeidas?.call(_totalNoLeidas);
    if (esLocal) {
      widget.alMarcarUnaLeidaLocal?.call(item);
      return;
    }
    if (!widget.servicio.estaDisponible) return;
    try {
      await widget.servicio.marcarLeida(item.idEvento);
    } catch (_) {
      // No interrumpe la experiencia; el servidor sincronizara al recargar.
    }
  }

  Future<void> _ocultarNotificacion(NotificacionSistema item) async {
    if (_idsOcultando.contains(item.idEvento) ||
        item.idEvento.startsWith('local_') ||
        !widget.servicio.estaDisponible) {
      return;
    }

    setState(() => _idsOcultando.add(item.idEvento));
    try {
      await widget.servicio.ocultarNotificacion(item.idEvento);
      if (!mounted) return;
      final eraNoLeida = !item.leida;
      setState(() {
        _idsOcultando.remove(item.idEvento);
        _notificaciones = _notificaciones
            .where((n) => n.idEvento != item.idEvento)
            .toList(growable: false);
        if (eraNoLeida &&
            _conteoRemotoNoLeidas != null &&
            _conteoRemotoNoLeidas! > 0) {
          _conteoRemotoNoLeidas = _conteoRemotoNoLeidas! - 1;
        }
      });
      widget.alCambiarNoLeidas?.call(_totalNoLeidas);
      unawaited(_refrescarConteoServidor());
    } catch (_) {
      if (!mounted) return;
      setState(() => _idsOcultando.remove(item.idEvento));
      AvisoTemporalBloom.mostrarError(
        context,
        clave: const Key('avisoErrorOcultarNotificacion'),
        mensaje: context.tr(
          'No se pudo ocultar la notificación. Inténtalo nuevamente.',
          'Could not hide the notification. Please try again.',
        ),
      );
    }
  }

  Future<void> _vaciarTodasVisibles() async {
    if (_estaVaciando ||
        !_tieneRemotasVisibles ||
        !widget.servicio.estaDisponible) {
      return;
    }

    setState(() => _estaVaciando = true);
    try {
      await widget.servicio.vaciarNotificacionesVisibles();
      if (!mounted) return;
      setState(() {
        _estaVaciando = false;
        _notificaciones = _notificaciones
            .where((n) => n.idEvento.startsWith('local_'))
            .toList(growable: false);
        _conteoRemotoNoLeidas = 0;
      });
      widget.alCambiarNoLeidas?.call(_totalNoLeidas);
    } catch (_) {
      if (!mounted) return;
      setState(() => _estaVaciando = false);
      AvisoTemporalBloom.mostrarError(
        context,
        clave: const Key('avisoErrorVaciarNotificaciones'),
        mensaje: context.tr(
          'No se pudieron ocultar las notificaciones. Inténtalo nuevamente.',
          'Could not clear notifications. Please try again.',
        ),
      );
    }
  }

  void _abrirNotificacion(NotificacionSistema item) {
    unawaited(_marcarUnaLeida(item));
    Navigator.of(context).pop();
    widget.alSeleccionarNotificacion(item);
  }

  _TipoAccionTarjetaNotificacion _resolverAccionTarjeta(
    NotificacionSistema item,
  ) {
    final categoria = item.categoria.toLowerCase().trim();
    final tipoEvento = item.tipoEvento.toLowerCase().trim();
    final ruta = (item.datos['ruta']?.toString() ?? item.destino.ruta)
        .toLowerCase()
        .trim();

    if (categoria == 'calificar' || tipoEvento == 'cita_finalizada_calificar') {
      return _TipoAccionTarjetaNotificacion.calificar;
    }

    if (categoria == 'soporte' ||
        tipoEvento.startsWith('soporte_') ||
        ruta == 'reportes_admin' ||
        ruta == 'soporte_usuario') {
      return _TipoAccionTarjetaNotificacion.verReporte;
    }

    if (categoria.contains('mensaje') ||
        categoria.contains('chat') ||
        tipoEvento.contains('mensaje') ||
        tipoEvento.contains('chat') ||
        ruta.contains('mensaje') ||
        ruta.contains('chat')) {
      return _TipoAccionTarjetaNotificacion.abrirMensaje;
    }

    if ((item.citaId?.trim().isNotEmpty ?? false) ||
        const {
          'confirmada',
          'adelanto',
          'recordatorio',
          'cancelada',
        }.contains(categoria) ||
        tipoEvento.startsWith('cita_') ||
        tipoEvento.startsWith('adelanto_') ||
        tipoEvento.startsWith('recordatorio_') ||
        ruta.contains('cita') ||
        ruta == 'calificar_atencion') {
      return _TipoAccionTarjetaNotificacion.abrirCita;
    }

    return _TipoAccionTarjetaNotificacion.ninguna;
  }

  Future<void> _abrirHistorialCompleto() async {
    final navegador = Navigator.of(context);
    final servicio = widget.servicio;
    final alSeleccionar = widget.alSeleccionarNotificacion;
    if (navegador.canPop()) {
      navegador.pop();
    }
    if (!navegador.mounted) return;
    await HojaHistorialNotificaciones.mostrar(
      navegador.context,
      servicio: servicio,
      alSeleccionarNotificacion: alSeleccionar,
    );
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final listaFiltrada = _notificacionesFiltradas;

    return Container(
      key: const Key('hojaNotificacionesSistema'),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.78,
      ),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: paleta.colorBorde.withValues(alpha: 0.85)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _construirCabecera(paleta),
          if (!_estaCargando &&
              _mensajeError == null &&
              _notificaciones.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: _construirFiltrosRapidos(paleta),
            ),
          Divider(height: 1, color: paleta.colorBorde),
          if (_estaCargando)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: CircularProgressIndicator(color: paleta.colorPrincipal),
            )
          else if (_mensajeError != null)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _mensajeError!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: paleta.colorTextoSecundario,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const Key('botonReintentarNotificacionesSistema'),
                    onPressed: _cargarNotificaciones,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(context.tr('Reintentar', 'Retry')),
                  ),
                ],
              ),
            )
          else if (_notificaciones.isEmpty)
            _construirEstadoVacio(paleta)
          else if (listaFiltrada.isEmpty)
            _construirEstadoFiltroVacio(paleta)
          else
            Flexible(
              child: SingleChildScrollView(
                key: const Key('listaNotificacionesSistema'),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (
                      var indice = 0;
                      indice < listaFiltrada.length;
                      indice++
                    ) ...[
                      if (indice > 0) const SizedBox(height: 10),
                      _construirTarjetaNotificacion(
                        paleta,
                        listaFiltrada[indice],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          if (widget.mostrarAccesoHistorial &&
              widget.servicio.estaDisponible) ...[
            Divider(height: 1, color: paleta.colorBorde),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: TextButton(
                key: const Key('botonVerHistorialNotificaciones'),
                onPressed: () => unawaited(_abrirHistorialCompleto()),
                style: TextButton.styleFrom(
                  foregroundColor: paleta.colorTexto,
                  minimumSize: const Size(double.infinity, 44),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        context.tr(
                          'Ver historial de notificaciones',
                          'View notification history',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.arrow_forward_rounded, size: 16),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirCabecera(PaletaPsicobloom paleta) {
    final mostrarBotonLeidas = _totalNoLeidas > 0;
    final mostrarBotonVaciar =
        widget.habilitarOcultacion &&
        widget.servicio.estaDisponible &&
        _tieneRemotasVisibles;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 10),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                context.tr('Notificaciones', 'Notifications'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                  color: paleta.colorTexto,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          if (mostrarBotonLeidas) ...[
            OutlinedButton.icon(
              key: const Key('botonMarcarTodasNotificacionesSistemaLeidas'),
              onPressed: _estaVaciando ? null : _marcarTodasLeidas,
              style: OutlinedButton.styleFrom(
                foregroundColor: paleta.colorTexto,
                backgroundColor: paleta.colorSuperficie,
                side: BorderSide(color: paleta.colorBorde),
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.check_rounded, size: 14),
              label: Text(
                context.tr('Leídas', 'Read'),
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 5),
          ],
          if (mostrarBotonVaciar) ...[
            OutlinedButton.icon(
              key: const Key('botonVaciarTodasNotificaciones'),
              onPressed: _estaVaciando
                  ? null
                  : () => unawaited(_vaciarTodasVisibles()),
              style: OutlinedButton.styleFrom(
                foregroundColor: paleta.colorError,
                backgroundColor: paleta.colorFondoError,
                side: BorderSide(
                  color: paleta.colorError.withValues(alpha: 0.25),
                ),
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: _estaVaciando
                  ? SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: paleta.colorError,
                      ),
                    )
                  : const Icon(Icons.delete_outline_rounded, size: 14),
              label: Text(
                context.tr('Vaciar todo', 'Clear all'),
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 2),
          ],
          IconButton(
            key: const Key('botonCerrarHojaNotificacionesSistema'),
            tooltip: context.tr('Cerrar notificaciones', 'Close notifications'),
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            padding: EdgeInsets.zero,
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(
              Icons.close_rounded,
              size: 19,
              color: paleta.colorTextoSecundario,
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirFiltrosRapidos(PaletaPsicobloom paleta) {
    Widget opcion({
      required Key clave,
      required _FiltroBandejaNotificaciones filtro,
      required String etiqueta,
    }) {
      final activa = _filtroActivo == filtro;
      return Expanded(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: clave,
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(() => _filtroActivo = filtro),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              decoration: BoxDecoration(
                color: activa ? paleta.colorPrincipal : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Text(
                etiqueta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.2,
                  fontWeight: FontWeight.w700,
                  color: activa
                      ? paleta.colorSobrePrincipal
                      : paleta.colorTexto,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: paleta.colorLavanda.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          opcion(
            clave: const Key('filtroNotificacionesTodas'),
            filtro: _FiltroBandejaNotificaciones.todas,
            etiqueta: context.tr(
              'Todas ($_totalVisibles)',
              'All ($_totalVisibles)',
            ),
          ),
          opcion(
            clave: const Key('filtroNotificacionesLeidas'),
            filtro: _FiltroBandejaNotificaciones.leidas,
            etiqueta: context.tr(
              'Leídas ($_totalLeidasVisibles)',
              'Read ($_totalLeidasVisibles)',
            ),
          ),
          opcion(
            clave: const Key('filtroNotificacionesNoLeidas'),
            filtro: _FiltroBandejaNotificaciones.noLeidas,
            etiqueta: context.tr(
              'No leídas ($_totalNoLeidasVisibles)',
              'Unread ($_totalNoLeidasVisibles)',
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaNotificacion(
    PaletaPsicobloom paleta,
    NotificacionSistema item,
  ) {
    final estilo = EstiloCategoriaNotificacion.resolver(
      context,
      item.categoria,
      tipoEvento: item.tipoEvento,
    );
    final accion = _resolverAccionTarjeta(item);
    final textoVisible = item.detalleCompleto.trim().isNotEmpty
        ? item.detalleCompleto.trim()
        : item.cuerpo.trim();
    final ocultando = _idsOcultando.contains(item.idEvento);
    final puedeOcultar =
        widget.habilitarOcultacion &&
        widget.servicio.estaDisponible &&
        !item.idEvento.startsWith('local_');
    final fechaTexto = formatearFechaHoraNotificacionEcuador(
      item.creadoEn,
      textoRespaldo: context.tr('Reciente', 'Recent'),
    );

    return Semantics(
      button: true,
      label: '${item.tituloCorto}. $textoVisible',
      child: Material(
        color: item.leida
            ? paleta.colorFondo.withValues(alpha: 0.45)
            : paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: Key('itemNotificacionSistema_${item.idEvento}'),
          borderRadius: BorderRadius.circular(14),
          onTap: () => _abrirNotificacion(item),
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: item.leida
                    ? paleta.colorBorde
                    : estilo.colorAcento.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 10,
                  child: !item.leida
                      ? Container(
                          key: Key('puntoNoLeidaNotificacion_${item.idEvento}'),
                          width: 7,
                          height: 7,
                          margin: const EdgeInsets.only(top: 15),
                          decoration: BoxDecoration(
                            color: paleta.colorPrincipal,
                            shape: BoxShape.circle,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 4),
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: estilo.colorFondo,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    estilo.icono,
                    color: estilo.colorAcento,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              item.tituloCorto,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: item.leida
                                    ? FontWeight.w600
                                    : FontWeight.w800,
                                color: paleta.colorTexto,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            fechaTexto,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: paleta.colorTextoSecundario,
                            ),
                          ),
                          if (puedeOcultar) ...[
                            const SizedBox(width: 4),
                            SizedBox(
                              width: 24,
                              height: 22,
                              child: IconButton(
                                key: Key(
                                  'botonOcultarNotificacion_${item.idEvento}',
                                ),
                                tooltip: context.tr(
                                  'Ocultar notificación',
                                  'Hide notification',
                                ),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 24,
                                  minHeight: 22,
                                ),
                                onPressed: ocultando
                                    ? null
                                    : () =>
                                          unawaited(_ocultarNotificacion(item)),
                                icon: ocultando
                                    ? SizedBox(
                                        width: 12,
                                        height: 12,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 1.8,
                                          color: paleta.colorError,
                                        ),
                                      )
                                    : Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                        color: paleta.colorError,
                                      ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        textoVisible,
                        softWrap: true,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: paleta.colorTextoSecundario,
                          height: 1.32,
                        ),
                      ),
                      if (accion != _TipoAccionTarjetaNotificacion.ninguna) ...[
                        const SizedBox(height: 8),
                        if (accion == _TipoAccionTarjetaNotificacion.calificar)
                          OutlinedButton.icon(
                            key: Key(
                              'botonCalificarDesdeNotificacion_${item.idEvento}',
                            ),
                            onPressed: () => _abrirNotificacion(item),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: const Color(0xFFFEF9C3),
                              foregroundColor: const Color(0xFF854D0E),
                              side: const BorderSide(
                                color: Color(0xFFFACC15),
                                width: 1.1,
                              ),
                              minimumSize: const Size(0, 32),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 4,
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: const StadiumBorder(),
                            ),
                            icon: const Icon(
                              Icons.star_rounded,
                              size: 14,
                              color: Color(0xFFEAB308),
                            ),
                            label: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  context.tr('Calificar', 'Rate'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 13,
                                ),
                              ],
                            ),
                          )
                        else
                          InkWell(
                            key: Key(switch (accion) {
                              _TipoAccionTarjetaNotificacion.abrirMensaje =>
                                'botonAbrirMensajeNotificacion_${item.idEvento}',
                              _TipoAccionTarjetaNotificacion.verReporte =>
                                'botonVerReporteNotificacion_${item.idEvento}',
                              _ =>
                                'botonAbrirCitaNotificacion_${item.idEvento}',
                            }),
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => _abrirNotificacion(item),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Text(
                                switch (accion) {
                                  _TipoAccionTarjetaNotificacion.abrirMensaje =>
                                    context.tr(
                                      'Abrir mensaje →',
                                      'Open message →',
                                    ),
                                  _TipoAccionTarjetaNotificacion.verReporte =>
                                    context.tr(
                                      'Ver reporte →',
                                      'View report →',
                                    ),
                                  _ => context.tr(
                                    'Abrir cita →',
                                    'Open appointment →',
                                  ),
                                },
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: paleta.colorPrincipal,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _construirEstadoVacio(PaletaPsicobloom paleta) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: paleta.colorFondoExito,
                shape: BoxShape.circle,
                border: Border.all(
                  color: paleta.colorExito.withValues(alpha: 0.28),
                  width: 1.5,
                ),
              ),
              child: Icon(
                Icons.check_rounded,
                color: paleta.colorExito,
                size: 32,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            context.tr(
              'No tienes notificaciones nuevas',
              'No new notifications',
            ),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: paleta.colorPrincipalOscuro,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.descripcionSinNotificaciones == 'Cuando haya novedades sobre tus citas o cuenta aparecerán aquí.'
                ? context.tr(
                    'Cuando haya novedades sobre tus citas o cuenta aparecerán aquí.',
                    'Updates about your appointments or account will appear here.',
                  )
                : widget.descripcionSinNotificaciones,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: paleta.colorTextoSecundario,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirEstadoFiltroVacio(PaletaPsicobloom paleta) {
    final mensaje = _filtroActivo == _FiltroBandejaNotificaciones.noLeidas
        ? context.tr(
            'No tienes notificaciones sin leer',
            'You have no unread notifications',
          )
        : context.tr(
            'No tienes notificaciones leídas',
            'You have no read notifications',
          );
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.filter_list_off_rounded,
            size: 32,
            color: paleta.colorPrincipal,
          ),
          const SizedBox(height: 10),
          Text(
            mensaje,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: paleta.colorTexto,
            ),
          ),
        ],
      ),
    );
  }
}

class _PintorPicoPopoverNotificaciones extends CustomPainter {
  const _PintorPicoPopoverNotificaciones({
    required this.colorFondo,
    required this.colorBorde,
  });

  final Color colorFondo;
  final Color colorBorde;

  @override
  void paint(Canvas canvas, Size size) {
    final rutaRelleno = Path()
      ..moveTo(0, size.height)
      ..lineTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..close();

    final pinturaRelleno = Paint()
      ..color = colorFondo
      ..style = PaintingStyle.fill;
    canvas.drawPath(rutaRelleno, pinturaRelleno);

    final rutaBorde = Path()
      ..moveTo(0, size.height)
      ..lineTo(size.width / 2, 0)
      ..lineTo(size.width, size.height);

    final pinturaBorde = Paint()
      ..color = colorBorde.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawPath(rutaBorde, pinturaBorde);
  }

  @override
  bool shouldRepaint(covariant _PintorPicoPopoverNotificaciones oldDelegate) {
    return oldDelegate.colorFondo != colorFondo ||
        oldDelegate.colorBorde != colorBorde;
  }
}
