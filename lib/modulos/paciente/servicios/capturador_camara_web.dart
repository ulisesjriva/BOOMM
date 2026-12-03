import 'package:boom/modulos/paciente/servicios/capturador_camara_web_base.dart';
import 'package:boom/modulos/paciente/servicios/capturador_camara_web_stub.dart'
    if (dart.library.js_interop) 'package:boom/modulos/paciente/servicios/capturador_camara_web_impl.dart'
    as plataforma;

export 'package:boom/modulos/paciente/servicios/capturador_camara_web_base.dart';

/// Crea una sesion de captura en vivo con webcam cuando la aplicacion
/// se ejecuta en navegador web.
SesionCamaraWeb crearSesionCamaraWeb() =>
    plataforma.crearSesionCamaraWebNativa();
