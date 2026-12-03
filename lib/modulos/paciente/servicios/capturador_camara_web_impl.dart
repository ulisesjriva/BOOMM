import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';

import 'package:boom/modulos/paciente/servicios/capturador_camara_web_base.dart';
import 'package:boom/modulos/paciente/servicios/servicio_perfil_paciente.dart';

/// Crea una sesion real de webcam usando MediaDevices.getUserMedia en Chrome / Web.
SesionCamaraWeb crearSesionCamaraWebNativa() => _SesionCamaraWebNavegador();

class _SesionCamaraWebNavegador implements SesionCamaraWeb {
  static int _contadorVistas = 0;
  static const int _ladoMaximoCaptura = 1024;
  static const double _calidadJpeg = 0.85;

  JSObject? _flujoMedia;
  JSObject? _elementoVideo;
  String? _tipoVista;
  bool _liberada = false;

  @override
  Future<void> iniciar() async {
    _liberada = false;

    final navegador = globalContext.getProperty<JSObject?>('navigator'.toJS);
    final dispositivosMedia = navegador?.getProperty<JSObject?>(
      'mediaDevices'.toJS,
    );
    if (dispositivosMedia == null || !dispositivosMedia.has('getUserMedia')) {
      throw const ErrorCamaraWeb(
        tipo: TipoErrorCamaraWeb.noSoportada,
        mensaje: 'Este navegador no permite abrir la cámara en el sitio actual. Verifica que estés usando HTTPS o localhost.',
      );
    }

    final flujo = await _solicitarFlujoVideo(dispositivosMedia);

    // Si el usuario cerro el dialogo mientras aceptaba el permiso, liberamos de inmediato.
    if (_liberada) {
      _detenerFlujo(flujo);
      return;
    }

    final documento = globalContext.getProperty<JSObject>('document'.toJS);
    final video = documento.callMethod<JSObject>(
      'createElement'.toJS,
      'video'.toJS,
    );
    video.setProperty('autoplay'.toJS, true.toJS);
    video.setProperty('muted'.toJS, true.toJS);
    video.setProperty('playsInline'.toJS, true.toJS);
    video.callMethod<JSAny?>(
      'setAttribute'.toJS,
      'playsinline'.toJS,
      'true'.toJS,
    );
    video.callMethod<JSAny?>('setAttribute'.toJS, 'muted'.toJS, 'true'.toJS);

    final estilo = video.getProperty<JSObject>('style'.toJS);
    estilo.setProperty('width'.toJS, '100%'.toJS);
    estilo.setProperty('height'.toJS, '100%'.toJS);
    estilo.setProperty('objectFit'.toJS, 'cover'.toJS);
    estilo.setProperty('transform'.toJS, 'scaleX(-1)'.toJS);
    estilo.setProperty('backgroundColor'.toJS, '#1A1626'.toJS);
    estilo.setProperty('borderRadius'.toJS, '16px'.toJS);

    video.setProperty('srcObject'.toJS, flujo);

    _flujoMedia = flujo;
    _elementoVideo = video;

    final tipoVista = 'psicobloom-camara-web-${++_contadorVistas}';
    ui_web.platformViewRegistry.registerViewFactory(
      tipoVista,
      (int _) => video,
    );
    _tipoVista = tipoVista;

    try {
      final promesaReproduccion = video.callMethod<JSPromise<JSAny?>?>(
        'play'.toJS,
      );
      if (promesaReproduccion != null) {
        await promesaReproduccion.toDart;
      }
    } catch (_) {
      // Algunos navegadores resuelven play al montarse el elemento en el DOM.
    }

    if (_liberada) {
      await liberar();
    }
  }

  Future<JSObject> _solicitarFlujoVideo(JSObject dispositivosMedia) async {
    final restriccionesIdeales = <String, Object?>{
      'video': <String, Object?>{
        'facingMode': 'user',
        'width': <String, Object?>{'ideal': _ladoMaximoCaptura},
        'height': <String, Object?>{'ideal': _ladoMaximoCaptura},
      },
      'audio': false,
    }.jsify();

    try {
      final promesa = dispositivosMedia.callMethod<JSPromise<JSObject>>(
        'getUserMedia'.toJS,
        restriccionesIdeales,
      );
      return await promesa.toDart;
    } catch (error) {
      final nombreError = _extraerNombreErrorDom(error);
      if (nombreError == 'overconstrainederror') {
        // Reintenta sin restricciones estrictas en webcams basicas.
        try {
          final restriccionesBasicas = <String, Object?>{
            'video': true,
            'audio': false,
          }.jsify();
          final promesaRespaldo = dispositivosMedia
              .callMethod<JSPromise<JSObject>>(
                'getUserMedia'.toJS,
                restriccionesBasicas,
              );
          return await promesaRespaldo.toDart;
        } catch (segundoError) {
          throw _traducirErrorMedia(segundoError);
        }
      }
      throw _traducirErrorMedia(error);
    }
  }

  @override
  Widget construirVistaPrevia() {
    final tipoVista = _tipoVista;
    if (tipoVista == null) {
      return const SizedBox.shrink();
    }
    return HtmlElementView(viewType: tipoVista);
  }

  @override
  Future<ImagenCrudaPaciente> capturarFotografia() async {
    final video = _elementoVideo;
    if (_liberada || video == null || _flujoMedia == null) {
      throw const ErrorCamaraWeb(
        tipo: TipoErrorCamaraWeb.errorCaptura,
        mensaje: 'La cámara ya no está activa. Intenta abrirla nuevamente.',
      );
    }

    var anchoOriginal =
        video.getProperty<JSNumber?>('videoWidth'.toJS)?.toDartInt ?? 0;
    var altoOriginal =
        video.getProperty<JSNumber?>('videoHeight'.toJS)?.toDartInt ?? 0;

    if (anchoOriginal <= 0 || altoOriginal <= 0) {
      await Future<void>.delayed(const Duration(milliseconds: 180));
      anchoOriginal =
          video.getProperty<JSNumber?>('videoWidth'.toJS)?.toDartInt ?? 0;
      altoOriginal =
          video.getProperty<JSNumber?>('videoHeight'.toJS)?.toDartInt ?? 0;
    }

    if (anchoOriginal <= 0 || altoOriginal <= 0) {
      throw const ErrorCamaraWeb(
        tipo: TipoErrorCamaraWeb.errorCaptura,
        mensaje: 'La cámara todavía se está preparando. Espera un instante e inténtalo de nuevo.',
      );
    }

    final factorEscala = math.min(
      1.0,
      math.min(
        _ladoMaximoCaptura / anchoOriginal,
        _ladoMaximoCaptura / altoOriginal,
      ),
    );
    final anchoFinal = math.max(1, (anchoOriginal * factorEscala).round());
    final altoFinal = math.max(1, (altoOriginal * factorEscala).round());

    final documento = globalContext.getProperty<JSObject>('document'.toJS);
    final lienzo = documento.callMethod<JSObject>(
      'createElement'.toJS,
      'canvas'.toJS,
    );
    lienzo.setProperty('width'.toJS, anchoFinal.toJS);
    lienzo.setProperty('height'.toJS, altoFinal.toJS);

    final contexto = lienzo.callMethod<JSObject?>('getContext'.toJS, '2d'.toJS);
    if (contexto == null) {
      throw const ErrorCamaraWeb(
        tipo: TipoErrorCamaraWeb.errorCaptura,
        mensaje: 'No se pudo procesar la fotografía capturada en el navegador.',
      );
    }

    // Mantiene la misma orientacion tipo espejo que vio el paciente en la vista previa.
    contexto.callMethod<JSAny?>('translate'.toJS, anchoFinal.toJS, 0.toJS);
    contexto.callMethod<JSAny?>('scale'.toJS, (-1).toJS, 1.toJS);
    contexto.callMethodVarArgs<JSAny?>('drawImage'.toJS, <JSAny?>[
      video,
      0.toJS,
      0.toJS,
      anchoFinal.toJS,
      altoFinal.toJS,
    ]);

    final datosUrl = lienzo
        .callMethod<JSString>(
          'toDataURL'.toJS,
          'image/jpeg'.toJS,
          _calidadJpeg.toJS,
        )
        .toDart;
    final indiceComa = datosUrl.indexOf(',');
    if (indiceComa < 0 || indiceComa + 1 >= datosUrl.length) {
      throw const ErrorCamaraWeb(
        tipo: TipoErrorCamaraWeb.errorCaptura,
        mensaje: 'No se pudo generar la fotografía capturada.',
      );
    }

    final bytes = base64Decode(datosUrl.substring(indiceComa + 1));
    if (bytes.isEmpty) {
      throw const ErrorCamaraWeb(
        tipo: TipoErrorCamaraWeb.errorCaptura,
        mensaje: 'La fotografía capturada resultó vacía. Inténtalo nuevamente.',
      );
    }

    return ImagenCrudaPaciente(bytes: bytes, nombreArchivo: 'foto_camara.jpg');
  }

  @override
  Future<void> liberar() async {
    _liberada = true;

    final flujo = _flujoMedia;
    _flujoMedia = null;
    if (flujo != null) {
      _detenerFlujo(flujo);
    }

    final video = _elementoVideo;
    _elementoVideo = null;
    if (video != null) {
      try {
        video.callMethod<JSAny?>('pause'.toJS);
      } catch (_) {}
      try {
        video.setProperty('srcObject'.toJS, null);
      } catch (_) {}
    }
  }

  void _detenerFlujo(JSObject flujo) {
    try {
      final pistas = flujo.callMethod<JSArray<JSObject>?>('getTracks'.toJS);
      if (pistas == null) return;
      for (final pista in pistas.toDart) {
        try {
          pista.callMethod<JSAny?>('stop'.toJS);
        } catch (_) {}
      }
    } catch (_) {}
  }

  String _extraerNombreErrorDom(Object error) {
    try {
      final jsObjeto = error as JSObject;
      final nombre = jsObjeto.getProperty<JSString?>('name'.toJS)?.toDart;
      if (nombre != null && nombre.isNotEmpty) {
        return nombre.toLowerCase();
      }
    } catch (_) {}
    return error.toString().toLowerCase();
  }

  ErrorCamaraWeb _traducirErrorMedia(Object error) {
    final nombre = _extraerNombreErrorDom(error);

    if (nombre.contains('notallowederror') ||
        nombre.contains('permissiondeniederror') ||
        nombre.contains('securityerror') ||
        nombre.contains('permission denied')) {
      return const ErrorCamaraWeb(
        tipo: TipoErrorCamaraWeb.permisoDenegado,
        mensaje: 'Permiso de cámara denegado. Habilita el acceso a la cámara en tu navegador e inténtalo de nuevo.',
      );
    }

    if (nombre.contains('notfounderror') ||
        nombre.contains('devicesnotfounderror') ||
        nombre.contains('requested device not found')) {
      return const ErrorCamaraWeb(
        tipo: TipoErrorCamaraWeb.sinCamara,
        mensaje: 'No se encontró ninguna cámara conectada en este dispositivo.',
      );
    }

    if (nombre.contains('notreadableerror') ||
        nombre.contains('trackstarterror') ||
        nombre.contains('aborterror')) {
      return const ErrorCamaraWeb(
        tipo: TipoErrorCamaraWeb.camaraOcupada,
        mensaje: 'La cámara está siendo utilizada por otra aplicación o no pudo iniciarse.',
      );
    }

    return const ErrorCamaraWeb(
      tipo: TipoErrorCamaraWeb.errorInicializacion,
      mensaje: 'No se pudo inicializar la cámara en este navegador. Inténtalo nuevamente.',
    );
  }
}
