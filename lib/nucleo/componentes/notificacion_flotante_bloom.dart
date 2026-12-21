import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Variante visual y semantica de la notificacion flotante en PsicoBloom.
enum TipoNotificacionFlotante { exito, informacion, advertencia, error }

/// Notificacion flotante superior reutilizable con estandares UX y W3C WCAG 2.2:
/// - Aparece en la parte superior del viewport (`OverlayEntry`), evitando tapar
///   botones inferiores (Guardar, Siguiente, barra de navegacion o teclado).
/// - No bloquea toques en el resto de la pantalla.
/// - Desaparece automaticamente en pocos segundos (incluso si el dispositivo
///   tiene tiempos extendidos de accesibilidad).
/// - Se descarta deslizando horizontalmente (`DismissDirection.horizontal`).
/// - Ofrece boton de cierre accesible (alternativa de un toque a gestos, SC 2.5.1).
/// - Anuncia su contenido como region viva (`liveRegion: true`) con contraste AA.
class NotificacionFlotanteBloom {
  NotificacionFlotanteBloom._();

  static const Duration duracionExito = Duration(milliseconds: 2300);
  static const Duration duracionInformacion = Duration(milliseconds: 2800);
  static const Duration duracionAdvertencia = Duration(milliseconds: 3500);
  static const Duration duracionError = Duration(milliseconds: 5000);
  static const Duration duracionPredeterminada = duracionInformacion;

  static OverlayEntry? _entradaActiva;
  static int _versionActiva = 0;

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

  /// Muestra una notificacion flotante superior, breve y deslizable horizontalmente.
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

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) {
      return null;
    }

    final estilo = _estiloPorTipo(context, tipo, iconoPersonalizado: icono);
    final duracionEfectiva = duracion ?? duracionPorTipo(tipo);
    final tieneAccion =
        etiquetaAccion != null &&
        etiquetaAccion.trim().isNotEmpty &&
        alPulsarAccion != null;

    // Remueve cualquier aviso previo para evitar acumulacion en cola.
    _removerEntradaActiva();
    ScaffoldMessenger.maybeOf(context)
      ?..clearSnackBars()
      ..removeCurrentSnackBar();

    final versionLocal = ++_versionActiva;
    final media = MediaQuery.of(context);
    // Posiciona el aviso como pildora superior (y = padding.top + 6) dejando
    // libre a la izquierda el boton Atras / menu hamburguesa (0..56 px) y
    // completamente libres el contenido bajo la cabecera y los botones inferiores.
    final topSeguro = media.padding.top + 6.0;

    late final OverlayEntry entrada;
    entrada = OverlayEntry(
      builder: (contextoOverlay) {
        return Positioned(
          top: topSeguro,
          left: 58,
          right: 12,
          child: SafeArea(
            top: false,
            bottom: false,
            child: _BannerNotificacionSuperior(
              key: ValueKey<int>(versionLocal),
              claveBanner: clave ?? const Key('notificacionFlotanteBloom'),
              texto: textoLimpio,
              estilo: estilo,
              etiquetaAccion: tieneAccion ? etiquetaAccion.trim() : null,
              alPulsarAccion: tieneAccion ? alPulsarAccion : null,
              duracionAutoCierre: duracionEfectiva,
              alCerrar: () {
                if (_versionActiva == versionLocal) {
                  _removerEntradaActiva();
                } else {
                  try {
                    if (entrada.mounted) entrada.remove();
                  } catch (_) {}
                }
              },
            ),
          ),
        );
      },
    );

    _entradaActiva = entrada;
    overlay.insert(entrada);
    return null;
  }

  /// Cierra inmediatamente cualquier notificacion flotante visible.
  static void cerrarActual(BuildContext context) {
    _removerEntradaActiva();
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.removeCurrentSnackBar();
  }

  static void _removerEntradaActiva() {
    final previa = _entradaActiva;
    _entradaActiva = null;
    if (previa != null) {
      try {
        if (previa.mounted) {
          previa.remove();
        }
      } catch (_) {
        // El overlay ya fue desmontado en un cambio de ruta o cierre de pruebas.
      }
    }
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
          prefijoAccesible: context.tr('Acción completada', 'Action completed'),
        );
      case TipoNotificacionFlotante.advertencia:
        return _EstiloNotificacionFlotante(
          colorFondo: const Color(0xFF8C5308),
          colorBorde: const Color(0xFFFCD34D).withValues(alpha: 0.45),
          colorIcono: const Color(0xFFFDE68A),
          icono: iconoPersonalizado ?? Icons.warning_amber_rounded,
          prefijoAccesible: context.tr('Aviso', 'Notice'),
        );
      case TipoNotificacionFlotante.error:
        return _EstiloNotificacionFlotante(
          colorFondo: context.paleta.colorError,
          colorBorde: const Color(0xFFFECACA).withValues(alpha: 0.45),
          colorIcono: Colors.white,
          icono: iconoPersonalizado ?? Icons.error_outline_rounded,
          prefijoAccesible: context.tr('Error', 'Error'),
        );
      case TipoNotificacionFlotante.informacion:
        return _EstiloNotificacionFlotante(
          colorFondo: context.paleta.colorPrincipalOscuro,
          colorBorde: context.paleta.colorLavanda.withValues(alpha: 0.4),
          colorIcono: context.paleta.colorLavanda,
          icono: iconoPersonalizado ?? Icons.notifications_active_outlined,
          prefijoAccesible: context.tr('Información', 'Information'),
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

class _BannerNotificacionSuperior extends StatefulWidget {
  const _BannerNotificacionSuperior({
    super.key,
    required this.claveBanner,
    required this.texto,
    required this.estilo,
    required this.duracionAutoCierre,
    required this.alCerrar,
    this.etiquetaAccion,
    this.alPulsarAccion,
  });

  final Key claveBanner;
  final String texto;
  final _EstiloNotificacionFlotante estilo;
  final Duration duracionAutoCierre;
  final VoidCallback alCerrar;
  final String? etiquetaAccion;
  final VoidCallback? alPulsarAccion;

  @override
  State<_BannerNotificacionSuperior> createState() =>
      _BannerNotificacionSuperiorState();
}

class _BannerNotificacionSuperiorState
    extends State<_BannerNotificacionSuperior>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animacion;
  Timer? _temporizador;
  bool _cerrando = false;

  @override
  void initState() {
    super.initState();
    _animacion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 160),
    )..forward();

    _temporizador = Timer(widget.duracionAutoCierre, _cerrarConAnimacion);
  }

  Future<void> _cerrarConAnimacion() async {
    if (_cerrando || !mounted) return;
    _cerrando = true;
    _temporizador?.cancel();
    try {
      await _animacion.reverse();
    } catch (_) {}
    if (mounted) {
      widget.alCerrar();
    }
  }

  void _cerrarInmediato() {
    if (_cerrando) return;
    _cerrando = true;
    _temporizador?.cancel();
    widget.alCerrar();
  }

  @override
  void dispose() {
    _temporizador?.cancel();
    _animacion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reducirMovimiento = MediaQuery.disableAnimationsOf(context);
    final tieneAccion =
        widget.etiquetaAccion != null && widget.alPulsarAccion != null;

    final contenido = Material(
      key: widget.claveBanner,
      color: widget.estilo.colorFondo,
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.25),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: widget.estilo.colorBorde, width: 1.1),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Semantics(
          liveRegion: true,
          label: '${widget.estilo.prefijoAccesible}: ${widget.texto}',
          child: Row(
            children: [
              Icon(
                widget.estilo.icono,
                color: widget.estilo.colorIcono,
                size: 20,
              ),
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
              if (tieneAccion) ...[
                const SizedBox(width: 6),
                TextButton(
                  onPressed: () {
                    final accion = widget.alPulsarAccion!;
                    _cerrarInmediato();
                    accion();
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(44, 36),
                  ),
                  child: Text(
                    widget.etiquetaAccion!,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ] else ...[
                const SizedBox(width: 4),
                Semantics(
                  button: true,
                  label: context.tr(
                    'Cerrar notificación',
                    'Dismiss notification',
                  ),
                  child: InkWell(
                    onTap: _cerrarInmediato,
                    borderRadius: BorderRadius.circular(20),
                    child: const SizedBox(
                      width: 34,
                      height: 34,
                      child: Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    final deslizable = Dismissible(
      key: ValueKey<String>('dismiss_${widget.claveBanner}_${widget.texto}'),
      direction: DismissDirection.horizontal,
      onDismissed: (_) => _cerrarInmediato(),
      child: contenido,
    );

    if (reducirMovimiento) {
      return FadeTransition(opacity: _animacion, child: deslizable);
    }

    return FadeTransition(
      opacity: _animacion,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, -0.35), end: Offset.zero)
            .animate(
              CurvedAnimation(parent: _animacion, curve: Curves.easeOutCubic),
            ),
        child: deslizable,
      ),
    );
  }
}
