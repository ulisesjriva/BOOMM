import 'package:flutter/material.dart';

import 'package:boom/modulos/autenticacion/servicios/servicio_seguridad_cuenta.dart';
import 'package:boom/nucleo/vistas/pantalla_cambiar_clave.dart';

/// Enlace compatible hacia la pantalla completa [PantallaCambiarClave].
/// Se conserva este punto de entrada para no romper referencias existentes,
/// abriendo siempre la experiencia en pantalla completa (WCAG 2.2 AA).
class DialogoCambiarClave extends StatelessWidget {
  const DialogoCambiarClave({
    super.key,
    this.servicio = const ServicioSeguridadCuenta(),
  });

  final ServicioSeguridadCuenta servicio;

  static Future<bool> mostrar(
    BuildContext context, {
    ServicioSeguridadCuenta servicio = const ServicioSeguridadCuenta(),
  }) {
    return PantallaCambiarClave.abrir(context, servicio: servicio);
  }

  @override
  Widget build(BuildContext context) {
    return PantallaCambiarClave(servicio: servicio);
  }
}
