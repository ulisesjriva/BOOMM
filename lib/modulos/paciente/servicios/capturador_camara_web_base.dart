import 'package:flutter/widgets.dart';

import 'package:boom/modulos/paciente/servicios/servicio_perfil_paciente.dart';

/// Tipos de error posibles al inicializar o usar la camara en Flutter Web.
enum TipoErrorCamaraWeb {
  permisoDenegado,
  sinCamara,
  camaraOcupada,
  noSoportada,
  errorInicializacion,
  errorCaptura,
}

/// Error tipado de la captura de camara web para mostrar mensajes claros al paciente.
class ErrorCamaraWeb implements Exception {
  final TipoErrorCamaraWeb tipo;
  final String mensaje;

  const ErrorCamaraWeb({required this.tipo, required this.mensaje});

  @override
  String toString() => mensaje;
}

/// Contrato desacoplado de una sesion de webcam en navegador.
/// Permite implementar la captura real en Web y probar todos los escenarios en tests.
abstract class SesionCamaraWeb {
  /// Solicita permiso al usuario e inicia la transmision de video en vivo.
  Future<void> iniciar();

  /// Construye el widget que renderiza la vista previa en vivo de la camara.
  Widget construirVistaPrevia();

  /// Captura el fotograma actual como imagen JPG cruda lista para validacion local.
  Future<ImagenCrudaPaciente> capturarFotografia();

  /// Detiene todas las pistas activas de la camara y libera recursos del navegador.
  Future<void> liberar();
}

typedef FabricaSesionCamaraWeb = SesionCamaraWeb Function();
