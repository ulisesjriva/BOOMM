import 'package:flutter/widgets.dart';

import 'package:boom/modulos/paciente/servicios/capturador_camara_web_base.dart';
import 'package:boom/modulos/paciente/servicios/servicio_perfil_paciente.dart';

/// Implementacion de respaldo para plataformas que no usan Web (Android, iOS, escritorio).
SesionCamaraWeb crearSesionCamaraWebNativa() => _SesionCamaraWebNoSoportada();

class _SesionCamaraWebNoSoportada implements SesionCamaraWeb {
  @override
  Future<void> iniciar() async {
    throw const ErrorCamaraWeb(
      tipo: TipoErrorCamaraWeb.noSoportada,
      mensaje: 'La captura con cámara web solo está disponible en un navegador compatible.',
    );
  }

  @override
  Widget construirVistaPrevia() => const SizedBox.shrink();

  @override
  Future<ImagenCrudaPaciente> capturarFotografia() async {
    throw const ErrorCamaraWeb(
      tipo: TipoErrorCamaraWeb.noSoportada,
      mensaje: 'La captura con cámara web solo está disponible en un navegador compatible.',
    );
  }

  @override
  Future<void> liberar() async {}
}
