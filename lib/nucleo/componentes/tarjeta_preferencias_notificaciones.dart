import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/nucleo/componentes/notificacion_flotante_bloom.dart';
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
        mensaje: 'Preferencias de notificaciones guardadas.',
        tipo: TipoNotificacionFlotante.exito,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _preferencias = anteriores);
      NotificacionFlotanteBloom.mostrar(
        context,
        mensaje: 'No se pudieron guardar tus preferencias. Verifica tu conexión e inténtalo de nuevo.',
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
    final rolNormalizado = widget.rol.trim().toLowerCase();
    final esCitaRol =
        rolNormalizado == 'paciente' || rolNormalizado == 'profesional';
    final esAdmin = rolNormalizado == 'administrador';
    final pushActivo = _preferencias.pushHabilitado;

    return Material(
      color: TemaPsicobloom.colorSuperficie,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: TemaPsicobloom.colorBorde),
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
                    color: TemaPsicobloom.colorLavanda.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.notifications_active_outlined,
                    color: TemaPsicobloom.colorPrincipalOscuro,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Preferencias de notificaciones',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: TemaPsicobloom.colorPrincipalOscuro,
                    ),
                  ),
                ),
                if (_estaCargando || _estaGuardando)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: TemaPsicobloom.colorPrincipal,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Elige qué alertas push quieres recibir en tu dispositivo. Los avisos críticos de seguridad y estado de cuenta siempre se conservan.',
              style: TextStyle(
                fontSize: 12.5,
                color: TemaPsicobloom.colorTextoSecundario,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              key: const Key('switchNotificacionesPush'),
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Notificaciones push',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Alertas en tiempo real sobre solicitudes, citas y cambios relevantes.',
                style: TextStyle(fontSize: 12),
              ),
              activeTrackColor: TemaPsicobloom.colorPrincipal,
              value: pushActivo,
              onChanged: _estaGuardando
                  ? null
                  : (valor) => _actualizarPreferencias(
                      _preferencias.copiarCon(pushHabilitado: valor),
                    ),
            ),
            if (esCitaRol) ...[
              const Divider(height: 1, color: TemaPsicobloom.colorBorde),
              SwitchListTile.adaptive(
                key: const Key('switchRecordatoriosCitas'),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Recordatorios de citas (24 h y 1 h antes)',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: pushActivo
                        ? TemaPsicobloom.colorTexto
                        : TemaPsicobloom.colorTextoSecundario,
                  ),
                ),
                subtitle: const Text(
                  'Te avisa con anticipación antes de tus próximas sesiones confirmadas.',
                  style: TextStyle(fontSize: 12),
                ),
                activeTrackColor: TemaPsicobloom.colorPrincipal,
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
              const Divider(height: 1, color: TemaPsicobloom.colorBorde),
              SwitchListTile.adaptive(
                key: const Key('switchResumenDiarioAdmin'),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Resumen diario administrativo (08:00 a. m.)',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: pushActivo
                        ? TemaPsicobloom.colorTexto
                        : TemaPsicobloom.colorTextoSecundario,
                  ),
                ),
                subtitle: const Text(
                  'Reporte matutino con profesionales pendientes y citas del día.',
                  style: TextStyle(fontSize: 12),
                ),
                activeTrackColor: TemaPsicobloom.colorPrincipal,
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
