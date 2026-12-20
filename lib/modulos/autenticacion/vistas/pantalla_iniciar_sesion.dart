import 'package:flutter/material.dart';
import 'package:boom/modulos/autenticacion/controladores/controlador_inicio_sesion.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_inicio_sesion.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/autenticacion/vistas/navegador_roles.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_estado_cuenta.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/componentes/icono_google.dart';
import 'package:boom/nucleo/componentes/selector_idioma_acceso.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/utilidades/traductor_errores_supabase.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_recuperar_clave.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_registro_paso_uno.dart';

/// Inicio de sesion real con correo y clave, conservando la identidad visual.
/// La opcion Google usa OAuth de Supabase igual que el acceso con correo.
class PantallaIniciarSesion extends StatefulWidget {
  const PantallaIniciarSesion({
    super.key,
    this.servicio = const ServicioInicioSesion(),
    this.servicioSesion = const ServicioSesion(),
    this.controlador,
  });

  final ServicioInicioSesion servicio;
  final ServicioSesion servicioSesion;
  final ControladorInicioSesion? controlador;

  @override
  State<PantallaIniciarSesion> createState() => _PantallaIniciarSesionState();
}

class _PantallaIniciarSesionState extends State<PantallaIniciarSesion>
    with WidgetsBindingObserver {
  final _claveFormulario = GlobalKey<FormState>();
  final _controladorCorreo = TextEditingController();
  final _controladorClave = TextEditingController();

  late final ControladorInicioSesion _controladorInicioSesion;
  late final bool _creaControladorPropio;

  bool _mostrarClave = false;
  bool _navegandoGoogle = false;
  bool get _estaCargando => _controladorInicioSesion.estaCargando;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _creaControladorPropio = widget.controlador == null;
    _controladorInicioSesion =
        widget.controlador ??
        ControladorInicioSesion(
          servicio: widget.servicio,
          servicioSesion: widget.servicioSesion,
        );
    _controladorInicioSesion.addListener(_actualizarVista);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controladorInicioSesion.verificarSesionAlReanudar();
    }
  }

  void _mostrarAvisoError(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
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
  }

  Widget _construirDestinoGoogle(ResultadoResolucionSesion resultado) {
    if (resultado.estado == EstadoResolucionSesion.autenticado &&
        resultado.perfil != null) {
      return NavegadorRoles.construirDestinoPorPerfil(
        resultado.perfil!,
        servicioSesion: widget.servicioSesion,
      );
    }
    return PantallaEstadoCuenta(
      perfil: resultado.perfil,
      mensaje:
          resultado.mensaje ??
          context.tr(
            'Tu cuenta está inactiva. Contacta al administrador de PsicoBloom.',
            'Your account is inactive. Contact the PsicoBloom administrator.',
          ),
      servicioSesion: widget.servicioSesion,
    );
  }

  void _actualizarVista() {
    if (!mounted) return;
    setState(() {});
    final errorGoogle = _controladorInicioSesion.tomarErrorGoogle();
    if (errorGoogle != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _mostrarAvisoError(errorGoogle);
      });
    }
    final resultadoGoogle = _controladorInicioSesion.resultadoGoogle;
    if (resultadoGoogle != null && !_navegandoGoogle) {
      _navegandoGoogle = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil<void>(
          MaterialPageRoute<void>(
            builder: (context) => _construirDestinoGoogle(resultadoGoogle),
          ),
          (ruta) => false,
        );
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controladorInicioSesion.removeListener(_actualizarVista);
    if (_creaControladorPropio) {
      _controladorInicioSesion.dispose();
    }
    _controladorCorreo.dispose();
    _controladorClave.dispose();
    super.dispose();
  }

  Future<void> _ejecutarInicioSesion() async {
    if (_estaCargando ||
        !(_claveFormulario.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();
    final perfil = await _controladorInicioSesion.iniciarSesion(
      correo: _controladorCorreo.text,
      clave: _controladorClave.text,
    );
    if (!mounted) return;

    if (perfil == null) {
      final mensaje = _controladorInicioSesion.mensajeError;
      if (mensaje == null) return;
      _mostrarAvisoError(mensaje);
      return;
    }

    _controladorClave.clear();
    Navigator.of(context).pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(
        builder: (context) => NavegadorRoles.construirDestinoPorPerfil(
          perfil,
          servicioSesion: widget.servicioSesion,
        ),
      ),
      (ruta) => false,
    );
  }

  Future<void> _continuarConGoogle() async {
    if (_estaCargando) return;
    FocusScope.of(context).unfocus();
    final inicioCorrecto = await _controladorInicioSesion.iniciarConGoogle();
    if (!mounted || inicioCorrecto) return;
    final mensaje = _controladorInicioSesion.mensajeError;
    if (mensaje == null) return;
    _mostrarAvisoError(mensaje);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_estaCargando,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: FondoDecorativoBloom(
          mostrarHojas: true,
          mostrarCorazones: true,
          child: SafeArea(
            child: Column(
              children: [
                // Barra superior transparente con boton de regreso y selector ES|EN
                Padding(
                  padding: const EdgeInsets.fromLTRB(8.0, 4.0, 16.0, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_rounded),
                        color: context.paleta.colorTexto,
                        onPressed: _estaCargando
                            ? null
                            : () => Navigator.pop(context),
                        tooltip: context.tr('Regresar', 'Back'),
                      ),
                      const SelectorIdiomaAcceso(),
                    ],
                  ),
                ),

                // Contenido con desplazamiento
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24.0,
                      vertical: 4.0,
                    ),
                    child: Form(
                      key: _claveFormulario,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Mascota oficial de PsicoBloom
                          Center(
                            child: Container(
                              width: 105,
                              height: 105,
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
                          const SizedBox(height: 12),

                          // Nombre de marca y subtitulo aprobados
                          Text(
                            'PsicoBloom',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: context.paleta.colorPrincipalOscuro,
                              letterSpacing: -0.5,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            context.tr(
                              'Encuentra atención psicológica\ncerca de ti.',
                              'Find psychological care\nnear you.',
                            ),
                            style: TextStyle(
                              fontSize: 13.5,
                              color: context.paleta.colorTextoSecundario,
                              height: 1.25,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),

                          // Titulo Iniciar sesion y saludo
                          Text(
                            context.tr('Iniciar sesión', 'Log in'),
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: context.paleta.colorTexto,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            context.tr(
                              'Qué gusto verte de nuevo',
                              'Great to see you again',
                            ),
                            style: TextStyle(
                              fontSize: 14,
                              color: context.paleta.colorTextoSecundario,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 20),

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
                            enabled: !_estaCargando,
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
                          const SizedBox(height: 16),

                          // Campo Contrasena
                          Text(
                            context.tr('Contraseña', 'Password'),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: context.paleta.colorTexto,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _controladorClave,
                            enabled: !_estaCargando,
                            obscureText: !_mostrarClave,
                            decoration: InputDecoration(
                              hintText: '••••••••',
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _mostrarClave
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _mostrarClave = !_mostrarClave;
                                  });
                                },
                                tooltip: _mostrarClave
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
                            validator: (valor) {
                              if (valor == null || valor.isEmpty) {
                                return context.tr(
                                  'Ingresa tu contraseña para continuar.',
                                  'Enter your password to continue.',
                                );
                              }
                              if (valor.length < 6) {
                                return context.tr(
                                  'La contraseña debe tener al menos 6 caracteres.',
                                  'Password must be at least 6 characters long.',
                                );
                              }
                              return null;
                            },
                          ),

                          // Enlace a recuperar contrasena
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _estaCargando
                                  ? null
                                  : () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              const PantallaRecuperarClave(),
                                        ),
                                      );
                                    },
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                              ),
                              child: Text(
                                context.tr(
                                  '¿Olvidaste tu contraseña?',
                                  'Forgot your password?',
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Boton principal Iniciar sesion con flecha
                          ElevatedButton(
                            onPressed: _estaCargando
                                ? null
                                : _ejecutarInicioSesion,
                            child: _estaCargando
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
                                        context.tr('Iniciar sesión', 'Log in'),
                                      ),
                                      const SizedBox(width: 8),
                                      const Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 20,
                                      ),
                                    ],
                                  ),
                          ),
                          const SizedBox(height: 18),

                          // Separador "o"
                          Row(
                            children: [
                              Expanded(
                                child: Divider(
                                  color: context.paleta.colorBorde,
                                  thickness: 1,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                child: Text(
                                  context.tr('o', 'or'),
                                  style: TextStyle(
                                    color: context.paleta.colorTextoSecundario,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Divider(
                                  color: context.paleta.colorBorde,
                                  thickness: 1,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),

                          // Boton Continuar con Google
                          OutlinedButton(
                            onPressed: _estaCargando
                                ? null
                                : _continuarConGoogle,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: context.paleta.colorTexto,
                              side: BorderSide(
                                color: context.paleta.colorBorde,
                                width: 1.2,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (_controladorInicioSesion
                                    .verificandoSesionGoogle)
                                  SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: context.paleta.colorPrincipal,
                                    ),
                                  )
                                else
                                  const IconoGoogle(tamano: 20),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Text(
                                    _controladorInicioSesion
                                            .verificandoSesionGoogle
                                        ? context.tr(
                                            'Verificando sesión…',
                                            'Verifying session…',
                                          )
                                        : _estaCargando
                                        ? context.tr(
                                            'Conectando con Google…',
                                            'Connecting with Google…',
                                          )
                                        : context.tr(
                                            'Continuar con Google',
                                            'Continue with Google',
                                          ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: context.paleta.colorTexto,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Enlace a registro
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                context.tr(
                                  '¿No tienes una cuenta? ',
                                  'Don\'t have an account? ',
                                ),
                                style: TextStyle(
                                  color: context.paleta.colorTextoSecundario,
                                  fontSize: 13.5,
                                ),
                              ),
                              GestureDetector(
                                onTap: _estaCargando
                                    ? null
                                    : () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) =>
                                                const PantallaRegistroPasoUno(),
                                          ),
                                        );
                                      },
                                child: Text(
                                  context.tr('Regístrate', 'Sign up'),
                                  style: TextStyle(
                                    color: context.paleta.colorPrincipal,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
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
