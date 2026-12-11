import 'package:flutter/material.dart';

import 'package:boom/modulos/profesional/modelos/cita_profesional.dart';
import 'package:boom/modulos/profesional/modelos/horario_disponibilidad.dart';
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
            ? 'Tu perfil profesional requiere ajustes'
            : 'Tu cuenta profesional está en revisión',
        descripcion: aprobacion == 'rechazado'
            ? 'Revisa tus datos profesionales en Perfil para completar la verificación.'
            : 'Mientras se valida tu perfil, puedes revisar tus datos y preparar tu agenda.',
        etiquetaTiempo: 'Cuenta',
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
    elementos.add(
      ElementoNotificacionProfesional(
        id: 'pendiente_${cita.idCita}',
        tipo: TipoNotificacionProfesional.solicitudPendiente,
        titulo: 'Nueva solicitud de ${cita.nombrePaciente}',
        descripcion:
            '${cita.fechaLegible} · ${cita.rangoHorarioTexto} (${cita.modalidadProfesional}). Toca para aceptar o rechazar.',
        etiquetaTiempo: cita.fechaIso == hoyIso ? 'Hoy' : cita.fechaLegible,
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
    elementos.add(
      ElementoNotificacionProfesional(
        id: 'confirmada_${cita.idCita}',
        tipo: TipoNotificacionProfesional.citaConfirmada,
        titulo: 'Cita confirmada con ${cita.nombrePaciente}',
        descripcion:
            '${cita.fechaLegible} · ${cita.rangoHorarioTexto} · ${cita.modalidadProfesional}.',
        etiquetaTiempo: cita.fechaIso == hoyIso ? 'Hoy' : cita.fechaLegible,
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
      const ElementoNotificacionProfesional(
        id: 'agenda_sin_turnos_futuros',
        tipo: TipoNotificacionProfesional.recordatorioAgenda,
        titulo: 'Publica tus próximos horarios',
        descripcion: 'Aún no tienes turnos libres próximos en tu agenda. Agrégalos manualmente o sube un archivo CSV/Excel.',
        etiquetaTiempo: 'Agenda',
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
    return SafeArea(
      top: false,
      child: Container(
        key: const Key('hojaNotificacionesProfesional'),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        decoration: const BoxDecoration(
          color: TemaPsicobloom.colorSuperficie,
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
                color: TemaPsicobloom.colorBorde,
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
                      color: TemaPsicobloom.colorLavanda.withValues(
                        alpha: 0.45,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ExcludeSemantics(
                      child: Icon(
                        _noLeidas > 0
                            ? Icons.notifications_active_rounded
                            : Icons.notifications_none_rounded,
                        color: TemaPsicobloom.colorPrincipalOscuro,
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
                          child: const Text(
                            'Notificaciones',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: TemaPsicobloom.colorPrincipalOscuro,
                            ),
                          ),
                        ),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _noLeidas == 0
                                ? 'Estás al día con tus avisos'
                                : _noLeidas == 1
                                ? '1 aviso pendiente de revisar'
                                : '$_noLeidas avisos pendientes de revisar',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: TemaPsicobloom.colorTextoSecundario,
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
                      label: const Text(
                        'Marcar leídas',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  IconButton(
                    key: const Key('botonCerrarHojaNotificacionesProfesional'),
                    tooltip: 'Cerrar notificaciones',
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
            const Divider(height: 1, color: TemaPsicobloom.colorBorde),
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
                          color: TemaPsicobloom.colorFondoExito,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: TemaPsicobloom.colorExito.withValues(
                              alpha: 0.28,
                            ),
                            width: 1.5,
                          ),
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          color: TemaPsicobloom.colorExito,
                          size: 32,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Todo está al día',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: TemaPsicobloom.colorPrincipalOscuro,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Cuando recibas nuevas solicitudes o tengas próximas sesiones confirmadas aparecerán aquí.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: TemaPsicobloom.colorTextoSecundario,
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
                  itemCount: _visibles.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, indice) {
                    final item = _visibles[indice];
                    final leida = _idsLeidos.contains(item.id);
                    final estilo = _obtenerEstilo(item.tipo);

                    return Dismissible(
                      key: Key('deslizarNotificacion_${item.id}'),
                      direction: DismissDirection.startToEnd,
                      onDismissed: (_) {
                        setState(() {
                          _idsLeidos.add(item.id);
                          _visibles.removeAt(indice);
                        });
                        widget.alMarcarLeida(item.id);
                      },
                      background: Container(
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.only(left: 18),
                        decoration: BoxDecoration(
                          color: TemaPsicobloom.colorFondoExito,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle_outline_rounded,
                              color: TemaPsicobloom.colorExito,
                              size: 20,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Marcar leída',
                              style: TextStyle(
                                color: TemaPsicobloom.colorExito,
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
                              ? TemaPsicobloom.colorFondo.withValues(alpha: 0.6)
                              : estilo.colorFondo,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            key: Key('itemNotificacionProfesional_${item.id}'),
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
                                      ? TemaPsicobloom.colorBorde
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
                                                  fontWeight: leida
                                                      ? FontWeight.w600
                                                      : FontWeight.bold,
                                                  color:
                                                      TemaPsicobloom.colorTexto,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            if (!leida)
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
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.white.withValues(
                                                  alpha: 0.85,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: Border.all(
                                                  color:
                                                      TemaPsicobloom.colorBorde,
                                                ),
                                              ),
                                              child: Text(
                                                item.etiquetaTiempo,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: TemaPsicobloom
                                                      .colorPrincipalOscuro,
                                                ),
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

  _EstiloItemNotificacion _obtenerEstilo(TipoNotificacionProfesional tipo) {
    switch (tipo) {
      case TipoNotificacionProfesional.solicitudPendiente:
        return const _EstiloItemNotificacion(
          icono: Icons.pending_actions_rounded,
          colorAcento: TemaPsicobloom.colorAdvertencia,
          colorFondo: TemaPsicobloom.colorFondoAdvertencia,
        );
      case TipoNotificacionProfesional.citaConfirmada:
        return const _EstiloItemNotificacion(
          icono: Icons.event_available_rounded,
          colorAcento: TemaPsicobloom.colorExito,
          colorFondo: TemaPsicobloom.colorFondoExito,
        );
      case TipoNotificacionProfesional.solicitudVencida:
        return const _EstiloItemNotificacion(
          icono: Icons.history_toggle_off_rounded,
          colorAcento: TemaPsicobloom.colorTextoSecundario,
          colorFondo: TemaPsicobloom.colorFondo,
        );
      case TipoNotificacionProfesional.citaCanceladaORechazada:
        return const _EstiloItemNotificacion(
          icono: Icons.event_busy_rounded,
          colorAcento: TemaPsicobloom.colorError,
          colorFondo: TemaPsicobloom.colorFondoError,
        );
      case TipoNotificacionProfesional.recordatorioAgenda:
        return const _EstiloItemNotificacion(
          icono: Icons.calendar_month_rounded,
          colorAcento: TemaPsicobloom.colorPrincipal,
          colorFondo: TemaPsicobloom.colorFondoInformacion,
        );
      case TipoNotificacionProfesional.estadoCuenta:
        return const _EstiloItemNotificacion(
          icono: Icons.verified_user_rounded,
          colorAcento: TemaPsicobloom.colorPrincipalOscuro,
          colorFondo: TemaPsicobloom.colorFondoInformacion,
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
