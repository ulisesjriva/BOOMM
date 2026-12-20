import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/nucleo/componentes/notificacion_flotante_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Tarjeta reutilizable para configurar las preferencias de notificaciones push
/// por rol (Paciente, Profesional o Administrador).
/// Los avisos criticos de seguridad y estado de cuenta siempre se conservan.
class TarjetaPreferenciasNotificaciones extends StatefulWidget {
  final String rol;
  final ServicioNotificacionesSistema servicio;

  const TarjetaPreferenciasNotificaciones({
    super.key,
    required this.rol,
    this.servicio = const ServicioNotificacionesSistema(),
  });

  @override
  State<TarjetaPreferenciasNotificaciones> createState() =>
      _TarjetaPreferenciasNotificacionesState();
}

class _TarjetaPreferenciasNotificacionesState
    extends State<TarjetaPreferenciasNotificaciones> {
  PreferenciasNotificaciones _preferencias = const PreferenciasNotificaciones();
  bool _estaCargando = false;
  bool _estaGuardando = false;

  @override
  void initState() {
    super.initState();
    if (widget.servicio.estaDisponible) {
      unawaited(_cargarPreferencias());
    }
  }

  Future<void> _cargarPreferencias() async {
    setState(() => _estaCargando = true);
    try {
      final cargadas = await widget.servicio.obtenerPreferencias();
      if (!mounted) return;
      setState(() => _preferencias = cargadas);
    } catch (_) {
      // Mantiene valores por defecto si la migracion aun no se aplica.
    } finally {
      if (mounted) {
        setState(() => _estaCargando = false);
      }
    }
  }

  Future<void> _actualizarPreferencias(
    PreferenciasNotificaciones nuevas,
  ) async {
    if (_estaGuardando) return;
    final anteriores = _preferencias;
    setState(() {
      _preferencias = nuevas;
      _estaGuardando = true;
    });

    try {
      await widget.servicio.guardarPreferencias(nuevas);
      if (!mounted) return;
      NotificacionFlotanteBloom.mostrar(
        context,
        mensaje: context.tr(
          'Preferencias de notificaciones guardadas.',
          'Notification preferences saved.',
        ),
        tipo: TipoNotificacionFlotante.exito,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _preferencias = anteriores);
      NotificacionFlotanteBloom.mostrar(
        context,
        mensaje: context.tr(
          'No se pudieron guardar tus preferencias. Verifica tu conexión e inténtalo de nuevo.',
          'Could not save your preferences. Check your connection and try again.',
        ),
        tipo: TipoNotificacionFlotante.error,
      );
    } finally {
      if (mounted) {
        setState(() => _estaGuardando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final rolNormalizado = widget.rol.trim().toLowerCase();
    final esCitaRol =
        rolNormalizado == 'paciente' || rolNormalizado == 'profesional';
    final esAdmin = rolNormalizado == 'administrador';
    final pushActivo = _preferencias.pushHabilitado;

    return Material(
      color: paleta.colorSuperficie,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: paleta.colorBorde),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: paleta.colorLavanda.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.notifications_active_outlined,
                    color: paleta.colorPrincipalOscuro,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    context.tr(
                      'Preferencias de notificaciones',
                      'Notification preferences',
                    ),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: paleta.colorPrincipalOscuro,
                    ),
                  ),
                ),
                if (_estaCargando || _estaGuardando)
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: paleta.colorPrincipal,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              context.tr(
                'Elige qué alertas push quieres recibir en tu dispositivo. Los avisos críticos de seguridad y estado de cuenta siempre se conservan.',
                'Choose which push alerts you want to receive on your device. Critical security and account status alerts always remain enabled.',
              ),
              style: TextStyle(
                fontSize: 12.5,
                color: paleta.colorTextoSecundario,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              key: const Key('switchNotificacionesPush'),
              contentPadding: EdgeInsets.zero,
              title: Text(
                context.tr('Notificaciones push', 'Push notifications'),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: paleta.colorTexto,
                ),
              ),
              subtitle: Text(
                context.tr(
                  'Alertas en tiempo real sobre solicitudes, citas y cambios relevantes.',
                  'Real-time alerts about requests, appointments, and important updates.',
                ),
                style: TextStyle(
                  fontSize: 12,
                  color: paleta.colorTextoSecundario,
                ),
              ),
              activeTrackColor: paleta.colorPrincipal,
              value: pushActivo,
              onChanged: _estaGuardando
                  ? null
                  : (valor) => _actualizarPreferencias(
                      _preferencias.copiarCon(pushHabilitado: valor),
                    ),
            ),
            if (esCitaRol) ...[
              Divider(height: 1, color: paleta.colorBorde),
              SwitchListTile.adaptive(
                key: const Key('switchRecordatoriosCitas'),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  context.tr(
                    'Recordatorios de citas (24 h y 1 h antes)',
                    'Appointment reminders (24 h and 1 h before)',
                  ),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: pushActivo
                        ? paleta.colorTexto
                        : paleta.colorTextoSecundario,
                  ),
                ),
                subtitle: Text(
                  context.tr(
                    'Te avisa con anticipación antes de tus próximas sesiones confirmadas.',
                    'Notifies you in advance before your upcoming confirmed sessions.',
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    color: paleta.colorTextoSecundario,
                  ),
                ),
                activeTrackColor: paleta.colorPrincipal,
                value: _preferencias.recordatoriosHabilitados,
                onChanged: (!pushActivo || _estaGuardando)
                    ? null
                    : (valor) => _actualizarPreferencias(
                        _preferencias.copiarCon(
                          recordatoriosHabilitados: valor,
                        ),
                      ),
              ),
            ],
            if (esAdmin) ...[
              Divider(height: 1, color: paleta.colorBorde),
              SwitchListTile.adaptive(
                key: const Key('switchResumenDiarioAdmin'),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  context.tr(
                    'Resumen diario administrativo (08:00 a. m.)',
                    'Daily administrative summary (8:00 AM)',
                  ),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: pushActivo
                        ? paleta.colorTexto
                        : paleta.colorTextoSecundario,
                  ),
                ),
                subtitle: Text(
                  context.tr(
                    'Reporte matutino con profesionales pendientes y citas del día.',
                    'Morning report with pending professionals and today\'s appointments.',
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    color: paleta.colorTextoSecundario,
                  ),
                ),
                activeTrackColor: paleta.colorPrincipal,
                value: _preferencias.resumenDiarioHabilitado,
                onChanged: (!pushActivo || _estaGuardando)
                    ? null
                    : (valor) => _actualizarPreferencias(
                        _preferencias.copiarCon(resumenDiarioHabilitado: valor),
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
