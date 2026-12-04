import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import 'package:boom/modulos/paciente/servicios/servicio_perfil_paciente.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

int _contadorVistaCamaraWeb = 0;

void _registrarDiagnosticoCamaraWeb(String mensaje) {
  if (kDebugMode) {
    debugPrint('[PsicoBloom][CamaraWeb] $mensaje');
  }
}

/// Abre un diálogo con vista previa en vivo de la cámara del navegador.
/// Nunca abre el explorador de archivos; si ocurre un error de permisos o no hay
/// cámara disponible, lanza [ErrorPerfilPaciente] con un mensaje breve y claro.
Future<ImagenCrudaPaciente?> mostrarDialogoCamaraWebImpl(
  BuildContext context,
) async {
  final resultado = await showDialog<_ResultadoCamaraWeb>(
    context: context,
    barrierDismissible: true,
    builder: (contextoDialogo) => const _DialogoCamaraWeb(),
  );

  if (resultado == null || resultado.cancelada) {
    return null;
  }
  if (resultado.mensajeError != null) {
    throw ErrorPerfilPaciente(resultado.mensajeError!);
  }
  return resultado.imagen;
}

class _ResultadoCamaraWeb {
  final ImagenCrudaPaciente? imagen;
  final String? mensajeError;
  final bool cancelada;

  const _ResultadoCamaraWeb.capturada(this.imagen)
    : mensajeError = null,
      cancelada = false;

  const _ResultadoCamaraWeb.error(this.mensajeError)
    : imagen = null,
      cancelada = false;

  const _ResultadoCamaraWeb.cancelada()
    : imagen = null,
      mensajeError = null,
      cancelada = true;
}

class _DialogoCamaraWeb extends StatefulWidget {
  const _DialogoCamaraWeb();

  @override
  State<_DialogoCamaraWeb> createState() => _DialogoCamaraWebState();
}

class _DialogoCamaraWebState extends State<_DialogoCamaraWeb> {
  static const int _dimensionMaximaCaptura = 1024;
  static const int _readyStateDatosActuales = 2; // HAVE_CURRENT_DATA

  late final String _idVistaVideo;
  late final web.HTMLVideoElement _elementoVideo;
  web.MediaStream? _flujoCamara;
  bool _estaIniciando = true;
  bool _capturando = false;
  bool _camaraLiberada = false;
  String? _mensajeError;

  @override
  void initState() {
    super.initState();
    _contadorVistaCamaraWeb++;
    _idVistaVideo = 'psicobloom-camara-web-$_contadorVistaCamaraWeb';
    _elementoVideo = web.HTMLVideoElement()
      ..autoplay = true
      ..muted = true
      ..playsInline = true
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.objectFit = 'cover'
      ..style.borderRadius = '16px'
      ..style.backgroundColor = '#1F1A2B';

    ui_web.platformViewRegistry.registerViewFactory(
      _idVistaVideo,
      (int idVista) => _elementoVideo,
    );

    unawaited(_iniciarCamara());
  }

  Future<void> _iniciarCamara() async {
    try {
      final mediaDevices = web.window.navigator.mediaDevices;
      web.MediaStream flujo;
      try {
        flujo = await mediaDevices
            .getUserMedia(
              web.MediaStreamConstraints(
                video: <String, Object>{
                  'facingMode': 'user',
                  'width': <String, Object>{'ideal': 1024},
                  'height': <String, Object>{'ideal': 1024},
                }.jsify()!,
                audio: false.toJS,
              ),
            )
            .toDart;
      } catch (errorRestriccion) {
        if (_camaraLiberada || !mounted) {
          return;
        }
        if (!_debeReintentarSinRestricciones(errorRestriccion)) {
          rethrow;
        }
        // Respaldo genérico únicamente si la cámara no admite restricciones ideales.
        flujo = await mediaDevices
            .getUserMedia(
              web.MediaStreamConstraints(video: true.toJS, audio: false.toJS),
            )
            .toDart;
      }

      if (_camaraLiberada || !mounted) {
        _detenerFlujo(flujo);
        return;
      }

      _flujoCamara = flujo;
      _elementoVideo.srcObject = flujo;
      try {
        await _elementoVideo.play().toDart;
      } catch (_) {
        // Algunos navegadores ya reproducen automáticamente con autoplay=true.
      }

      await _esperarFrameListo();

      if (_camaraLiberada || !mounted) {
        _liberarCamara();
        return;
      }

      _registrarDiagnosticoCamaraWeb(
        'Cámara lista (${_elementoVideo.videoWidth}x${_elementoVideo.videoHeight}).',
      );
      setState(() {
        _estaIniciando = false;
        _mensajeError = null;
      });
    } catch (error) {
      _registrarDiagnosticoCamaraWeb('Error al iniciar cámara: $error');
      _liberarCamara();
      if (!mounted) return;
      setState(() {
        _estaIniciando = false;
        _mensajeError = _traducirErrorCamaraWeb(error);
      });
    }
  }

  bool _debeReintentarSinRestricciones(Object error) {
    final texto = error.toString().toLowerCase();
    if (texto.contains('notallowed') ||
        texto.contains('permission') ||
        texto.contains('denied') ||
        texto.contains('notfound') ||
        texto.contains('notreadable') ||
        texto.contains('securityerror')) {
      return false;
    }
    return true;
  }

  Future<void> _esperarFrameListo() async {
    for (var intento = 0; intento < 25; intento++) {
      if (_camaraLiberada || !mounted) return;
      if (_elementoVideo.readyState >= _readyStateDatosActuales &&
          _elementoVideo.videoWidth > 0 &&
          _elementoVideo.videoHeight > 0) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 80));
    }
  }

  String _traducirErrorCamaraWeb(Object error) {
    final texto = error.toString().toLowerCase();
    if (texto.contains('notallowed') ||
        texto.contains('permission') ||
        texto.contains('denied')) {
      return 'Permiso de cámara denegado. Habilítalo en tu navegador e inténtalo nuevamente.';
    }
    if (texto.contains('notfound') ||
        texto.contains('devicesnotfound') ||
        texto.contains('overconstrained')) {
      return 'No se encontró una cámara disponible en este dispositivo.';
    }
    if (texto.contains('notreadable') || texto.contains('trackstart')) {
      return 'La cámara está siendo utilizada por otra aplicación.';
    }
    if (texto.contains('mediadevices') ||
        texto.contains('securityerror') ||
        texto.contains('secure')) {
      return 'La cámara requiere una conexión segura (HTTPS o localhost).';
    }
    return 'No se pudo acceder a la cámara del navegador.';
  }

  Future<void> _capturarFotografia() async {
    if (_capturando || _estaIniciando || _mensajeError != null) return;

    final anchoVideo = _elementoVideo.videoWidth;
    final altoVideo = _elementoVideo.videoHeight;
    if (anchoVideo <= 0 ||
        altoVideo <= 0 ||
        _elementoVideo.readyState < _readyStateDatosActuales) {
      setState(() {
        _mensajeError = 'La cámara aún no está lista. Inténtalo de nuevo.';
      });
      return;
    }

    setState(() {
      _capturando = true;
    });

    try {
      final escala = math.min(
        1.0,
        _dimensionMaximaCaptura / math.max(anchoVideo, altoVideo),
      );
      final anchoDestino = math.max(1, (anchoVideo * escala).round());
      final altoDestino = math.max(1, (altoVideo * escala).round());

      final lienzo = web.HTMLCanvasElement()
        ..width = anchoDestino
        ..height = altoDestino;
      final contexto = lienzo.getContext('2d') as web.CanvasRenderingContext2D?;
      if (contexto == null) {
        throw const ErrorPerfilPaciente(
          'No se pudo capturar la imagen desde la cámara.',
        );
      }

      contexto.drawImage(
        _elementoVideo,
        0,
        0,
        anchoDestino.toDouble(),
        altoDestino.toDouble(),
      );

      var nombreArchivo = 'foto_camara_web.jpg';
      var bytes = _extraerBytesDesdeDataUrl(
        lienzo.toDataURL('image/jpeg', 0.88.toJS),
      );
      if (!_tieneFirmaImagenValida(bytes)) {
        nombreArchivo = 'foto_camara_web.png';
        bytes = _extraerBytesDesdeDataUrl(lienzo.toDataURL('image/png'));
      }
      if (!_tieneFirmaImagenValida(bytes)) {
        throw const ErrorPerfilPaciente(
          'No se pudo procesar la fotografía capturada en formato JPG o PNG.',
        );
      }

      _registrarDiagnosticoCamaraWeb(
        'Fotografía capturada ($nombreArchivo, ${bytes.lengthInBytes} bytes, ${anchoDestino}x$altoDestino).',
      );

      _liberarCamara();

      if (!mounted) return;
      Navigator.of(context).pop(
        _ResultadoCamaraWeb.capturada(
          ImagenCrudaPaciente(bytes: bytes, nombreArchivo: nombreArchivo),
        ),
      );
    } catch (error) {
      _registrarDiagnosticoCamaraWeb('Error al capturar fotografía: $error');
      _liberarCamara();
      if (!mounted) return;
      Navigator.of(context).pop(
        _ResultadoCamaraWeb.error(
          error is ErrorPerfilPaciente
              ? error.mensaje
              : 'No se pudo capturar la fotografía desde la cámara.',
        ),
      );
    }
  }

  Uint8List _extraerBytesDesdeDataUrl(String dataUrl) {
    final indiceComa = dataUrl.indexOf(',');
    if (indiceComa < 0) {
      return Uint8List(0);
    }
    return Uint8List.fromList(base64Decode(dataUrl.substring(indiceComa + 1)));
  }

  bool _tieneFirmaImagenValida(Uint8List bytes) {
    final esJpg =
        bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF;
    final esPng =
        bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A;
    return esJpg || esPng;
  }

  void _cancelar() {
    _liberarCamara();
    Navigator.of(context).pop(const _ResultadoCamaraWeb.cancelada());
  }

  void _detenerFlujo(web.MediaStream? flujo) {
    if (flujo == null) return;
    try {
      final pistas = flujo.getTracks().toDart;
      for (final pista in pistas) {
        pista.enabled = false;
        pista.stop();
        try {
          flujo.removeTrack(pista);
        } catch (_) {
          // Algunos navegadores ignoran removeTrack tras stop().
        }
      }
      _registrarDiagnosticoCamaraWeb(
        'Pistas de cámara detenidas (${pistas.length}).',
      );
    } catch (_) {
      // Ignora errores menores al liberar pistas ya detenidas.
    }
  }

  void _liberarCamara() {
    _camaraLiberada = true;
    final flujoVideo = _elementoVideo.srcObject;
    if (flujoVideo != null && flujoVideo.isA<web.MediaStream>()) {
      final streamVideo = flujoVideo as web.MediaStream;
      if (streamVideo != _flujoCamara) {
        _detenerFlujo(streamVideo);
      }
    }
    _detenerFlujo(_flujoCamara);
    _flujoCamara = null;
    try {
      _elementoVideo.pause();
      _elementoVideo.srcObject = null;
      _elementoVideo.removeAttribute('src');
      _elementoVideo.load();
      _elementoVideo.remove();
    } catch (_) {
      // Ignora si el elemento ya fue desmontado.
    }
  }

  @override
  void deactivate() {
    _liberarCamara();
    super.deactivate();
  }

  @override
  void dispose() {
    _liberarCamara();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          _liberarCamara();
        }
      },
      child: Dialog(
        backgroundColor: TemaPsicobloom.colorSuperficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Tomar foto',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: TemaPsicobloom.colorTexto,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Cerrar',
                      onPressed: _capturando ? null : _cancelar,
                      icon: const Icon(
                        Icons.close_rounded,
                        color: TemaPsicobloom.colorTextoSecundario,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: AspectRatio(
                    aspectRatio: 4 / 3,
                    child: Container(
                      color: const Color(0xFF1F1A2B),
                      child: _construirContenidoVistaPrevia(),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (_mensajeError != null)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      key: const Key('botonCerrarErrorCamaraWeb'),
                      onPressed: _cancelar,
                      child: const Text('Cerrar'),
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          key: const Key('botonCancelarCamaraWeb'),
                          onPressed: _capturando ? null : _cancelar,
                          child: const Text('Cancelar'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          key: const Key('botonCapturarCamaraWeb'),
                          onPressed: (_estaIniciando || _capturando)
                              ? null
                              : _capturarFotografia,
                          icon: _capturando
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.photo_camera_outlined,
                                  size: 18,
                                ),
                          label: Text(
                            _capturando ? 'Capturando...' : 'Capturar',
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _construirContenidoVistaPrevia() {
    if (_mensajeError != null) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.videocam_off_outlined,
              size: 40,
              color: Colors.white70,
            ),
            const SizedBox(height: 10),
            Text(
              _mensajeError!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13.5,
                height: 1.35,
              ),
            ),
          ],
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        HtmlElementView(viewType: _idVistaVideo),
        if (_estaIniciando)
          Container(
            color: const Color(0xCC1F1A2B),
            alignment: Alignment.center,
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
                SizedBox(height: 12),
                Text(
                  'Iniciando cámara...',
                  style: TextStyle(color: Colors.white, fontSize: 13.5),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
