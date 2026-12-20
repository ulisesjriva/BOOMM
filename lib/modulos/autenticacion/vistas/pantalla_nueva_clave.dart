import 'package:flutter/material.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/utilidades/traductor_errores_supabase.dart';
import 'package:boom/modulos/autenticacion/modelos/enlace_autenticacion.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_enlace_autenticacion.dart';
import 'package:boom/modulos/autenticacion/controladores/controlador_nueva_clave.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_iniciar_sesion.dart';

/// Pantalla para establecer y confirmar la nueva contrasena tras abrir el enlace de recuperacion,
/// con lienzo vectorial nativo y estetica corporativa completa.
class PantallaNuevaClave extends StatefulWidget {
  final EnlaceAutenticacion? enlace;

  const PantallaNuevaClave({super.key, this.enlace, this.servicio});

  final ServicioEnlaceAutenticacion? servicio;

  @override
  State<PantallaNuevaClave> createState() => _PantallaNuevaClaveState();
}

class _PantallaNuevaClaveState extends State<PantallaNuevaClave> {
  final _claveFormulario = GlobalKey<FormState>();
  final _controladorNuevaClave = TextEditingController();
  final _controladorConfirmarClave = TextEditingController();

  late final ControladorNuevaClave _controlador;
  bool _mostrarNuevaClave = false;
  bool _mostrarConfirmarClave = false;
  bool _mostrandoConfirmacion = false;

  bool get _enlaceValidado => _controlador.enlaceValidado;
  bool get _estaValidando => _controlador.estaValidando;
  bool get _estaGuardando =>
      _controlador.estaGuardando || _mostrandoConfirmacion;
  String? get _mensajeEnlace => _controlador.mensajeEnlace;
  bool get _ocupado => _controlador.ocupado || _mostrandoConfirmacion;

  @override
  void initState() {
    super.initState();
    _controlador = ControladorNuevaClave(servicio: widget.servicio);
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
    _controladorNuevaClave.dispose();
    _controladorConfirmarClave.dispose();
    super.dispose();
  }

  void _irAlLogin() {
    Navigator.of(context).pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(builder: (_) => const PantallaIniciarSesion()),
      (_) => false,
    );
  }

  Future<void> _validarEnlace() async {
    if (_ocupado) return;
    await _controlador.validarEnlace(widget.enlace);
  }

  Future<void> _guardarNuevaContrasena() async {
    if (_ocupado ||
        !_enlaceValidado ||
        !(_claveFormulario.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();
    final guardada = await _controlador.guardarClave(
      _controladorNuevaClave.text,
    );
    if (!mounted || !guardada) return;
    _controladorNuevaClave.clear();
    _controladorConfirmarClave.clear();
    setState(() => _mostrandoConfirmacion = true);
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (contextoDialogo) => AlertDialog(
          backgroundColor: context.paleta.colorSuperficie,
          icon: Icon(
            Icons.check_circle_outline_rounded,
            color: context.paleta.colorExito,
            size: 42,
          ),
          title: Text(
            contextoDialogo.tr('Contraseña actualizada', 'Password updated'),
          ),
          content: Text(
            contextoDialogo.tr(
              'Tu contraseña se actualizó correctamente. Inicia sesión para continuar.',
              'Your password was updated successfully. Sign in to continue.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(contextoDialogo),
              child: Text(contextoDialogo.tr('Iniciar sesión', 'Sign in')),
            ),
          ],
        ),
      );
      if (mounted) _irAlLogin();
    } finally {
      if (mounted) {
        setState(() => _mostrandoConfirmacion = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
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
                      onPressed: _ocupado ? null : _irAlLogin,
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

                          // Titulo y subtitulo
                          Text(
                            context.tr('Nueva contraseña', 'New password'),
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
                              'Valida el enlace de tu correo y crea una contraseña nueva.',
                              'Validate the link from your email and create a new password.',
                            ),
                            style: TextStyle(
                              fontSize: 14.5,
                              color: context.paleta.colorTextoSecundario,
                              height: 1.35,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 28),

                          if (_mensajeEnlace != null) ...[
                            Text(_mensajeEnlace!, textAlign: TextAlign.center),
                            const SizedBox(height: 16),
                          ],
                          if (!_enlaceValidado) ...[
                            OutlinedButton(
                              onPressed: _ocupado ? null : _validarEnlace,
                              child: Text(
                                _estaValidando
                                    ? context.tr('Validando…', 'Validating…')
                                    : context.tr(
                                        'Validar enlace de recuperación',
                                        'Validate recovery link',
                                      ),
                              ),
                            ),
                            const SizedBox(height: 18),
                          ],

                          // Campo Nueva contrasena
                          Text(
                            context.tr('Nueva contraseña', 'New password'),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: context.paleta.colorTexto,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _controladorNuevaClave,
                            enabled: _enlaceValidado && !_ocupado,
                            obscureText: !_mostrarNuevaClave,
                            decoration: InputDecoration(
                              hintText: '••••••••',
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _mostrarNuevaClave
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _mostrarNuevaClave = !_mostrarNuevaClave;
                                  });
                                },
                                tooltip: _mostrarNuevaClave
                                    ? context.tr(
                                        'Ocultar contraseña',
                                        'Hide password',
                                      )
                                    : context.tr(
                                        'Mostrar contraseña',
                                        'Show password',
                                      ),
                              ),
                            ),
                            validator: ControladorNuevaClave.validarClave,
                          ),
                          const SizedBox(height: 4),
                          Padding(
                            padding: const EdgeInsets.only(left: 4.0),
                            child: Text(
                              context.tr(
                                'Mínimo 11 caracteres: mayúscula, minúscula, número y símbolo',
                                'At least 11 characters: uppercase, lowercase, number, and symbol',
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                color: context.paleta.colorTextoSecundario,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Campo Confirmar contrasena
                          Text(
                            context.tr(
                              'Confirmar contraseña',
                              'Confirm password',
                            ),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: context.paleta.colorTexto,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _controladorConfirmarClave,
                            enabled: _enlaceValidado && !_ocupado,
                            obscureText: !_mostrarConfirmarClave,
                            decoration: InputDecoration(
                              hintText: '••••••••',
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _mostrarConfirmarClave
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _mostrarConfirmarClave =
                                        !_mostrarConfirmarClave;
                                  });
                                },
                                tooltip: _mostrarConfirmarClave
                                    ? context.tr(
                                        'Ocultar contraseña',
                                        'Hide password',
                                      )
                                    : context.tr(
                                        'Mostrar contraseña',
                                        'Show password',
                                      ),
                              ),
                            ),
                            validator: (valor) =>
                                TraductorErroresSupabase.validarConfirmacionClave(
                                  valor,
                                  _controladorNuevaClave.text,
                                ),
                          ),
                          const SizedBox(height: 28),

                          // Boton Guardar contrasena con flecha
                          ElevatedButton(
                            onPressed: _ocupado || !_enlaceValidado
                                ? null
                                : _guardarNuevaContrasena,
                            child: _estaGuardando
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
                                          'Guardar contraseña',
                                          'Save password',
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
