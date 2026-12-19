import 'package:flutter/material.dart';
import 'package:boom/modulos/autenticacion/controladores/controlador_verificar_correo.dart';

import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_iniciar_sesion.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_registro.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_enlace_autenticacion.dart';
import 'package:boom/modulos/autenticacion/modelos/enlace_autenticacion.dart';

/// Pantalla que solicita al usuario abrir el enlace de confirmacion enviado a su correo.
class PantallaVerificarCorreo extends StatefulWidget {
  final String correo;
  final bool esProfesional;
  final ServicioRegistro servicio;
  final EnlaceAutenticacion? enlace;
  final ServicioEnlaceAutenticacion? servicioEnlace;

  const PantallaVerificarCorreo({
    super.key,
    required this.correo,
    this.esProfesional = false,
    this.servicio = const ServicioRegistro(),
    this.enlace,
    this.servicioEnlace,
  });

  const PantallaVerificarCorreo.desdeEnlace({
    super.key,
    required EnlaceAutenticacion this.enlace,
    this.servicioEnlace,
  }) : correo = '',
       esProfesional = false,
       servicio = const ServicioRegistro();

  @override
  State<PantallaVerificarCorreo> createState() =>
      _PantallaVerificarCorreoState();
}

class _PantallaVerificarCorreoState extends State<PantallaVerificarCorreo> {
  late final ControladorVerificarCorreo _controlador;

  String? get _mensajeEnlace => _controlador.mensajeEnlace;
  bool get _confirmadoDesdeEnlace => _controlador.confirmadoDesdeEnlace;
  bool get _estaComprobando => _controlador.estaComprobando;
  bool get _estaReenviando => _controlador.estaReenviando;
  int get _segundosReenvio => _controlador.segundosReenvio;

  @override
  void initState() {
    super.initState();
    _controlador = ControladorVerificarCorreo(
      servicio: widget.servicio,
      servicioEnlace: widget.servicioEnlace,
      iniciarEspera: widget.enlace == null,
    );
    _controlador.addListener(_actualizarVista);
  }

  void _actualizarVista() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _controlador.removeListener(_actualizarVista);
    _controlador.dispose();
    super.dispose();
  }

  void _mostrarError(String mensaje) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: context.paleta.colorPrincipalOscuro,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(
          mensaje,
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
      ),
    );
  }

  Future<void> _comprobarVerificacion() async {
    if (_estaComprobando || _estaReenviando) {
      return;
    }
    final perfil = await _controlador.comprobarConfirmacion(widget.correo);
    if (!mounted) {
      return;
    }
    final error = _controlador.mensajeError;
    if (error != null) {
      _mostrarError(error);
      return;
    }
    final mensaje = perfil == null
        ? context.tr(
            'Todavía no hay una sesión confirmada para este correo en esta aplicación. '
                'Si confirmaste desde la página web, vuelve a iniciar sesión con tu correo y contraseña. '
                'La confirmación externa no inicia una sesión en este dispositivo.',
            'There is no confirmed session for this email in this app yet. '
                'If you confirmed from the web, sign in again with your email and password. '
                'External confirmation does not automatically sign in on this device.',
          )
        : context.tr(
            'Tu correo electrónico fue confirmado y tu perfil está listo.\n\n'
                'Nombre: ${perfil.nombre} ${perfil.apellido}\n'
                'Rol: ${perfil.rol}\n'
                'Estado de la cuenta: ${perfil.cuentaActiva ? "activa" : "desactivada"}\n'
                'Aprobación: ${perfil.aprobacion}',
            'Your email has been confirmed and your profile is ready.\n\n'
                'Name: ${perfil.nombre} ${perfil.apellido}\n'
                'Role: ${perfil.rol}\n'
                'Account status: ${perfil.cuentaActiva ? "active" : "deactivated"}\n'
                'Approval: ${perfil.aprobacion}',
          );
    await showDialog<void>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        backgroundColor: context.paleta.colorSuperficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          perfil == null
              ? contextoDialogo.tr(
                  'Confirmación pendiente en esta aplicación',
                  'Confirmation pending in this app',
                )
              : contextoDialogo.tr(
                  'Correo y perfil comprobados',
                  'Email and profile verified',
                ),
        ),
        content: Text(mensaje),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contextoDialogo),
            child: Text(contextoDialogo.tr('Entendido', 'Got it')),
          ),
        ],
      ),
    );
  }

  Future<void> _reenviarEnlace() async {
    if (_estaReenviando || _estaComprobando || _segundosReenvio > 0) {
      return;
    }
    final aceptado = await _controlador.reenviarEnlace(widget.correo);
    if (!mounted) {
      return;
    }
    if (aceptado) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: context.paleta.colorPrincipalOscuro,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Text(
            context.tr(
              'Solicitud de reenvío aceptada. Revisa tu bandeja principal y la carpeta de spam.',
              'Resend request accepted. Check your inbox and spam folder.',
            ),
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
        ),
      );
    } else {
      final error = _controlador.mensajeError;
      if (error != null) {
        _mostrarError(error);
      }
    }
  }

  void _irAIniciarSesion() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const PantallaIniciarSesion()),
      (ruta) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.enlace != null) return _construirDesdeEnlace();
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FondoDecorativoBloom(
        mostrarHojas: true,
        mostrarCorazones: true,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 24.0,
              vertical: 20.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 20),

                // Ilustracion o contenedor con icono de correo
                Center(
                  child: Container(
                    width: 90,
                    height: 90,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: context.paleta.colorLavanda,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.mark_email_unread_outlined,
                      size: 46,
                      color: context.paleta.colorPrincipal,
                    ),
                  ),
                ),
                const SizedBox(height: 28),

                Text(
                  context.tr('Revisa tu correo', 'Check your email'),
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorTexto,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  context.tr(
                    'Revisa el mensaje de confirmación enviado al correo indicado. Si la dirección ya tenía una cuenta, es posible que no recibas un mensaje nuevo:',
                    'Check the confirmation message sent to the email below. If this address already had an account, you may not receive a new email:',
                  ),
                  style: TextStyle(
                    fontSize: 15,
                    color: context.paleta.colorTextoSecundario,
                    height: 1.35,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  widget.correo,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorPrincipalOscuro,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),

                // Tarjeta explicativa sobre el proceso
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: context.paleta.colorSuperficie,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.paleta.colorBorde),
                  ),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.touch_app_outlined,
                            color: context.paleta.colorPrincipal,
                            size: 20,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              context.tr(
                                'Haz clic en el enlace del mensaje para activar tu cuenta antes de iniciar sesión.',
                                'Click the link in the email to activate your account before signing in.',
                              ),
                              style: TextStyle(
                                fontSize: 13.5,
                                color: context.paleta.colorTexto,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (widget.esProfesional) ...[
                        Divider(height: 20, color: context.paleta.colorBorde),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.admin_panel_settings_outlined,
                              color: context.paleta.colorAdvertencia,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                context.tr(
                                  'Aviso: Tu cuenta profesional requerirá validación de credenciales por el administrador antes de recibir citas.',
                                  'Notice: Your professional account requires credential verification by an administrator before receiving appointments.',
                                ),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: context.paleta.colorTexto,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 36),

                // Boton principal Comprobar verificacion
                ElevatedButton(
                  onPressed: _estaComprobando || _estaReenviando
                      ? null
                      : _comprobarVerificacion,
                  child: _estaComprobando
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          context.tr(
                            'Ya verifiqué mi correo',
                            'I verified my email',
                          ),
                        ),
                ),
                const SizedBox(height: 14),

                // Boton Reenviar enlace
                OutlinedButton(
                  onPressed:
                      _estaReenviando ||
                          _estaComprobando ||
                          _segundosReenvio > 0
                      ? null
                      : _reenviarEnlace,
                  child: Text(
                    _estaReenviando
                        ? context.tr(
                            'Solicitando reenvío...',
                            'Requesting resend...',
                          )
                        : _segundosReenvio > 0
                        ? context.tr(
                            'Reenviar en ${_segundosReenvio}s',
                            'Resend in ${_segundosReenvio}s',
                          )
                        : context.tr('Reenviar enlace', 'Resend link'),
                  ),
                ),
                const SizedBox(height: 20),

                // Enlace Volver a iniciar sesion
                Center(
                  child: TextButton(
                    onPressed: _irAIniciarSesion,
                    child: Text(
                      context.tr('Volver a iniciar sesión', 'Back to sign in'),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmarDesdeEnlace() async {
    await _controlador.confirmarEnlace(widget.enlace);
  }

  Widget _construirDesdeEnlace() {
    final esValido =
        widget.enlace?.tipo == TipoEnlaceAutenticacion.confirmacion;
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: context.paleta.colorFondo,
        body: FondoDecorativoBloom(
          mostrarHojas: true,
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      _confirmadoDesdeEnlace
                          ? Icons.mark_email_read_outlined
                          : Icons.mark_email_unread_outlined,
                      size: 70,
                      color: context.paleta.colorPrincipal,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      _confirmadoDesdeEnlace
                          ? context.tr(
                              'Tu correo está confirmado',
                              'Your email is confirmed',
                            )
                          : esValido
                          ? context.tr(
                              'Confirma tu correo',
                              'Confirm your email',
                            )
                          : context.tr('Enlace no válido', 'Invalid link'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _mensajeEnlace ??
                          (esValido
                              ? context.tr(
                                  'Pulsa el botón para confirmar tu correo electrónico. Después podrás iniciar sesión.',
                                  'Tap the button to confirm your email address. Then you will be able to sign in.',
                                )
                              : context.tr(
                                  'Abre el enlace más reciente del correo o solicita uno nuevo desde la aplicación.',
                                  'Open the latest link from your email or request a new one from the app.',
                                )),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    if (esValido && !_confirmadoDesdeEnlace)
                      ElevatedButton(
                        onPressed: _estaComprobando
                            ? null
                            : _confirmarDesdeEnlace,
                        child: Text(
                          _estaComprobando
                              ? context.tr('Confirmando…', 'Confirming…')
                              : context.tr(
                                  'Confirmar mi correo',
                                  'Confirm my email',
                                ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _estaComprobando ? null : _irAIniciarSesion,
                      child: Text(
                        context.tr(
                          'Volver a iniciar sesión',
                          'Back to sign in',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
