import 'package:flutter/material.dart';

import 'package:boom/nucleo/componentes/notificacion_flotante_bloom.dart';

/// Tipos visuales y de duracion para los avisos temporales flotantes.
/// No reemplaza notificaciones persistentes, bandeja ni push.
enum TipoAvisoTemporal { exito, error, advertencia, informacion }

/// Fachada compartida para mostrar avisos temporales flotantes en PsicoBloom.
///
/// Delega en [NotificacionFlotanteBloom] para compartir una unica implementacion
/// accesible (WCAG 2.2), deslizable, con reemplazo inmediato sin colas, tiempos
/// coherentes por severidad y cierre seguro al salir de pantalla.
class AvisoTemporalBloom {
  static const Duration duracionExito = NotificacionFlotanteBloom.duracionExito;
  static const Duration duracionInformacion =
      NotificacionFlotanteBloom.duracionInformacion;
  static const Duration duracionAdvertencia =
      NotificacionFlotanteBloom.duracionAdvertencia;
  static const Duration duracionError = NotificacionFlotanteBloom.duracionError;

  const AvisoTemporalBloom._();

  /// Retorna la duracion estandar segun el tipo de aviso.
  static Duration duracionPorTipo(TipoAvisoTemporal tipo) {
    return NotificacionFlotanteBloom.duracionPorTipo(_convertirTipo(tipo));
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
    return NotificacionFlotanteBloom.mostrar(
      context,
      mensaje: mensaje,
      tipo: _convertirTipo(tipo),
      clave: clave,
      duracion: duracion ?? duracionPorTipo(tipo),
      icono: icono,
      etiquetaAccion: etiquetaAccion,
      alPulsarAccion: alPulsarAccion,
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
    NotificacionFlotanteBloom.cerrarActual(context);
  }

  static TipoNotificacionFlotante _convertirTipo(TipoAvisoTemporal tipo) {
    switch (tipo) {
      case TipoAvisoTemporal.exito:
        return TipoNotificacionFlotante.exito;
      case TipoAvisoTemporal.error:
        return TipoNotificacionFlotante.error;
      case TipoAvisoTemporal.advertencia:
        return TipoNotificacionFlotante.advertencia;
      case TipoAvisoTemporal.informacion:
        return TipoNotificacionFlotante.informacion;
    }
  }
}
