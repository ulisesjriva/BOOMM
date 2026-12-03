import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/modulos/paciente/servicios/capturador_camara_web.dart';
import 'package:boom/modulos/paciente/servicios/servicio_perfil_paciente.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Dialogo modal para capturar una fotografia real desde la webcam en Chrome / Flutter Web.
/// Muestra vista previa en vivo, permite capturar o cancelar y libera siempre la camara al salir.
class DialogoCamaraWebPaciente extends StatefulWidget {
  final FabricaSesionCamaraWeb fabricaSesion;

  const DialogoCamaraWebPaciente({
    super.key,
    this.fabricaSesion = crearSesionCamaraWeb,
  });

  /// Abre el dialogo y devuelve la imagen cruda capturada, o null si el paciente cancela.
  static Future<ImagenCrudaPaciente?> mostrar(
    BuildContext context, {
    FabricaSesionCamaraWeb? fabricaSesion,
  }) {
    return showDialog<ImagenCrudaPaciente?>(
      context: context,
      barrierDismissible: true,
      builder: (_) => DialogoCamaraWebPaciente(
        fabricaSesion: fabricaSesion ?? crearSesionCamaraWeb,
      ),
    );
  }

  @override
  State<DialogoCamaraWebPaciente> createState() =>
      _DialogoCamaraWebPacienteState();
}

class _DialogoCamaraWebPacienteState extends State<DialogoCamaraWebPaciente> {
  SesionCamaraWeb? _sesion;
  bool _iniciando = true;
  bool _capturando = false;
  ErrorCamaraWeb? _errorInicializacion;
  String? _errorCaptura;

  @override
  void initState() {
    super.initState();
    unawaited(_iniciarCamara());
  }

  Future<void> _iniciarCamara() async {
    await _liberarSesionActual();
    if (!mounted) return;

    setState(() {
      _iniciando = true;
      _errorInicializacion = null;
      _errorCaptura = null;
    });

    final sesion = widget.fabricaSesion();
    _sesion = sesion;

    try {
      await sesion.iniciar();
      if (!mounted) {
        await sesion.liberar();
        return;
      }
      if (!identical(_sesion, sesion)) {
        await sesion.liberar();
        return;
      }
      setState(() {
        _iniciando = false;
      });
    } on ErrorCamaraWeb catch (error) {
      await _liberarSesionSiCoincide(sesion);
      if (!mounted) return;
      setState(() {
        _iniciando = false;
        _errorInicializacion = error;
      });
    } catch (_) {
      await _liberarSesionSiCoincide(sesion);
      if (!mounted) return;
      setState(() {
        _iniciando = false;
        _errorInicializacion = const ErrorCamaraWeb(
          tipo: TipoErrorCamaraWeb.errorInicializacion,
          mensaje: 'No se pudo inicializar la cámara en este navegador. Inténtalo nuevamente.',
        );
      });
    }
  }

  Future<void> _liberarSesionSiCoincide(SesionCamaraWeb sesion) async {
    if (identical(_sesion, sesion)) {
      _sesion = null;
    }
    try {
      await sesion.liberar();
    } catch (_) {}
  }

  Future<void> _liberarSesionActual() async {
    final sesion = _sesion;
    _sesion = null;
    if (sesion == null) return;
    try {
      await sesion.liberar();
    } catch (_) {}
  }

  Future<void> _capturar() async {
    final sesion = _sesion;
    if (_iniciando || _capturando || sesion == null) return;

    setState(() {
      _capturando = true;
      _errorCaptura = null;
    });

    try {
      final imagen = await sesion.capturarFotografia();
      await _liberarSesionActual();
      if (!mounted) return;
      Navigator.of(context).pop(imagen);
    } on ErrorCamaraWeb catch (error) {
      if (!mounted) return;
      setState(() {
        _capturando = false;
        _errorCaptura = error.mensaje;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _capturando = false;
        _errorCaptura =
            'No se pudo capturar la fotografía. Inténtalo nuevamente.';
      });
    }
  }

  Future<void> _cancelar() async {
    if (_capturando) return;
    await _liberarSesionActual();
    if (!mounted) return;
    Navigator.of(context).pop(null);
  }

  @override
  void dispose() {
    unawaited(_liberarSesionActual());
    super.dispose();
  }

  IconData _iconoParaError(TipoErrorCamaraWeb tipo) {
    switch (tipo) {
      case TipoErrorCamaraWeb.permisoDenegado:
        return Icons.no_photography_outlined;
      case TipoErrorCamaraWeb.sinCamara:
        return Icons.videocam_off_outlined;
      case TipoErrorCamaraWeb.camaraOcupada:
        return Icons.photo_camera_front_outlined;
      case TipoErrorCamaraWeb.noSoportada:
      case TipoErrorCamaraWeb.errorInicializacion:
      case TipoErrorCamaraWeb.errorCaptura:
        return Icons.error_outline_rounded;
    }
  }

  String _tituloParaError(TipoErrorCamaraWeb tipo) {
    switch (tipo) {
      case TipoErrorCamaraWeb.permisoDenegado:
        return 'Permiso de cámara denegado';
      case TipoErrorCamaraWeb.sinCamara:
        return 'No se encontró una cámara';
      case TipoErrorCamaraWeb.camaraOcupada:
        return 'Cámara no disponible';
      case TipoErrorCamaraWeb.noSoportada:
        return 'Cámara web no disponible';
      case TipoErrorCamaraWeb.errorInicializacion:
      case TipoErrorCamaraWeb.errorCaptura:
        return 'No se pudo iniciar la cámara';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      key: const Key('dialogoCamaraWebPaciente'),
      backgroundColor: TemaPsicobloom.colorSuperficie,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: TemaPsicobloom.colorLavanda,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.photo_camera_outlined,
                      color: TemaPsicobloom.colorPrincipal,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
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
                    key: const Key('botonCerrarCamaraWeb'),
                    tooltip: 'Cerrar',
                    onPressed: _capturando ? null : _cancelar,
                    icon: const Icon(
                      Icons.close_rounded,
                      color: TemaPsicobloom.colorTextoSecundario,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_errorInicializacion != null)
                _construirVistaError(_errorInicializacion!)
              else
                _construirVistaCamara(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirVistaCamara() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: Container(
              color: const Color(0xFF1A1626),
              child: _iniciando
                  ? const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(
                          color: TemaPsicobloom.colorLavanda,
                        ),
                        SizedBox(height: 14),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            'Solicitando acceso a la cámara...',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                    )
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        KeyedSubtree(
                          key: const Key('vistaPreviaCamaraWeb'),
                          child:
                              _sesion?.construirVistaPrevia() ??
                              const SizedBox.shrink(),
                        ),
                        IgnorePointer(
                          child: Center(
                            child: LayoutBuilder(
                              builder: (context, restricciones) {
                                final diametro =
                                    restricciones.biggest.shortestSide * 0.72;
                                return Container(
                                  width: diametro,
                                  height: diametro,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.65,
                                      ),
                                      width: 2,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Centra tu rostro dentro del círculo y pulsa «Tomar foto».',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            color: TemaPsicobloom.colorTextoSecundario,
          ),
        ),
        if (_errorCaptura != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: TemaPsicobloom.colorFondoError,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _errorCaptura!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                color: TemaPsicobloom.colorError,
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const Key('botonCancelarCamaraWeb'),
                onPressed: _capturando ? null : _cancelar,
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
                child: const Text('Cancelar'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                key: const Key('botonCapturarFotoWeb'),
                onPressed: (_iniciando || _capturando) ? null : _capturar,
                style: ElevatedButton.styleFrom(minimumSize: const Size(0, 46)),
                icon: _capturando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.camera_alt_outlined, size: 19),
                label: Text(_capturando ? 'Capturando...' : 'Tomar foto'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _construirVistaError(ErrorCamaraWeb error) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const Key('panelErrorCamaraWeb'),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          decoration: BoxDecoration(
            color: TemaPsicobloom.colorFondoError,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Icon(
                _iconoParaError(error.tipo),
                size: 40,
                color: TemaPsicobloom.colorError,
              ),
              const SizedBox(height: 12),
              Text(
                _tituloParaError(error.tipo),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.bold,
                  color: TemaPsicobloom.colorTexto,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                error.mensaje,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: TemaPsicobloom.colorTextoSecundario,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const Key('botonCerrarErrorCamaraWeb'),
                onPressed: _cancelar,
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
                child: const Text('Cerrar'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                key: const Key('botonReintentarCamaraWeb'),
                onPressed: _iniciarCamara,
                style: ElevatedButton.styleFrom(minimumSize: const Size(0, 46)),
                icon: const Icon(Icons.refresh_rounded, size: 19),
                label: const Text('Reintentar'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
