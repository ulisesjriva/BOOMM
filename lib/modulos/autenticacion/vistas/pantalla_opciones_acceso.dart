import 'package:flutter/material.dart';
import 'package:boom/modulos/autenticacion/controladores/controlador_inicio_sesion.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/autenticacion/vistas/navegador_roles.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_estado_cuenta.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/componentes/icono_google.dart';
import 'package:boom/nucleo/componentes/selector_idioma_acceso.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_iniciar_sesion.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_registro_paso_uno.dart';

/// Pantalla donde el usuario elige su metodo de acceso:
/// Iniciar sesion, Crear una cuenta o Continuar con Google.
class PantallaOpcionesAcceso extends StatefulWidget {
  const PantallaOpcionesAcceso({
    super.key,
    this.servicioSesion = const ServicioSesion(),
    this.controlador,
  });

  final ServicioSesion servicioSesion;
  final ControladorInicioSesion? controlador;

  @override
  State<PantallaOpcionesAcceso> createState() => _PantallaOpcionesAccesoState();
}

class _PantallaOpcionesAccesoState extends State<PantallaOpcionesAcceso>
    with WidgetsBindingObserver {
  late final ControladorInicioSesion _controlador;
  late final bool _creaControladorPropio;
  bool _navegandoGoogle = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _creaControladorPropio = widget.controlador == null;
    _controlador =
        (widget.controlador ??
              ControladorInicioSesion(servicioSesion: widget.servicioSesion))
          ..addListener(_actualizarVista);
    if (ControladorTemaPsicobloom.instancia.value !=
        TemaAparienciaPsicobloom.clasico) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ControladorTemaPsicobloom.instancia.restablecerAClasicoAlCerrarSesion();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controlador.verificarSesionAlReanudar();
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
    final errorGoogle = _controlador.tomarErrorGoogle();
    if (errorGoogle != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _mostrarAvisoError(errorGoogle);
      });
    }
    final resultado = _controlador.resultadoGoogle;
    if (resultado != null && !_navegandoGoogle) {
      _navegandoGoogle = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil<void>(
          MaterialPageRoute<void>(
            builder: (_) => _construirDestinoGoogle(resultado),
          ),
          (ruta) => false,
        );
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controlador.removeListener(_actualizarVista);
    if (_creaControladorPropio) {
      _controlador.dispose();
    }
    super.dispose();
  }

  Future<void> _continuarConGoogle() async {
    if (_controlador.estaCargando) return;
    final inicioCorrecto = await _controlador.iniciarConGoogle();
    if (!mounted || inicioCorrecto) return;
    final mensaje = _controlador.mensajeError;
    if (mensaje != null) {
      _mostrarAvisoError(mensaje);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tamano = MediaQuery.of(context).size;

    return PopScope(
      canPop: !_controlador.estaCargando,
      child: Scaffold(
        backgroundColor: context.paleta.colorFondo,
        body: FondoDecorativoBloom(
          mostrarHojas: true,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 16.0,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight:
                      tamano.height -
                      MediaQuery.of(context).padding.top -
                      MediaQuery.of(context).padding.bottom -
                      32,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Align(
                      alignment: Alignment.centerRight,
                      child: SelectorIdiomaAcceso(),
                    ),

                    // Cabecera con la identidad y mascota
                    Column(
                      children: [
                        Container(
                          width: 125,
                          height: 125,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: context.paleta.colorPrincipal.withValues(
                                  alpha: 0.10,
                                ),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Image.asset(
                            'assets/imagenes/icono_psicobloom_definitivo.png',
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) => Icon(
                              Icons.local_florist_rounded,
                              size: 70,
                              color: context.paleta.colorPrincipal,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'PsicoBloom',
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                            color: context.paleta.colorPrincipalOscuro,
                            letterSpacing: -0.5,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          context.tr(
                            'Tu camino hacia el bienestar comienza con una conexión',
                            'Your path to well-being begins with a connection',
                          ),
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w500,
                            color: context.paleta.colorTextoSecundario,
                            height: 1.3,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),

                    // Tarjeta con las opciones de acceso principales
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 24),
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: context.paleta.colorSuperficie,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: context.paleta.colorBorde,
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: context.paleta.colorPrincipal.withValues(
                              alpha: 0.06,
                            ),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            context.tr(
                              'Bienvenido a PsicoBloom',
                              'Welcome to PsicoBloom',
                            ),
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              color: context.paleta.colorTexto,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            context.tr(
                              'Selecciona cómo deseas acceder a la plataforma',
                              'Choose how you would like to access the platform',
                            ),
                            style: TextStyle(
                              fontSize: 13,
                              color: context.paleta.colorTextoSecundario,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 24),

                          // Opcion 1: Iniciar sesion
                          ElevatedButton(
                            onPressed: _controlador.estaCargando
                                ? null
                                : () {
                                    _controlador.cancelarEsperaGoogle();
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            PantallaIniciarSesion(
                                              servicioSesion:
                                                  widget.servicioSesion,
                                            ),
                                      ),
                                    );
                                  },
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.login_rounded, size: 20),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    context.tr('Iniciar sesión', 'Log in'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Opcion 2: Crear una cuenta
                          OutlinedButton(
                            onPressed: _controlador.estaCargando
                                ? null
                                : () {
                                    _controlador.cancelarEsperaGoogle();
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const PantallaRegistroPasoUno(),
                                      ),
                                    );
                                  },
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.person_add_outlined, size: 20),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    context.tr(
                                      'Crear una cuenta',
                                      'Create an account',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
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

                          // Opcion 3: Continuar con Google
                          OutlinedButton(
                            onPressed: _controlador.estaCargando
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
                                if (_controlador.verificandoSesionGoogle)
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
                                    _controlador.verificandoSesionGoogle
                                        ? context.tr(
                                            'Verificando sesión…',
                                            'Verifying session…',
                                          )
                                        : _controlador.estaCargando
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
                        ],
                      ),
                    ),

                    // Mensaje informativo inferior
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: Text(
                        context.tr(
                          'Atención psicológica accesible y profesional en Riobamba.',
                          'Accessible, professional psychological care in Riobamba.',
                        ),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: context.paleta.colorTextoSecundario,
                        ),
                        textAlign: TextAlign.center,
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
