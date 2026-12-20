import 'package:flutter/material.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/utilidades/traductor_errores_supabase.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_recuperacion_clave.dart';
import 'package:boom/modulos/autenticacion/controladores/controlador_recuperar_clave.dart';

/// Pantalla para solicitar el enlace de recuperacion de contrasena mediante correo,
/// con la estetica visual completa y lienzo vectorial nativo.
class PantallaRecuperarClave extends StatefulWidget {
  const PantallaRecuperarClave({
    super.key,
    this.servicio = const ServicioRecuperacionClave(),
  });

  final ServicioRecuperacionClave servicio;

  @override
  State<PantallaRecuperarClave> createState() => _PantallaRecuperarClaveState();
}

class _PantallaRecuperarClaveState extends State<PantallaRecuperarClave> {
  final _claveFormulario = GlobalKey<FormState>();
  final _controladorCorreo = TextEditingController();
  late final ControladorRecuperarClave _controlador;
  bool _mostrandoConfirmacion = false;

  bool get _estaEnviando => _controlador.estaEnviando || _mostrandoConfirmacion;

  @override
  void initState() {
    super.initState();
    _controlador = ControladorRecuperarClave(servicio: widget.servicio);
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
    _controladorCorreo.dispose();
    super.dispose();
  }

  Future<void> _enviarEnlace() async {
    if (_estaEnviando ||
        !(_claveFormulario.currentState?.validate() ?? false)) {
      return;
    }
    final correo = _controladorCorreo.text.trim();
    FocusScope.of(context).unfocus();
    final aceptada = await _controlador.solicitarEnlace(correo);
    if (!mounted) return;

    if (!aceptada) {
      final mensaje = _controlador.mensajeError;
      if (mensaje == null) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: context.paleta.colorPrincipalOscuro,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Text(
            mensaje,
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
          duration: const Duration(seconds: 6),
        ),
      );
      return;
    }

    // El bloqueo durante el dialogo es un estado de presentacion de la vista.
    setState(() => _mostrandoConfirmacion = true);
    try {
      await showDialog<void>(
        context: context,
        builder: (contextoDialogo) => AlertDialog(
          backgroundColor: context.paleta.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          icon: Icon(
            Icons.mark_email_read_outlined,
            color: context.paleta.colorPrincipal,
            size: 36,
          ),
          title: Text(context.tr('Solicitud recibida', 'Request received')),
          content: Text(
            context.tr(
              'Si existe una cuenta asociada a $correo, recibirás un correo para '
                  'restablecer tu contraseña. Revisa también la carpeta de spam.\n\n'
                  'Abre el mensaje más reciente, valida el enlace en la página de '
                  'PsicoBloom y guarda una contraseña nueva. Después vuelve a la '
                  'aplicación e inicia sesión.',
              'If an account is associated with $correo, you will receive an email '
                  'to reset your password. Check your spam folder as well.\n\n'
                  'Open the most recent message, validate the link on PsicoBloom\'s '
                  'page, and save a new password. Then return to the app and log in.',
            ),
            style: const TextStyle(height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(contextoDialogo),
              child: Text(context.tr('Entendido', 'Got it')),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _mostrandoConfirmacion = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_estaEnviando,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: FondoDecorativoBloom(
          mostrarHojas: true,
          mostrarCorazones: true,
          child: SafeArea(
            child: Column(
              children: [
                // Barra superior transparente con boton de regreso
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8.0, top: 4.0),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_rounded),
                      color: context.paleta.colorTexto,
                      onPressed: _estaEnviando
                          ? null
                          : () => Navigator.pop(context),
                      tooltip: context.tr('Regresar', 'Back'),
                    ),
                  ),
                ),

                // Contenido con formulario
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24.0,
                      vertical: 8.0,
                    ),
                    child: Form(
                      key: _claveFormulario,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 10),

                          // Mascota oficial de PsicoBloom
                          Center(
                            child: Container(
                              width: 110,
                              height: 110,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: context.paleta.colorPrincipal
                                        .withValues(alpha: 0.12),
                                    blurRadius: 18,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Image.asset(
                                'assets/imagenes/icono_psicobloom_definitivo.png',
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) =>
                                    Icon(
                                      Icons.local_florist_rounded,
                                      size: 64,
                                      color: context.paleta.colorPrincipal,
                                    ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),

                          // Titulo y descripcion del proceso de recuperacion
                          Text(
                            context.tr(
                              'Recuperar contraseña',
                              'Reset password',
                            ),
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: context.paleta.colorTexto,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            context.tr(
                              'Escribe tu correo y te enviaremos un enlace para restablecer tu contraseña.',
                              'Enter your email and we will send you a link to reset your password.',
                            ),
                            style: TextStyle(
                              fontSize: 14.5,
                              color: context.paleta.colorTextoSecundario,
                              height: 1.35,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 32),

                          // Campo Correo electronico
                          Text(
                            context.tr('Correo electrónico', 'Email address'),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: context.paleta.colorTexto,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _controladorCorreo,
                            enabled: !_estaEnviando,
                            keyboardType: TextInputType.emailAddress,
                            autocorrect: false,
                            decoration: InputDecoration(
                              hintText: context.tr(
                                'tu@correo.com',
                                'you@email.com',
                              ),
                              prefixIcon: const Icon(
                                Icons.mail_outline_rounded,
                              ),
                            ),
                            validator: TraductorErroresSupabase.validarCorreo,
                          ),
                          const SizedBox(height: 24),

                          // Boton Enviar enlace con flecha
                          ElevatedButton(
                            onPressed: _estaEnviando ? null : _enviarEnlace,
                            child: _estaEnviando
                                ? const SizedBox(
                                    height: 22,
                                    width: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: Colors.white,
                                    ),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        context.tr(
                                          'Enviar enlace',
                                          'Send reset link',
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      const Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 20,
                                      ),
                                    ],
                                  ),
                          ),
                          const SizedBox(height: 24),

                          // Enlace Volver a iniciar sesion
                          Center(
                            child: TextButton(
                              onPressed: _estaEnviando
                                  ? null
                                  : () => Navigator.pop(context),
                              child: Text(
                                context.tr(
                                  'Volver a iniciar sesión',
                                  'Back to log in',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
