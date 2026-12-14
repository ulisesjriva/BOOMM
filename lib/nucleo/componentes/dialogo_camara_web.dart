import 'package:flutter/material.dart';

import 'package:boom/modulos/paciente/servicios/servicio_perfil_paciente.dart';

import 'dialogo_camara_web_stub.dart'
    if (dart.library.js_interop) 'dialogo_camara_web_impl.dart'
    as implementacion;

/// Abre una vista previa de cámara en navegador web para capturar una fotografía.
/// Devuelve `null` si el usuario cancela y lanza [ErrorPerfilPaciente] si no hay
/// cámara disponible o el permiso es denegado.
Future<ImagenCrudaPaciente?> mostrarDialogoCamaraWeb(BuildContext context) {
  return implementacion.mostrarDialogoCamaraWebImpl(context);
}
