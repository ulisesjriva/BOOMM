import 'package:flutter/material.dart';

import 'package:boom/modulos/paciente/servicios/servicio_perfil_paciente.dart';

/// Implementación vacía para plataformas que no son navegador web.
Future<ImagenCrudaPaciente?> mostrarDialogoCamaraWebImpl(
  BuildContext context,
) async {
  throw const ErrorPerfilPaciente(
    'La vista previa de cámara web solo está disponible en el navegador.',
  );
}
