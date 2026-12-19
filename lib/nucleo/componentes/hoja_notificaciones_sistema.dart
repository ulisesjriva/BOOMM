import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/nucleo/componentes/notificacion_flotante_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Hoja modal interactiva para consultar y gestionar el historial real de
/// notificaciones del usuario (Paciente, Administrador o cualquier rol) con
/// marcado individual deslizando a la derecha, lectura masiva y navegacion.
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
  });

  @override
  State<HojaNotificacionesSistema> createState() =>
      _HojaNotificacionesSistemaState();
}

class _HojaNotificacionesSistemaState extends State<HojaNotificacionesSistema> {
  List<NotificacionSistema> _notificaciones = const <NotificacionSistema>[];
  bool _estaCargando = true;
  String? _mensajeError;

  @override
  void initState() {
    super.initState();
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

  int get _totalNoLeidas => _notificaciones.where((n) => !n.leida).length;

  Future<void> _cargarNotificaciones() async {
    setState(() {
      _estaCargando = true;
      _mensajeError = null;
    });
    try {
      final lista = await widget.servicio.listarNotificaciones();
      if (!mounted) return;
      setState(() => _notificaciones = _combinarConAdicionales(lista));
      widget.alCambiarNoLeidas?.call(_totalNoLeidas);
    } catch (_) {
      if (!mounted) return;
      if (widget.notificacionesAdicionales.isNotEmpty) {
        setState(() {
          _notificaciones = _combinarConAdicionales(
            const <NotificacionSistema>[],
          );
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

  Future<void> _marcarTodasLeidas() async {
    final tieneRemotasSinLeer = _notificaciones.any(
      (n) => !n.leida && !n.idEvento.startsWith('local_'),
    );
    setState(() {
      _notificaciones = _notificaciones
          .map((item) => item.copiarCon(leida: true))
          .toList(growable: false);
    });
    widget.alMarcarTodasLeidasLocal?.call();
    widget.alCambiarNoLeidas?.call(0);
    if (tieneRemotasSinLeer && widget.servicio.estaDisponible) {
      try {
        await widget.servicio.marcarTodasLeidas();
      } catch (_) {}
    }
    if (!mounted) return;
    NotificacionFlotanteBloom.mostrar(
      context,
      mensaje: context.tr(
        'Todas las notificaciones fueron marcadas como leídas.',
        'All notifications were marked as read.',
      ),
      tipo: TipoNotificacionFlotante.exito,
    );
  }

  Future<void> _marcarUnaLeida(NotificacionSistema item) async {
    setState(() {
      _notificaciones = _notificaciones
          .map(
            (n) => n.idEvento == item.idEvento ? n.copiarCon(leida: true) : n,
          )
          .toList(growable: false);
    });
    widget.alCambiarNoLeidas?.call(_totalNoLeidas);
    if (item.idEvento.startsWith('local_')) {
      widget.alMarcarUnaLeidaLocal?.call(item);
      return;
    }
    if (!widget.servicio.estaDisponible) return;
    try {
      await widget.servicio.marcarLeida(item.idEvento);
    } catch (_) {}
  }

  String _formatearFechaCorta(DateTime? fecha) {
    if (fecha == null) return context.tr('Reciente', 'Recent');
    final dia = fecha.day.toString().padLeft(2, '0');
    final mes = fecha.month.toString().padLeft(2, '0');
    final hora = fecha.hour.toString().padLeft(2, '0');
    final minuto = fecha.minute.toString().padLeft(2, '0');
    return '$dia/$mes · $hora:$minuto';
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        key: const Key('hojaNotificacionesSistema'),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        decoration: BoxDecoration(
          color: context.paleta.colorSuperficie,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: context.paleta.colorBorde,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: context.paleta.colorLavanda.withValues(
                        alpha: 0.45,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ExcludeSemantics(
                      child: Icon(
                        _totalNoLeidas > 0
                            ? Icons.notifications_active_rounded
                            : Icons.notifications_none_rounded,
                        color: context.paleta.colorPrincipalOscuro,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            context.tr('Notificaciones', 'Notifications'),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: context.paleta.colorPrincipalOscuro,
                            ),
                          ),
                        ),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _totalNoLeidas == 0
                                ? (widget.subtituloSinPendientes ==
                                          'Estás al día con tus avisos'
                                      ? context.tr(
                                          'Estás al día con tus avisos',
                                          'You are all caught up',
                                        )
                                      : widget.subtituloSinPendientes)
                                : _totalNoLeidas == 1
                                ? context.tr(
                                    '1 aviso sin leer',
                                    '1 unread alert',
                                  )
                                : context.tr(
                                    '$_totalNoLeidas avisos sin leer',
                                    '$_totalNoLeidas unread alerts',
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
                  if (_totalNoLeidas > 0)
                    TextButton.icon(
                      key: const Key(
                        'botonMarcarTodasNotificacionesSistemaLeidas',
                      ),
                      onPressed: _marcarTodasLeidas,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      icon: const Icon(Icons.check_rounded, size: 16),
                      label: Text(
                        context.tr('Marcar leídas', 'Mark read'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  IconButton(
                    key: const Key('botonCerrarHojaNotificacionesSistema'),
                    tooltip: context.tr(
                      'Cerrar notificaciones',
                      'Close notifications',
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: context.paleta.colorBorde),
            if (_estaCargando)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 36),
                child: CircularProgressIndicator(
                  color: context.paleta.colorPrincipal,
                ),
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
                        color: context.paleta.colorTextoSecundario,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _cargarNotificaciones,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(context.tr('Reintentar', 'Retry')),
                    ),
                  ],
                ),
              )
            else if (_notificaciones.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: Container(
                        width: 62,
                        height: 62,
                        decoration: BoxDecoration(
                          color: context.paleta.colorFondoExito,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: context.paleta.colorExito.withValues(
                              alpha: 0.28,
                            ),
                            width: 1.5,
                          ),
                        ),
                        child: Icon(
                          Icons.check_rounded,
                          color: context.paleta.colorExito,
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
                        color: context.paleta.colorPrincipalOscuro,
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
                        color: context.paleta.colorTextoSecundario,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                  itemCount: _notificaciones.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, indice) {
                    final item = _notificaciones[indice];
                    final estilo = _estiloPorTipo(item.tipoEvento);

                    return Dismissible(
                      key: Key('deslizarNotificacionSistema_${item.idEvento}'),
                      direction: DismissDirection.startToEnd,
                      onDismissed: (_) {
                        setState(() {
                          _notificaciones = List<NotificacionSistema>.from(
                            _notificaciones,
                          )..removeAt(indice);
                        });
                        widget.alCambiarNoLeidas?.call(_totalNoLeidas);
                        if (item.idEvento.startsWith('local_')) {
                          widget.alMarcarUnaLeidaLocal?.call(item);
                        } else if (widget.servicio.estaDisponible) {
                          unawaited(widget.servicio.marcarLeida(item.idEvento));
                        }
                      },
                      background: Container(
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.only(left: 18),
                        decoration: BoxDecoration(
                          color: context.paleta.colorFondoExito,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle_outline_rounded,
                              color: context.paleta.colorExito,
                              size: 20,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Marcar leída',
                              style: TextStyle(
                                color: context.paleta.colorExito,
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      child: Semantics(
                        button: true,
                        label: '${item.titulo}. ${item.cuerpo}',
                        child: Material(
                          color: item.leida
                              ? context.paleta.colorFondo.withValues(alpha: 0.6)
                              : estilo.colorFondo,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            key: Key(
                              'itemNotificacionSistema_${item.idEvento}',
                            ),
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              unawaited(_marcarUnaLeida(item));
                              Navigator.of(context).pop();
                              widget.alSeleccionarNotificacion(item);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(13),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: item.leida
                                      ? context.paleta.colorBorde
                                      : estilo.colorAcento.withValues(
                                          alpha: 0.35,
                                        ),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: estilo.colorAcento.withValues(
                                        alpha: 0.14,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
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
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                item.titulo,
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: item.leida
                                                      ? FontWeight.w600
                                                      : FontWeight.bold,
                                                  color:
                                                      context.paleta.colorTexto,
                                                ),
                                              ),
                                            ),
                                            if (!item.leida)
                                              Container(
                                                width: 8,
                                                height: 8,
                                                decoration: BoxDecoration(
                                                  color: estilo.colorAcento,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          item.cuerpo,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: TemaPsicobloom
                                                .colorTextoSecundario,
                                            height: 1.32,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            Text(
                                              _formatearFechaCorta(
                                                item.creadoEn,
                                              ),
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: TemaPsicobloom
                                                    .colorPrincipalOscuro,
                                              ),
                                            ),
                                            const Spacer(),
                                            const Icon(
                                              Icons.chevron_right_rounded,
                                              size: 18,
                                              color: TemaPsicobloom
                                                  .colorTextoSecundario,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  _EstiloNotificacionSistema _estiloPorTipo(String tipoEvento) {
    switch (tipoEvento) {
      case 'cita_confirmada':
        return _EstiloNotificacionSistema(
          icono: Icons.event_available_rounded,
          colorAcento: context.paleta.colorExito,
          colorFondo: context.paleta.colorFondoExito,
        );
      case 'resultado_revision_profesional':
        return _EstiloNotificacionSistema(
          icono: Icons.verified_user_rounded,
          colorAcento: context.paleta.colorExito,
          colorFondo: context.paleta.colorFondoExito,
        );
      case 'cita_rechazada':
        return _EstiloNotificacionSistema(
          icono: Icons.event_busy_rounded,
          colorAcento: context.paleta.colorError,
          colorFondo: context.paleta.colorFondoError,
        );
      case 'cambio_estado_cuenta':
        return _EstiloNotificacionSistema(
          icono: Icons.manage_accounts_rounded,
          colorAcento: context.paleta.colorError,
          colorFondo: context.paleta.colorFondoError,
        );
      case 'alerta_moderacion':
        return _EstiloNotificacionSistema(
          icono: Icons.gpp_maybe_rounded,
          colorAcento: context.paleta.colorError,
          colorFondo: context.paleta.colorFondoError,
        );
      case 'auditoria_estado_cuenta':
        return _EstiloNotificacionSistema(
          icono: Icons.fact_check_rounded,
          colorAcento: context.paleta.colorPrincipal,
          colorFondo: context.paleta.colorFondoInformacion,
        );
      case 'nuevo_profesional_pendiente':
        return _EstiloNotificacionSistema(
          icono: Icons.person_add_alt_1_rounded,
          colorAcento: context.paleta.colorAdvertencia,
          colorFondo: context.paleta.colorFondoAdvertencia,
        );
      case 'resumen_diario_admin':
        return _EstiloNotificacionSistema(
          icono: Icons.insights_rounded,
          colorAcento: context.paleta.colorPrincipal,
          colorFondo: context.paleta.colorFondoInformacion,
        );
      case 'recordatorio_cita_24h':
      case 'recordatorio_cita_1h':
        return _EstiloNotificacionSistema(
          icono: Icons.schedule_rounded,
          colorAcento: context.paleta.colorAdvertencia,
          colorFondo: context.paleta.colorFondoAdvertencia,
        );
      default:
        return _EstiloNotificacionSistema(
          icono: Icons.notifications_outlined,
          colorAcento: context.paleta.colorPrincipal,
          colorFondo: context.paleta.colorFondoInformacion,
        );
    }
  }
}

class _EstiloNotificacionSistema {
  const _EstiloNotificacionSistema({
    required this.icono,
    required this.colorAcento,
    required this.colorFondo,
  });

  final IconData icono;
  final Color colorAcento;
  final Color colorFondo;
}
