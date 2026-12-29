import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Estilo visual compartido para una categoria de notificacion.
class EstiloCategoriaNotificacion {
  const EstiloCategoriaNotificacion({
    required this.icono,
    required this.colorAcento,
    required this.colorFondo,
  });

  final IconData icono;
  final Color colorAcento;
  final Color colorFondo;

  /// Resuelve icono y colores segun la categoria recibida desde Supabase v2.
  /// Ante categorias desconocidas, devuelve un estilo generico sin fallar.
  static EstiloCategoriaNotificacion resolver(
    BuildContext context,
    String categoria, {
    String? tipoEvento,
  }) {
    final paleta = context.paleta;
    final cat = categoria.trim().toLowerCase();
    final tipo = (tipoEvento ?? '').trim().toLowerCase();

    if (cat == 'calificar' || tipo == 'cita_finalizada_calificar') {
      return const EstiloCategoriaNotificacion(
        icono: Icons.star_rounded,
        colorAcento: Color(0xFFEAB308),
        colorFondo: Color(0xFFFEF9C3),
      );
    }
    if (cat == 'adelanto' || tipo.startsWith('adelanto_')) {
      return EstiloCategoriaNotificacion(
        icono: Icons.credit_card_rounded,
        colorAcento: paleta.colorExito,
        colorFondo: paleta.colorFondoExito,
      );
    }
    if (cat == 'confirmada' || tipo == 'cita_confirmada') {
      return EstiloCategoriaNotificacion(
        icono: Icons.calendar_today_outlined,
        colorAcento: paleta.colorPrincipal,
        colorFondo: paleta.colorLavanda,
      );
    }
    if (cat == 'recordatorio' || tipo.contains('recordatorio')) {
      return EstiloCategoriaNotificacion(
        icono: Icons.schedule_rounded,
        colorAcento: paleta.colorAdvertencia,
        colorFondo: paleta.colorFondoAdvertencia,
      );
    }
    if (cat == 'cancelada' ||
        tipo.contains('cancel') ||
        tipo == 'cita_rechazada') {
      return EstiloCategoriaNotificacion(
        icono: Icons.event_busy_rounded,
        colorAcento: paleta.colorError,
        colorFondo: paleta.colorFondoError,
      );
    }
    if (cat == 'soporte' || tipo.contains('soporte')) {
      return EstiloCategoriaNotificacion(
        icono: Icons.support_agent_rounded,
        colorAcento: paleta.colorInformacion,
        colorFondo: paleta.colorFondoInformacion,
      );
    }
    if (tipo == 'resultado_revision_profesional') {
      return EstiloCategoriaNotificacion(
        icono: Icons.verified_user_rounded,
        colorAcento: paleta.colorExito,
        colorFondo: paleta.colorFondoExito,
      );
    }
    if (tipo == 'cambio_estado_cuenta') {
      return EstiloCategoriaNotificacion(
        icono: Icons.manage_accounts_rounded,
        colorAcento: paleta.colorError,
        colorFondo: paleta.colorFondoError,
      );
    }
    if (tipo == 'alerta_moderacion') {
      return EstiloCategoriaNotificacion(
        icono: Icons.gpp_maybe_rounded,
        colorAcento: paleta.colorError,
        colorFondo: paleta.colorFondoError,
      );
    }
    if (tipo == 'auditoria_estado_cuenta') {
      return EstiloCategoriaNotificacion(
        icono: Icons.fact_check_rounded,
        colorAcento: paleta.colorPrincipal,
        colorFondo: paleta.colorFondoInformacion,
      );
    }
    if (tipo == 'nuevo_profesional_pendiente') {
      return EstiloCategoriaNotificacion(
        icono: Icons.person_add_alt_1_rounded,
        colorAcento: paleta.colorAdvertencia,
        colorFondo: paleta.colorFondoAdvertencia,
      );
    }
    if (tipo == 'resumen_diario_admin') {
      return EstiloCategoriaNotificacion(
        icono: Icons.insights_rounded,
        colorAcento: paleta.colorPrincipal,
        colorFondo: paleta.colorFondoInformacion,
      );
    }
    return EstiloCategoriaNotificacion(
      icono: Icons.notifications_outlined,
      colorAcento: paleta.colorPrincipal,
      colorFondo: paleta.colorLavanda,
    );
  }
}

/// Convierte un instante a hora pared de Ecuador continental (America/Guayaquil, UTC-5)
/// y lo formatea como `dd/MM · HH:mm` (o `dd/MM/yyyy · HH:mm` si `incluirAnio`).
String formatearFechaHoraNotificacionEcuador(
  DateTime? fecha, {
  bool incluirAnio = false,
  String textoRespaldo = 'Reciente',
}) {
  if (fecha == null) {
    return textoRespaldo;
  }
  final ecuador = fecha.toUtc().subtract(const Duration(hours: 5));
  final dia = ecuador.day.toString().padLeft(2, '0');
  final mes = ecuador.month.toString().padLeft(2, '0');
  final hora = ecuador.hour.toString().padLeft(2, '0');
  final minuto = ecuador.minute.toString().padLeft(2, '0');
  if (incluirAnio) {
    final anio = ecuador.year.toString();
    return '$dia/$mes/$anio · $hora:$minuto';
  }
  return '$dia/$mes · $hora:$minuto';
}

/// Ventana flotante que muestra el historial completo de notificaciones
/// (incluyendo ocultas), con paginacion y cierre mediante equis o tocando fuera.
class HojaHistorialNotificaciones extends StatefulWidget {
  const HojaHistorialNotificaciones({
    super.key,
    required this.servicio,
    this.alSeleccionarNotificacion,
  });

  static const int tamanoPagina = 30;

  final ServicioNotificacionesSistema servicio;
  final ValueChanged<NotificacionSistema>? alSeleccionarNotificacion;

  /// Abre el historial de notificaciones como modal flotante superiormente redondeado.
  static Future<void> mostrar(
    BuildContext context, {
    required ServicioNotificacionesSistema servicio,
    ValueChanged<NotificacionSistema>? alSeleccionarNotificacion,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      barrierColor: Colors.black54,
      backgroundColor: Colors.transparent,
      builder: (_) => HojaHistorialNotificaciones(
        servicio: servicio,
        alSeleccionarNotificacion: alSeleccionarNotificacion,
      ),
    );
  }

  @override
  State<HojaHistorialNotificaciones> createState() =>
      _HojaHistorialNotificacionesState();
}

class _HojaHistorialNotificacionesState
    extends State<HojaHistorialNotificaciones> {
  final List<NotificacionSistema> _elementos = <NotificacionSistema>[];
  final Set<String> _idsExpandidos = <String>{};
  bool _estaCargando = true;
  bool _cargandoMas = false;
  bool _hayMas = false;
  String? _mensajeError;
  int _offset = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_cargarPagina(reiniciar: true));
  }

  Future<void> _cargarPagina({required bool reiniciar}) async {
    if (reiniciar) {
      setState(() {
        _estaCargando = true;
        _cargandoMas = false;
        _mensajeError = null;
        _offset = 0;
      });
    } else {
      if (_cargandoMas || !_hayMas) return;
      setState(() {
        _cargandoMas = true;
        _mensajeError = null;
      });
    }

    final offsetConsulta = reiniciar ? 0 : _offset;
    try {
      final lote = await widget.servicio.listarNotificacionesV2(
        limite: HojaHistorialNotificaciones.tamanoPagina,
        incluirOcultas: true,
        offset: offsetConsulta,
      );
      if (!mounted) return;
      setState(() {
        if (reiniciar) {
          _elementos.clear();
        }
        final idsExistentes = _elementos.map((e) => e.idEvento).toSet();
        for (final item in lote) {
          if (item.idEvento.isEmpty || idsExistentes.add(item.idEvento)) {
            _elementos.add(item);
          }
        }
        _offset = offsetConsulta + lote.length;
        _hayMas = lote.length == HojaHistorialNotificaciones.tamanoPagina;
        _mensajeError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _mensajeError = context.tr(
          'No se pudo cargar el historial de notificaciones.',
          'Could not load notification history.',
        );
      });
    } finally {
      if (mounted) {
        setState(() {
          _estaCargando = false;
          _cargandoMas = false;
        });
      }
    }
  }

  void _alternarDetalle(String idEvento) {
    setState(() {
      if (_idsExpandidos.contains(idEvento)) {
        _idsExpandidos.remove(idEvento);
      } else {
        _idsExpandidos.add(idEvento);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final altoMaximo = MediaQuery.sizeOf(context).height * 0.85;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: altoMaximo),
      child: Container(
        key: const Key('hojaHistorialNotificaciones'),
        decoration: BoxDecoration(
          color: paleta.colorSuperficie,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: paleta.colorBorde,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          context.tr(
                            'Historial de notificaciones',
                            'Notification history',
                          ),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: paleta.colorTexto,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('botonCerrarHistorialNotificaciones'),
                      tooltip: context.tr('Cerrar historial', 'Close history'),
                      constraints: const BoxConstraints(
                        minWidth: 40,
                        minHeight: 40,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(
                        Icons.close_rounded,
                        size: 21,
                        color: paleta.colorTextoSecundario,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(color: paleta.colorBorde, height: 1),
              Flexible(child: _construirContenido(paleta)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirContenido(PaletaPsicobloom paleta) {
    if (_estaCargando && _elementos.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: CircularProgressIndicator(color: paleta.colorPrincipal),
        ),
      );
    }

    if (_mensajeError != null && _elementos.isEmpty) {
      return Padding(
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
              key: const Key('botonReintentarHistorialNotificaciones'),
              onPressed: () => unawaited(_cargarPagina(reiniciar: true)),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(context.tr('Reintentar', 'Retry')),
            ),
          ],
        ),
      );
    }

    if (_elementos.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.history_rounded, size: 36, color: paleta.colorPrincipal),
            const SizedBox(height: 10),
            Text(
              context.tr(
                'Aún no tienes notificaciones en tu historial',
                'You have no notifications in your history yet',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: paleta.colorTexto,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      key: const Key('listaHistorialNotificaciones'),
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      itemCount: _elementos.length + (_hayMas ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, indice) {
        if (indice >= _elementos.length) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: OutlinedButton.icon(
                key: const Key('botonCargarMasHistorialNotificaciones'),
                onPressed: _cargandoMas
                    ? null
                    : () => unawaited(_cargarPagina(reiniciar: false)),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(180, 42),
                  shape: const StadiumBorder(),
                  side: BorderSide(color: paleta.colorBorde),
                ),
                icon: _cargandoMas
                    ? SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: paleta.colorPrincipal,
                        ),
                      )
                    : const Icon(Icons.expand_more_rounded, size: 18),
                label: Text(
                  context.tr('Cargar más anteriores', 'Load older'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          );
        }

        final item = _elementos[indice];
        final estilo = EstiloCategoriaNotificacion.resolver(
          context,
          item.categoria,
          tipoEvento: item.tipoEvento,
        );
        final expandido = _idsExpandidos.contains(item.idEvento);
        final fechaTexto = formatearFechaHoraNotificacionEcuador(
          item.creadoEn,
          incluirAnio: true,
          textoRespaldo: context.tr('Reciente', 'Recent'),
        );

        return Container(
          key: Key('itemHistorialNotificacion_${item.idEvento}'),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: item.estaOculta
                ? paleta.colorFondo.withValues(alpha: 0.72)
                : paleta.colorSuperficie,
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
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: estilo.colorFondo,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(estilo.icono, color: estilo.colorAcento, size: 19),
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
                        if (item.estaOculta)
                          Container(
                            key: Key(
                              'insigniaOcultadaHistorial_${item.idEvento}',
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: paleta.colorSuperficieElevada,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: paleta.colorBorde),
                            ),
                            child: Text(
                              context.tr('Ocultada', 'Hidden'),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: paleta.colorTextoSecundario,
                              ),
                            ),
                          )
                        else if (!item.leida)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(top: 5),
                            decoration: BoxDecoration(
                              color: paleta.colorPrincipal,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      expandido ? item.detalleCompleto : item.cuerpo,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: paleta.colorTextoSecundario,
                        height: 1.32,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          fechaTexto,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: paleta.colorPrincipalOscuro,
                          ),
                        ),
                        if (item.tieneDetalleExpandible)
                          InkWell(
                            key: Key(
                              'botonExpandirHistorialNotificacion_${item.idEvento}',
                            ),
                            onTap: () => _alternarDetalle(item.idEvento),
                            child: Text(
                              expandido
                                  ? context.tr('Ocultar detalle', 'Hide detail')
                                  : context.tr(
                                      'Ver detalle completo',
                                      'View full detail',
                                    ),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: paleta.colorPrincipal,
                              ),
                            ),
                          ),
                        if (widget.alSeleccionarNotificacion != null &&
                            item.destino.ruta.isNotEmpty)
                          InkWell(
                            key: Key(
                              'botonAbrirDesdeHistorialNotificacion_${item.idEvento}',
                            ),
                            onTap: () {
                              Navigator.of(context).pop();
                              widget.alSeleccionarNotificacion!(item);
                            },
                            child: Text(
                              context.tr('Abrir →', 'Open →'),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: paleta.colorPrincipalOscuro,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
