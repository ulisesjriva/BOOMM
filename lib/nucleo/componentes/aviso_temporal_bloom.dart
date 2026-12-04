import 'package:flutter/material.dart';

import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Tipos visuales y de duracion para los avisos temporales flotantes.
/// No reemplaza notificaciones persistentes, bandeja ni push.
enum TipoAvisoTemporal { exito, error, advertencia, informacion }

/// Componente compartido para mostrar avisos temporales flotantes en PsicoBloom.
///
/// Garantiza:
/// - Aparicion flotante sin mover campos, botones ni cambiar la navegacion.
/// - Reemplazo inmediato del aviso previo para evitar acumulacion.
/// - Desaparicion automatica con tiempos coherentes y descarte manual
///   (deslizando horizontalmente o tocando el boton de cierre).
/// - Seguridad al salir de una pantalla (`context.mounted` y `maybeOf`).
class AvisoTemporalBloom {
  static const Duration duracionExito = Duration(milliseconds: 2300);
  static const Duration duracionInformacion = Duration(milliseconds: 2800);
  static const Duration duracionAdvertencia = Duration(milliseconds: 3500);
  static const Duration duracionError = Duration(milliseconds: 5000);

  const AvisoTemporalBloom._();

  /// Retorna la duracion estandar segun el tipo de aviso.
  static Duration duracionPorTipo(TipoAvisoTemporal tipo) {
    switch (tipo) {
      case TipoAvisoTemporal.exito:
        return duracionExito;
      case TipoAvisoTemporal.informacion:
        return duracionInformacion;
      case TipoAvisoTemporal.advertencia:
        return duracionAdvertencia;
      case TipoAvisoTemporal.error:
        return duracionError;
    }
  }

  /// Muestra un aviso temporal flotante reemplazando cualquier aviso previo.
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? mostrar(
    BuildContext context, {
    required String mensaje,
    TipoAvisoTemporal tipo = TipoAvisoTemporal.informacion,
    Key? clave,
    Duration? duracion,
    IconData? icono,
    String? etiquetaAccion,
    VoidCallback? alPulsarAccion,
  }) {
    final textoLimpio = mensaje.trim();
    if (!context.mounted || textoLimpio.isEmpty) return null;

    final mensajero = ScaffoldMessenger.maybeOf(context);
    if (mensajero == null) return null;

    final configuracion = _configuracionPorTipo(tipo);
    final tieneAccion =
        etiquetaAccion != null &&
        etiquetaAccion.trim().isNotEmpty &&
        alPulsarAccion != null;

    // Limpia cola y remueve de inmediato cualquier aviso previo para evitar acumulacion.
    mensajero
      ..clearSnackBars()
      ..removeCurrentSnackBar();
    return mensajero.showSnackBar(
      SnackBar(
        key: clave,
        backgroundColor: configuracion.colorFondo,
        behavior: SnackBarBehavior.floating,
        dismissDirection: DismissDirection.horizontal,
        duration: duracion ?? duracionPorTipo(tipo),
        elevation: 3,
        margin: const EdgeInsets.only(bottom: 12, left: 16, right: 16),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: configuracion.colorBorde.withValues(alpha: 0.35),
            width: 1,
          ),
        ),
        action: tieneAccion
            ? SnackBarAction(
                label: etiquetaAccion.trim(),
                textColor: Colors.white,
                onPressed: alPulsarAccion,
              )
            : null,
        content: Row(
          children: [
            Icon(
              icono ?? configuracion.icono,
              color: configuracion.colorIcono,
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                textoLimpio,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  height: 1.25,
                ),
              ),
            ),
            if (!tieneAccion) ...[
              const SizedBox(width: 6),
              InkWell(
                key: const Key('botonCerrarAvisoTemporal'),
                borderRadius: BorderRadius.circular(999),
                onTap: () => mensajero.hideCurrentSnackBar(),
                child: const Padding(
                  padding: EdgeInsets.all(2),
                  child: Icon(
                    Icons.close_rounded,
                    color: Colors.white70,
                    size: 16,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason>?
  mostrarExito(
    BuildContext context, {
    required String mensaje,
    Key? clave,
    Duration? duracion,
  }) {
    return mostrar(
      context,
      mensaje: mensaje,
      tipo: TipoAvisoTemporal.exito,
      clave: clave,
      duracion: duracion,
    );
  }

  static void mostrarError(
    BuildContext context, {
    required String mensaje,
    Key? clave,
    Duration? duracion,
    String? etiquetaAccion,
    VoidCallback? alPulsarAccion,
  }) {
    mostrar(
      context,
      mensaje: mensaje,
      tipo: TipoAvisoTemporal.error,
      clave: clave,
      duracion: duracion,
      etiquetaAccion: etiquetaAccion,
      alPulsarAccion: alPulsarAccion,
    );
  }

  static void mostrarAdvertencia(
    BuildContext context, {
    required String mensaje,
    Key? clave,
    Duration? duracion,
  }) {
    mostrar(
      context,
      mensaje: mensaje,
      tipo: TipoAvisoTemporal.advertencia,
      clave: clave,
      duracion: duracion,
    );
  }

  static void mostrarInformacion(
    BuildContext context, {
    required String mensaje,
    Key? clave,
    Duration? duracion,
    IconData? icono,
  }) {
    mostrar(
      context,
      mensaje: mensaje,
      tipo: TipoAvisoTemporal.informacion,
      clave: clave,
      duracion: duracion,
      icono: icono,
    );
  }

  /// Oculta de forma segura el aviso actual al cambiar de pestaña o salir.
  static void ocultarActual(BuildContext context) {
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.removeCurrentSnackBar();
  }

  static _ConfiguracionVisualAviso _configuracionPorTipo(
    TipoAvisoTemporal tipo,
  ) {
    switch (tipo) {
      case TipoAvisoTemporal.exito:
        return const _ConfiguracionVisualAviso(
          colorFondo: TemaPsicobloom.colorExito,
          colorBorde: TemaPsicobloom.colorMenta,
          colorIcono: TemaPsicobloom.colorMenta,
          icono: Icons.check_circle_outline_rounded,
        );
      case TipoAvisoTemporal.error:
        return const _ConfiguracionVisualAviso(
          colorFondo: TemaPsicobloom.colorError,
          colorBorde: TemaPsicobloom.colorFondoError,
          colorIcono: Colors.white,
          icono: Icons.error_outline_rounded,
        );
      case TipoAvisoTemporal.advertencia:
        return const _ConfiguracionVisualAviso(
          colorFondo: TemaPsicobloom.colorAdvertencia,
          colorBorde: TemaPsicobloom.colorFondoAdvertencia,
          colorIcono: TemaPsicobloom.colorFondoAdvertencia,
          icono: Icons.warning_amber_rounded,
        );
      case TipoAvisoTemporal.informacion:
        return const _ConfiguracionVisualAviso(
          colorFondo: TemaPsicobloom.colorPrincipalOscuro,
          colorBorde: TemaPsicobloom.colorLavanda,
          colorIcono: TemaPsicobloom.colorLavanda,
          icono: Icons.info_outline_rounded,
        );
    }
  }
}

class _ConfiguracionVisualAviso {
  final Color colorFondo;
  final Color colorBorde;
  final Color colorIcono;
  final IconData icono;

  const _ConfiguracionVisualAviso({
    required this.colorFondo,
    required this.colorBorde,
    required this.colorIcono,
    required this.icono,
  });
}
