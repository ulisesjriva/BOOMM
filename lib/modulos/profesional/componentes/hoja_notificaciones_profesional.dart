import 'package:flutter/material.dart';

import 'package:boom/modulos/profesional/modelos/cita_profesional.dart';
import 'package:boom/modulos/profesional/modelos/horario_disponibilidad.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Destino de navegacion asociado a una notificacion del profesional.
enum DestinoNotificacionProfesional {
  solicitudesPendientes,
  solicitudesConfirmadas,
  solicitudesRechazadas,
  calendarioInicioFecha,
  agenda,
  perfil,
}

/// Categoria visual de cada notificacion en el centro de avisos del profesional.
enum TipoNotificacionProfesional {
  solicitudPendiente,
  citaConfirmada,
  solicitudVencida,
  citaCanceladaORechazada,
  recordatorioAgenda,
  estadoCuenta,
}

/// Modelo de una notificacion real construida a partir del estado del profesional.
class ElementoNotificacionProfesional {
  const ElementoNotificacionProfesional({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.descripcion,
    required this.etiquetaTiempo,
    required this.destino,
    this.fechaDestino,
  });

  final String id;
  final TipoNotificacionProfesional tipo;
  final String titulo;
  final String descripcion;
  final String etiquetaTiempo;
  final DestinoNotificacionProfesional destino;
  final DateTime? fechaDestino;
}

/// Construye la lista real de notificaciones del profesional a partir de sus
/// citas, horarios publicados y estado de cuenta.
List<ElementoNotificacionProfesional> construirNotificacionesProfesional({
  required List<CitaProfesional> citas,
  required List<HorarioDisponibilidad> horarios,
  required String aprobacion,
  required DateTime ahoraEnEcuador,
  required DateTime ahoraUtc,
}) {
  final elementos = <ElementoNotificacionProfesional>[];
  final hoySoloDia = HorarioDisponibilidad.normalizarFechaSoloDia(
    ahoraEnEcuador,
  );
  final hoyIso = HorarioDisponibilidad.formatearFechaIso(hoySoloDia);

  // 1. Estado de cuenta cuando aun no esta aprobada.
  if (aprobacion != 'aprobado') {
    elementos.add(
      ElementoNotificacionProfesional(
        id: 'cuenta_$aprobacion',
        tipo: TipoNotificacionProfesional.estadoCuenta,
        titulo: aprobacion == 'rechazado'
            ? TraduccionesPsicobloom.tr(
                'Tu perfil profesional requiere ajustes',
                'Your professional profile needs updates',
              )
            : TraduccionesPsicobloom.tr(
                'Tu cuenta profesional está en revisión',
                'Your professional account is under review',
              ),
        descripcion: aprobacion == 'rechazado'
            ? TraduccionesPsicobloom.tr(
                'Revisa tus datos profesionales en Perfil para completar la verificación.',
                'Review your professional details in Profile to complete verification.',
              )
            : TraduccionesPsicobloom.tr(
                'Mientras se valida tu perfil, puedes revisar tus datos y preparar tu agenda.',
                'While your profile is being verified, you can review your info and prepare your schedule.',
              ),
        etiquetaTiempo: TraduccionesPsicobloom.tr('Cuenta', 'Account'),
        destino: DestinoNotificacionProfesional.perfil,
      ),
    );
  }

  // 2. Solicitudes pendientes vigentes (requieren respuesta).
  final pendientesVigentes =
      citas
          .where(
            (c) =>
                c.esPendiente &&
                HorarioDisponibilidad.esIntervaloEnFuturoEcuador(
                  fecha: c.fecha,
                  horaInicio: c.horaInicio,
                  referenciaUtc: ahoraUtc,
                ),
          )
          .toList()
        ..sort((a, b) {
          final cmp = a.fechaIso.compareTo(b.fechaIso);
          if (cmp != 0) return cmp;
          return a.minutosInicio.compareTo(b.minutosInicio);
        });

  for (final cita in pendientesVigentes) {
    final modalidad = TraduccionesPsicobloom.etiquetaModalidad(
      cita.modalidadProfesional,
    );
    elementos.add(
      ElementoNotificacionProfesional(
        id: 'pendiente_${cita.idCita}',
        tipo: TipoNotificacionProfesional.solicitudPendiente,
        titulo: TraduccionesPsicobloom.tr(
          'Nueva solicitud de ${cita.nombrePaciente}',
          'New request from ${cita.nombrePaciente}',
        ),
        descripcion: TraduccionesPsicobloom.tr(
          '${cita.fechaLegible} · ${cita.rangoHorarioTexto} ($modalidad). Toca para aceptar o rechazar.',
          '${cita.fechaLegible} · ${cita.rangoHorarioTexto} ($modalidad). Tap to accept or decline.',
        ),
        etiquetaTiempo: cita.fechaIso == hoyIso
            ? TraduccionesPsicobloom.tr('Hoy', 'Today')
            : cita.fechaLegible,
        destino: DestinoNotificacionProfesional.solicitudesPendientes,
      ),
    );
  }

  // 3. Proximas citas confirmadas (de hoy en adelante).
  final confirmadasProximas =
      citas
          .where(
            (c) =>
                c.esConfirmada &&
                HorarioDisponibilidad.esIntervaloEnFuturoEcuador(
                  fecha: c.fecha,
                  horaInicio: c.horaFin,
                  referenciaUtc: ahoraUtc,
                ),
          )
          .toList()
        ..sort((a, b) {
          final cmp = a.fechaIso.compareTo(b.fechaIso);
          if (cmp != 0) return cmp;
          return a.minutosInicio.compareTo(b.minutosInicio);
        });

  for (final cita in confirmadasProximas.take(5)) {
    final modalidad = TraduccionesPsicobloom.etiquetaModalidad(
      cita.modalidadProfesional,
    );
    elementos.add(
      ElementoNotificacionProfesional(
        id: 'confirmada_${cita.idCita}',
        tipo: TipoNotificacionProfesional.citaConfirmada,
        titulo: TraduccionesPsicobloom.tr(
          'Cita confirmada con ${cita.nombrePaciente}',
          'Confirmed appointment with ${cita.nombrePaciente}',
        ),
        descripcion:
            '${cita.fechaLegible} · ${cita.rangoHorarioTexto} · $modalidad.',
        etiquetaTiempo: cita.fechaIso == hoyIso
            ? TraduccionesPsicobloom.tr('Hoy', 'Today')
            : cita.fechaLegible,
        destino: DestinoNotificacionProfesional.calendarioInicioFecha,
        fechaDestino: HorarioDisponibilidad.normalizarFechaSoloDia(cita.fecha),
      ),
    );
  }

  // 4. Solicitudes pendientes ya vencidas (pueden limpiarse).
  final pendientesVencidas = citas
      .where(
        (c) =>
            c.esPendiente &&
            !HorarioDisponibilidad.esIntervaloEnFuturoEcuador(
              fecha: c.fecha,
              horaInicio: c.horaInicio,
              referenciaUtc: ahoraUtc,
            ),
      )
      .toList();

  if (pendientesVencidas.isNotEmpty) {
    final total = pendientesVencidas.length;
    elementos.add(
      ElementoNotificacionProfesional(
        id: 'vencidas_$total',
        tipo: TipoNotificacionProfesional.solicitudVencida,
        titulo: total == 1
            ? '1 solicitud vencida sin responder'
            : '$total solicitudes vencidas sin responder',
        descripcion: 'Puedes revisarlas o quitarlas de tu bandeja de Solicitudes para mantenerla organizada.',
        etiquetaTiempo: 'Bandeja',
        destino: DestinoNotificacionProfesional.solicitudesPendientes,
      ),
    );
  }

  // 5. Citas canceladas o rechazadas recientes (hasta 3).
  final canceladasORechazadas =
      citas.where((c) => c.esCancelada || c.esRechazada).toList()
        ..sort((a, b) => b.fechaIso.compareTo(a.fechaIso));

  for (final cita in canceladasORechazadas.take(3)) {
    final esCancelada = cita.esCancelada;
    elementos.add(
      ElementoNotificacionProfesional(
        id: 'registro_${cita.estado}_${cita.idCita}',
        tipo: TipoNotificacionProfesional.citaCanceladaORechazada,
        titulo: esCancelada
            ? 'Cita cancelada · ${cita.nombrePaciente}'
            : 'Solicitud rechazada · ${cita.nombrePaciente}',
        descripcion: '${cita.fechaLegible} · ${cita.rangoHorarioTexto}.',
        etiquetaTiempo: esCancelada ? 'Cancelada' : 'Rechazada',
        destino: DestinoNotificacionProfesional.solicitudesRechazadas,
      ),
    );
  }

  // 6. Recordatorio util si el profesional aprobado no tiene turnos libres futuros.
  final tieneHorariosFuturos = horarios.any(
    (h) =>
        h.esDisponible &&
        HorarioDisponibilidad.esIntervaloEnFuturoEcuador(
          fecha: h.fecha,
          horaInicio: h.horaInicio,
          referenciaUtc: ahoraUtc,
        ),
  );
  if (aprobacion == 'aprobado' && !tieneHorariosFuturos) {
    elementos.add(
      ElementoNotificacionProfesional(
        id: 'agenda_sin_turnos_futuros',
        tipo: TipoNotificacionProfesional.recordatorioAgenda,
        titulo: TraduccionesPsicobloom.tr(
          'Publica tus próximos horarios',
          'Publish your upcoming availability',
        ),
        descripcion: TraduccionesPsicobloom.tr(
          'Aún no tienes turnos libres próximos en tu agenda. Agrégalos manualmente o sube un archivo CSV/Excel.',
          'You have no upcoming open slots in your schedule yet. Add them manually or upload a CSV/Excel file.',
        ),
        etiquetaTiempo: TraduccionesPsicobloom.tr('Agenda', 'Schedule'),
        destino: DestinoNotificacionProfesional.agenda,
      ),
    );
  }

  return elementos;
}

/// Hoja modal interactiva de notificaciones reales para el rol profesional.
class HojaNotificacionesProfesional extends StatefulWidget {
  const HojaNotificacionesProfesional({
    super.key,
    required this.notificaciones,
    required this.idsLeidosIniciales,
    required this.alMarcarLeida,
    required this.alMarcarTodasLeidas,
    required this.alSeleccionarNotificacion,
  });

  final List<ElementoNotificacionProfesional> notificaciones;
  final Set<String> idsLeidosIniciales;
  final ValueChanged<String> alMarcarLeida;
  final VoidCallback alMarcarTodasLeidas;
  final ValueChanged<ElementoNotificacionProfesional> alSeleccionarNotificacion;

  @override
  State<HojaNotificacionesProfesional> createState() =>
      _HojaNotificacionesProfesionalState();
}

class _HojaNotificacionesProfesionalState
    extends State<HojaNotificacionesProfesional> {
  late Set<String> _idsLeidos;
  late List<ElementoNotificacionProfesional> _visibles;

  @override
  void initState() {
    super.initState();
    _idsLeidos = Set<String>.from(widget.idsLeidosIniciales);
    _visibles = List<ElementoNotificacionProfesional>.from(
      widget.notificaciones,
    );
  }

  int get _noLeidas =>
      _visibles.where((n) => !_idsLeidos.contains(n.id)).length;

  void _marcarTodas() {
    setState(() {
      for (final item in _visibles) {
        _idsLeidos.add(item.id);
      }
    });
    widget.alMarcarTodasLeidas();
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return Container(
      key: const Key('hojaNotificacionesProfesional'),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: paleta.colorBorde.withValues(alpha: 0.85)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: context.paleta.colorLavanda.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ExcludeSemantics(
                    child: Icon(
                      _noLeidas > 0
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
                          _noLeidas == 0
                              ? context.tr(
                                  'Estás al día con tus avisos',
                                  'You are all caught up',
                                )
                              : _noLeidas == 1
                              ? context.tr(
                                  '1 aviso pendiente de revisar',
                                  '1 unread alert to review',
                                )
                              : context.tr(
                                  '$_noLeidas avisos pendientes de revisar',
                                  '$_noLeidas unread alerts to review',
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
                if (_noLeidas > 0)
                  TextButton.icon(
                    key: const Key('botonMarcarNotificacionesLeidas'),
                    onPressed: _marcarTodas,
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
                  key: const Key('botonCerrarHojaNotificacionesProfesional'),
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
          if (_visibles.isEmpty)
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
                    context.tr('Todo está al día', 'All caught up'),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: context.paleta.colorPrincipalOscuro,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.tr(
                      'Cuando recibas nuevas solicitudes o tengas próximas sesiones confirmadas aparecerán aquí.',
                      'When you receive new requests or have upcoming confirmed sessions, they will appear here.',
                    ),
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
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (
                      var indice = 0;
                      indice < _visibles.length;
                      indice++
                    ) ...[
                      if (indice > 0) const SizedBox(height: 10),
                      Builder(
                        builder: (context) {
                          final item = _visibles[indice];
                          final leida = _idsLeidos.contains(item.id);
                          final estilo = _obtenerEstilo(item.tipo);

                          return Dismissible(
                            key: Key('deslizarNotificacion_${item.id}'),
                            direction: DismissDirection.startToEnd,
                            onDismissed: (_) {
                              setState(() {
                                _idsLeidos.add(item.id);
                                _visibles.removeWhere((e) => e.id == item.id);
                              });
                              widget.alMarcarLeida(item.id);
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
                              label: '${item.titulo}. ${item.descripcion}',
                              child: Material(
                                color: leida
                                    ? context.paleta.colorFondo.withValues(
                                        alpha: 0.6,
                                      )
                                    : estilo.colorFondo,
                                borderRadius: BorderRadius.circular(14),
                                child: InkWell(
                                  key: Key(
                                    'itemNotificacionProfesional_${item.id}',
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () {
                                    widget.alMarcarLeida(item.id);
                                    Navigator.of(context).pop();
                                    widget.alSeleccionarNotificacion(item);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(13),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: leida
                                            ? context.paleta.colorBorde
                                            : estilo.colorAcento.withValues(
                                                alpha: 0.35,
                                              ),
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 36,
                                          height: 36,
                                          decoration: BoxDecoration(
                                            color: estilo.colorAcento
                                                .withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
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
                                                        fontWeight: leida
                                                            ? FontWeight.w600
                                                            : FontWeight.bold,
                                                        color: context
                                                            .paleta
                                                            .colorTexto,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  if (!leida)
                                                    Container(
                                                      width: 8,
                                                      height: 8,
                                                      decoration: BoxDecoration(
                                                        color:
                                                            estilo.colorAcento,
                                                        shape: BoxShape.circle,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                item.descripcion,
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  color: TemaPsicobloom
                                                      .colorTextoSecundario,
                                                  height: 1.32,
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Flexible(
                                                    child: Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 8,
                                                            vertical: 2,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: Colors.white
                                                            .withValues(
                                                              alpha: 0.85,
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              8,
                                                            ),
                                                        border: Border.all(
                                                          color: context
                                                              .paleta
                                                              .colorBorde,
                                                        ),
                                                      ),
                                                      child: Text(
                                                        item.etiquetaTiempo,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: TemaPsicobloom
                                                              .colorPrincipalOscuro,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 4),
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
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  _EstiloItemNotificacion _obtenerEstilo(TipoNotificacionProfesional tipo) {
    switch (tipo) {
      case TipoNotificacionProfesional.solicitudPendiente:
        return _EstiloItemNotificacion(
          icono: Icons.pending_actions_rounded,
          colorAcento: context.paleta.colorAdvertencia,
          colorFondo: context.paleta.colorFondoAdvertencia,
        );
      case TipoNotificacionProfesional.citaConfirmada:
        return _EstiloItemNotificacion(
          icono: Icons.event_available_rounded,
          colorAcento: context.paleta.colorExito,
          colorFondo: context.paleta.colorFondoExito,
        );
      case TipoNotificacionProfesional.solicitudVencida:
        return _EstiloItemNotificacion(
          icono: Icons.history_toggle_off_rounded,
          colorAcento: context.paleta.colorTextoSecundario,
          colorFondo: context.paleta.colorFondo,
        );
      case TipoNotificacionProfesional.citaCanceladaORechazada:
        return _EstiloItemNotificacion(
          icono: Icons.event_busy_rounded,
          colorAcento: context.paleta.colorError,
          colorFondo: context.paleta.colorFondoError,
        );
      case TipoNotificacionProfesional.recordatorioAgenda:
        return _EstiloItemNotificacion(
          icono: Icons.calendar_month_rounded,
          colorAcento: context.paleta.colorPrincipal,
          colorFondo: context.paleta.colorFondoInformacion,
        );
      case TipoNotificacionProfesional.estadoCuenta:
        return _EstiloItemNotificacion(
          icono: Icons.verified_user_rounded,
          colorAcento: context.paleta.colorPrincipalOscuro,
          colorFondo: context.paleta.colorFondoInformacion,
        );
    }
  }
}

class _EstiloItemNotificacion {
  const _EstiloItemNotificacion({
    required this.icono,
    required this.colorAcento,
    required this.colorFondo,
  });

  final IconData icono;
  final Color colorAcento;
  final Color colorFondo;
}
