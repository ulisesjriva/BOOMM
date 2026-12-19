import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Variante visual y semantica de la notificacion flotante en PsicoBloom.
enum TipoNotificacionFlotante { exito, informacion, advertencia, error }

/// Notificacion flotante reutilizable con estandares UX y W3C WCAG 2.2:
/// - Desaparece automaticamente en pocos segundos (incluso si el dispositivo
///   tiene tiempos extendidos de accesibilidad).
/// - Se descarta deslizando hacia la derecha (`DismissDirection.startToEnd`).
/// - Ofrece boton de cierre accesible (alternativa de un toque a gestos, SC 2.5.1).
/// - Anuncia su contenido como region viva (`liveRegion: true`) con contraste AA.
class NotificacionFlotanteBloom {
  NotificacionFlotanteBloom._();

  static const Duration duracionExito = Duration(milliseconds: 2300);
  static const Duration duracionInformacion = Duration(milliseconds: 2800);
  static const Duration duracionAdvertencia = Duration(milliseconds: 3500);
  static const Duration duracionError = Duration(milliseconds: 5000);
  static const Duration duracionPredeterminada = duracionInformacion;

  /// Retorna la duracion estandar segun el tipo de notificacion flotante.
  static Duration duracionPorTipo(TipoNotificacionFlotante tipo) {
    switch (tipo) {
      case TipoNotificacionFlotante.exito:
        return duracionExito;
      case TipoNotificacionFlotante.informacion:
        return duracionInformacion;
      case TipoNotificacionFlotante.advertencia:
        return duracionAdvertencia;
      case TipoNotificacionFlotante.error:
        return duracionError;
    }
  }

  /// Muestra una notificacion flotante breve y deslizable horizontalmente.
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? mostrar(
    BuildContext context, {
    required String mensaje,
    TipoNotificacionFlotante tipo = TipoNotificacionFlotante.informacion,
    Duration? duracion,
    Key? clave,
    IconData? icono,
    String? etiquetaAccion,
    VoidCallback? alPulsarAccion,
  }) {
    final textoLimpio = mensaje.trim();
    if (!context.mounted || textoLimpio.isEmpty) {
      return null;
    }

    final mensajero = ScaffoldMessenger.maybeOf(context);
    if (mensajero == null) {
      return null;
    }

    final estilo = _estiloPorTipo(context, tipo, iconoPersonalizado: icono);
    final duracionEfectiva = duracion ?? duracionPorTipo(tipo);
    final tieneAccion =
        etiquetaAccion != null &&
        etiquetaAccion.trim().isNotEmpty &&
        alPulsarAccion != null;

    // Limpia cola y remueve de inmediato cualquier aviso previo para evitar acumulacion.
    mensajero
      ..clearSnackBars()
      ..removeCurrentSnackBar();

    late final ScaffoldFeatureController<SnackBar, SnackBarClosedReason>
    controlador;

    controlador = mensajero.showSnackBar(
      SnackBar(
        key: clave ?? const Key('notificacionFlotanteBloom'),
        behavior: SnackBarBehavior.floating,
        dismissDirection: DismissDirection.horizontal,
        duration: duracionEfectiva,
        elevation: 4,
        backgroundColor: estilo.colorFondo,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: estilo.colorBorde, width: 1.1),
        ),
        action: tieneAccion
            ? SnackBarAction(
                label: etiquetaAccion.trim(),
                textColor: Colors.white,
                onPressed: alPulsarAccion,
              )
            : null,
        content: _ContenidoNotificacionFlotante(
          key: UniqueKey(),
          texto: textoLimpio,
          estilo: estilo,
          mostrarBotonCerrar: !tieneAccion,
          duracionAutoCierre:
              duracionEfectiva + const Duration(milliseconds: 120),
          alCerrarAutomaticamente: () {
            try {
              controlador.close();
            } catch (_) {
              // El aviso ya fue descartado por el usuario o cambio de ruta.
            }
          },
          alCerrarManualmente: () => mensajero.hideCurrentSnackBar(),
        ),
      ),
    );
    return controlador;
  }

  /// Cierra inmediatamente cualquier notificacion flotante visible.
  static void cerrarActual(BuildContext context) {
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.removeCurrentSnackBar();
  }

  static _EstiloNotificacionFlotante _estiloPorTipo(
    BuildContext context,
    TipoNotificacionFlotante tipo, {
    IconData? iconoPersonalizado,
  }) {
    switch (tipo) {
      case TipoNotificacionFlotante.exito:
        return _EstiloNotificacionFlotante(
          colorFondo: const Color(0xFF1F6E4A),
          colorBorde: context.paleta.colorMenta.withValues(alpha: 0.45),
          colorIcono: const Color(0xFFA7F3D0),
          icono: iconoPersonalizado ?? Icons.check_circle_outline_rounded,
          prefijoAccesible: 'Acción completada',
        );
      case TipoNotificacionFlotante.advertencia:
        return _EstiloNotificacionFlotante(
          colorFondo: const Color(0xFF8C5308),
          colorBorde: const Color(0xFFFCD34D).withValues(alpha: 0.45),
          colorIcono: const Color(0xFFFDE68A),
          icono: iconoPersonalizado ?? Icons.warning_amber_rounded,
          prefijoAccesible: 'Aviso',
        );
      case TipoNotificacionFlotante.error:
        return _EstiloNotificacionFlotante(
          colorFondo: context.paleta.colorError,
          colorBorde: const Color(0xFFFECACA).withValues(alpha: 0.45),
          colorIcono: Colors.white,
          icono: iconoPersonalizado ?? Icons.error_outline_rounded,
          prefijoAccesible: 'Error',
        );
      case TipoNotificacionFlotante.informacion:
        return _EstiloNotificacionFlotante(
          colorFondo: context.paleta.colorPrincipalOscuro,
          colorBorde: context.paleta.colorLavanda.withValues(alpha: 0.4),
          colorIcono: context.paleta.colorLavanda,
          icono: iconoPersonalizado ?? Icons.notifications_active_outlined,
          prefijoAccesible: 'Información',
        );
    }
  }
}

class _EstiloNotificacionFlotante {
  const _EstiloNotificacionFlotante({
    required this.colorFondo,
    required this.colorBorde,
    required this.colorIcono,
    required this.icono,
    required this.prefijoAccesible,
  });

  final Color colorFondo;
  final Color colorBorde;
  final Color colorIcono;
  final IconData icono;
  final String prefijoAccesible;
}

class _ContenidoNotificacionFlotante extends StatefulWidget {
  const _ContenidoNotificacionFlotante({
    super.key,
    required this.texto,
    required this.estilo,
    required this.mostrarBotonCerrar,
    required this.duracionAutoCierre,
    required this.alCerrarAutomaticamente,
    required this.alCerrarManualmente,
  });

  final String texto;
  final _EstiloNotificacionFlotante estilo;
  final bool mostrarBotonCerrar;
  final Duration duracionAutoCierre;
  final VoidCallback alCerrarAutomaticamente;
  final VoidCallback alCerrarManualmente;

  @override
  State<_ContenidoNotificacionFlotante> createState() =>
      _ContenidoNotificacionFlotanteState();
}

class _ContenidoNotificacionFlotanteState
    extends State<_ContenidoNotificacionFlotante> {
  Timer? _temporizador;

  @override
  void initState() {
    super.initState();
    // Garantiza el cierre automatico en pocos segundos incluso si Android
    // tiene tiempo extendido de accesibilidad, y se cancela limpiamente en dispose.
    _temporizador = Timer(widget.duracionAutoCierre, () {
      if (mounted) {
        widget.alCerrarAutomaticamente();
      }
    });
  }

  @override
  void dispose() {
    _temporizador?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: '${widget.estilo.prefijoAccesible}: ${widget.texto}',
      child: Row(
        children: [
          Icon(widget.estilo.icono, color: widget.estilo.colorIcono, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.texto,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                height: 1.28,
              ),
            ),
          ),
          if (widget.mostrarBotonCerrar) ...[
            const SizedBox(width: 4),
            Semantics(
              button: true,
              label: 'Cerrar notificación',
              child: InkWell(
                key: const Key('botonCerrarNotificacionFlotante'),
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  _temporizador?.cancel();
                  widget.alCerrarManualmente();
                },
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(
                    Icons.close_rounded,
                    color: Colors.white70,
                    size: 18,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
