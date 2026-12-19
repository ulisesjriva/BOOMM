import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/modulos/autenticacion/servicios/servicio_seguridad_cuenta.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Pantalla completa y accesible (WCAG 2.2 AA) para cambiar o crear la
/// contraseña de acceso de PsicoBloom en ambos roles (Paciente y Profesional).
///
/// Caracteristicas clave:
/// - Muestra si el acceso actual es correo/clave, solo Google o hibrido.
/// - Informa la cuota semanal (maximo 2 cambios voluntarios cada 7 dias) y
///   mantiene siempre disponible "Olvide mi contraseña" para emergencias.
/// - Checklist interactivo en vivo con icono + texto (WCAG 1.4.1) y soporte
///   para gestores de contraseñas (`AutofillGroup`, WCAG 1.3.5 / 3.3.8).
/// - Paso guiado de codigo OTP de 6 digitos (`nonce`) cuando Supabase Auth
///   solicita reautenticacion.
/// - Opcion activada por defecto para cerrar sesion en otros dispositivos
///   (OWASP ASVS V3.3.3).
class PantallaCambiarClave extends StatefulWidget {
  const PantallaCambiarClave({
    super.key,
    this.servicio = const ServicioSeguridadCuenta(),
  });

  final ServicioSeguridadCuenta servicio;

  /// Abre la pantalla completa de cambio de contraseña y retorna `true` si se
  /// actualizo o creo la clave correctamente.
  static Future<bool> abrir(
    BuildContext context, {
    ServicioSeguridadCuenta servicio = const ServicioSeguridadCuenta(),
  }) async {
    final resultado = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => PantallaCambiarClave(servicio: servicio),
      ),
    );
    return resultado == true;
  }

  @override
  State<PantallaCambiarClave> createState() => _PantallaCambiarClaveState();
}

class _PantallaCambiarClaveState extends State<PantallaCambiarClave> {
  final _claveFormulario = GlobalKey<FormState>();
  final _ctrlActual = TextEditingController();
  final _ctrlNueva = TextEditingController();
  final _ctrlConfirmar = TextEditingController();
  final _ctrlCodigo = TextEditingController();

  bool _estaCargandoEstado = true;
  EstadoCambioClave _estado = const EstadoCambioClave();

  bool _ocultarActual = true;
  bool _ocultarNueva = true;
  bool _ocultarConfirmar = true;
  bool _cerrarOtrasSesiones = true;

  bool _requiereCodigoOtp = false;
  bool _estaEnviandoCodigo = false;
  bool _estaEnviandoEmergencia = false;
  bool _estaGuardando = false;

  String? _mensajeError;
  String? _mensajeInformativo;

  static final RegExp _patronMayuscula = RegExp(r'[A-Z]');
  static final RegExp _patronMinuscula = RegExp(r'[a-z]');
  static final RegExp _patronNumero = RegExp(r'[0-9]');
  static final RegExp _patronSimbolo = RegExp(r'[!-/:-@\[-`{-~]');

  bool get _esSoloGoogle => _estado.esSoloGoogle;
  bool get _bloqueadoPorCuota => !_estado.puedeCambiar;

  @override
  void initState() {
    super.initState();
    unawaited(_cargarEstadoInicial());
  }

  @override
  void dispose() {
    _ctrlActual.dispose();
    _ctrlNueva.dispose();
    _ctrlConfirmar.dispose();
    _ctrlCodigo.dispose();
    super.dispose();
  }

  Future<void> _cargarEstadoInicial() async {
    setState(() {
      _estaCargandoEstado = true;
      _mensajeError = null;
    });
    try {
      final estado = await widget.servicio.consultarEstadoCambioClave();
      if (!mounted) return;
      setState(() {
        _estado = estado;
        _estaCargandoEstado = false;
      });
    } catch (error) {
      if (!mounted) return;
      final soloExterno = widget.servicio.esCuentaSoloProveedorExterno();
      setState(() {
        _estado = EstadoCambioClave(
          tieneClaveLocal: !soloExterno,
          usaGoogle: soloExterno,
        );
        _estaCargandoEstado = false;
        _mensajeError = error.toString();
      });
    }
  }

  Future<void> _solicitarCodigoReautenticacion({
    bool silenciosoSiExito = false,
  }) async {
    if (_estaEnviandoCodigo) return;
    setState(() {
      _estaEnviandoCodigo = true;
      _mensajeError = null;
    });
    try {
      await widget.servicio.solicitarCodigoReautenticacion();
      if (!mounted) return;
      final correo = widget.servicio.obtenerCorreoUsuarioActual();
      final destinoEs = correo.isNotEmpty ? ' a $correo' : ' a tu correo';
      final destinoEn = correo.isNotEmpty ? ' to $correo' : ' to your email';
      setState(() {
        _requiereCodigoOtp = true;
        _estaEnviandoCodigo = false;
        _mensajeInformativo = context.tr(
          'Enviamos un código de verificación de 6 dígitos$destinoEs. Ingrésalo abajo para completar el cambio.',
          'We sent a 6-digit verification code$destinoEn. Enter it below to complete the change.',
        );
      });
      if (!silenciosoSiExito) {
        AvisoTemporalBloom.mostrarInformacion(
          context,
          mensaje: context.tr(
            'Código de verificación enviado$destinoEs.',
            'Verification code sent$destinoEn.',
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _estaEnviandoCodigo = false;
        _mensajeError = error.toString();
      });
    }
  }

  Future<void> _enviarEnlaceEmergencia() async {
    if (_estaEnviandoEmergencia) return;
    setState(() {
      _estaEnviandoEmergencia = true;
      _mensajeError = null;
    });
    try {
      await widget.servicio.enviarEnlaceEmergenciaRecuperacion();
      if (!mounted) return;
      final correo = widget.servicio.obtenerCorreoUsuarioActual();
      setState(() {
        _estaEnviandoEmergencia = false;
        _mensajeInformativo = correo.isNotEmpty
            ? context.tr(
                'Enviamos un enlace de recuperación a $correo. Revisa tu bandeja de entrada o correo no deseado.',
                'We sent a recovery link to $correo. Check your inbox or spam folder.',
              )
            : context.tr(
                'Enviamos un enlace de recuperación a tu correo electrónico.',
                'We sent a recovery link to your email address.',
              );
      });
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: context.tr(
          'Enlace de recuperación enviado a tu correo.',
          'Recovery link sent to your email.',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _estaEnviandoEmergencia = false;
        _mensajeError = error.toString();
      });
    }
  }

  Future<void> _guardar() async {
    if (_estaGuardando || _bloqueadoPorCuota) return;
    if (!(_claveFormulario.currentState?.validate() ?? false)) return;

    setState(() {
      _estaGuardando = true;
      _mensajeError = null;
    });

    try {
      final resultado = await widget.servicio.cambiarContrasena(
        claveActual: _ctrlActual.text,
        nuevaClave: _ctrlNueva.text,
        codigoReautenticacion: _requiereCodigoOtp ? _ctrlCodigo.text : null,
        cerrarOtrasSesiones: _cerrarOtrasSesiones,
        estadoPrevio: _estado,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      AvisoTemporalBloom.mostrarExito(context, mensaje: resultado.mensaje);
    } on ErrorSeguridadCuenta catch (error) {
      if (!mounted) return;
      if (error.requiereReautenticacion) {
        setState(() {
          _estaGuardando = false;
          _requiereCodigoOtp = true;
          _mensajeError = null;
          _mensajeInformativo = error.mensaje;
        });
        // Envia el codigo de 6 digitos automaticamente la primera vez que
        // Supabase solicita reautenticacion para evitar un clic extra.
        if (_ctrlCodigo.text.trim().isEmpty) {
          unawaited(_solicitarCodigoReautenticacion(silenciosoSiExito: true));
        }
        return;
      }
      if (error.esLimiteSemanal) {
        unawaited(_cargarEstadoInicial());
      }
      setState(() {
        _estaGuardando = false;
        _mensajeError = error.mensaje;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _estaGuardando = false;
        _mensajeError = error.toString();
      });
    }
  }

  String _formatearFechaCorta(DateTime fecha) {
    final d = fecha.day.toString().padLeft(2, '0');
    final m = fecha.month.toString().padLeft(2, '0');
    final h = fecha.hour.toString().padLeft(2, '0');
    final min = fecha.minute.toString().padLeft(2, '0');
    return '$d/$m/${fecha.year} · $h:$min';
  }

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final titulo = _esSoloGoogle
        ? context.tr('Crear contraseña', 'Create password')
        : context.tr('Cambiar contraseña', 'Change password');

    return Scaffold(
      key: const Key('pantallaCambiarClave'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(title: Text(titulo)),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: _estaCargandoEstado
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: paleta.colorPrincipal),
                      const SizedBox(height: 12),
                      Text(
                        context.tr(
                          'Comprobando estado de seguridad...',
                          'Checking security status...',
                        ),
                        style: TextStyle(
                          fontSize: 13.5,
                          color: paleta.colorTextoSecundario,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  children: [
                    _construirTarjetaEstadoYCuota(paleta),
                    const SizedBox(height: 16),
                    if (_bloqueadoPorCuota)
                      _construirTarjetaBloqueoSemanal(paleta)
                    else
                      _construirTarjetaFormulario(paleta),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _construirTarjetaEstadoYCuota(PaletaPsicobloom paleta) {
    final correo = widget.servicio.obtenerCorreoUsuarioActual();
    final String etiquetaAcceso;
    final String descripcionAcceso;
    final IconData iconoAcceso;

    if (_esSoloGoogle) {
      etiquetaAcceso = context.tr('Acceso con Google', 'Google sign-in');
      iconoAcceso = Icons.verified_user_outlined;
      descripcionAcceso = context.tr(
        'Ingresaste con Google y aún no tienes una contraseña local en PsicoBloom. Aquí puedes crear una para entrar también con tu correo. Tu acceso con Google seguirá funcionando y esto no modifica la clave de tu cuenta de Google.',
        'You signed in with Google and do not have a local PsicoBloom password yet. You can create one here to also log in with your email. Your Google sign-in will keep working and your Google account password will not change.',
      );
    } else if (_estado.esHibridaGoogleYClave) {
      etiquetaAcceso = context.tr(
        'Google + correo y contraseña',
        'Google + email & password',
      );
      iconoAcceso = Icons.shield_outlined;
      descripcionAcceso = context.tr(
        'Este cambio actualiza únicamente tu contraseña local de PsicoBloom. La clave de tu cuenta de Google se administra directamente desde Google.',
        'This updates only your local PsicoBloom password. Your Google account password is managed directly in Google.',
      );
    } else {
      etiquetaAcceso = context.tr(
        'Acceso con correo y contraseña',
        'Email & password sign-in',
      );
      iconoAcceso = Icons.lock_outline_rounded;
      descripcionAcceso = correo.isNotEmpty
          ? context.tr('Cuenta activa: $correo', 'Active account: $correo')
          : context.tr(
              'Actualiza tu clave de acceso de forma segura.',
              'Update your password securely.',
            );
    }

    final colorCupo = _bloqueadoPorCuota
        ? paleta.colorAdvertencia
        : paleta.colorPrincipalOscuro;
    final fondoCupo = _bloqueadoPorCuota
        ? paleta.colorFondoAdvertencia
        : paleta.colorLavanda.withValues(alpha: 0.6);

    return Container(
      key: const Key('tarjetaEstadoCambioClave'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: paleta.colorLavanda.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      iconoAcceso,
                      size: 16,
                      color: paleta.colorPrincipalOscuro,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        etiquetaAcceso,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: paleta.colorPrincipalOscuro,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                key: const Key('insigniaCuotaSemanalClave'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: fondoCupo,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: colorCupo.withValues(alpha: 0.28)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _bloqueadoPorCuota
                          ? Icons.schedule_rounded
                          : Icons.check_circle_outline_rounded,
                      size: 15,
                      color: colorCupo,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        context.tr(
                          '${_estado.cambiosRestantes} de ${_estado.limiteSemanal} cambios disponibles (7 días)',
                          '${_estado.cambiosRestantes} of ${_estado.limiteSemanal} changes available (7 days)',
                        ),
                        style: TextStyle(
                          fontSize: 11.8,
                          fontWeight: FontWeight.w700,
                          color: colorCupo,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            descripcionAcceso,
            style: TextStyle(
              fontSize: 12.8,
              height: 1.4,
              color: paleta.colorTextoSecundario,
            ),
          ),
          if (_estado.ultimoCambioEn != null) ...[
            const SizedBox(height: 6),
            Text(
              'Último cambio registrado: ${_formatearFechaCorta(_estado.ultimoCambioEn!)}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: paleta.colorTextoSecundario,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirTarjetaBloqueoSemanal(PaletaPsicobloom paleta) {
    final proximoTexto = _estado.proximoDisponibleEn != null
        ? 'Podrás realizar un nuevo cambio voluntario a partir del ${_formatearFechaCorta(_estado.proximoDisponibleEn!)}.'
        : 'Podrás realizar un nuevo cambio voluntario al completarse la ventana de 7 días.';

    return Container(
      key: const Key('bloqueoLimiteSemanalClave'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: paleta.colorAdvertencia.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: paleta.colorFondoAdvertencia,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.security_rounded,
                  color: paleta.colorAdvertencia,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Límite semanal alcanzado',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: paleta.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Por seguridad anti-abuso, PsicoBloom permite hasta ${_estado.limiteSemanal} cambios voluntarios de contraseña cada 7 días. $proximoTexto',
            style: TextStyle(
              fontSize: 13.2,
              height: 1.42,
              color: paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: paleta.colorFondoInformacion,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '¿Sospechas acceso no autorizado o necesitas cambiarla de emergencia? El restablecimiento oficial por correo ("Olvidé mi contraseña") siempre permanece disponible.',
              style: TextStyle(
                fontSize: 12.6,
                height: 1.38,
                color: paleta.colorTexto,
              ),
            ),
          ),
          if (_mensajeInformativo != null) ...[
            const SizedBox(height: 12),
            _construirBannerEstado(
              paleta: paleta,
              mensaje: _mensajeInformativo!,
              esError: false,
            ),
          ],
          if (_mensajeError != null) ...[
            const SizedBox(height: 12),
            _construirBannerEstado(
              key: const Key('errorPantallaCambiarClave'),
              paleta: paleta,
              mensaje: _mensajeError!,
              esError: true,
            ),
          ],
          const SizedBox(height: 16),
          ElevatedButton.icon(
            key: const Key('botonEmergenciaOlvideClave'),
            onPressed: _estaEnviandoEmergencia ? null : _enviarEnlaceEmergencia,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
            ),
            icon: _estaEnviandoEmergencia
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: paleta.colorSobrePrincipal,
                    ),
                  )
                : const Icon(Icons.mark_email_read_outlined, size: 20),
            label: Text(
              context.tr(
                'Enviar enlace de recuperación por correo',
                'Send recovery link by email',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaFormulario(PaletaPsicobloom paleta) {
    final claveActualTexto = _ctrlNueva.text;
    final cumpleLargo = claveActualTexto.length >= 11;
    final cumpleMayus = _patronMayuscula.hasMatch(claveActualTexto);
    final cumpleMinus = _patronMinuscula.hasMatch(claveActualTexto);
    final cumpleNumero = _patronNumero.hasMatch(claveActualTexto);
    final cumpleSimbolo = _patronSimbolo.hasMatch(claveActualTexto);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: AutofillGroup(
        child: Form(
          key: _claveFormulario,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  _esSoloGoogle
                      ? context.tr(
                          'Define tu nueva contraseña',
                          'Set your new password',
                        )
                      : context.tr(
                          'Actualiza tu contraseña',
                          'Update your password',
                        ),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: paleta.colorPrincipalOscuro,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (!_esSoloGoogle) ...[
                TextFormField(
                  key: const Key('campoClaveActualCambio'),
                  controller: _ctrlActual,
                  enabled: !_estaGuardando,
                  obscureText: _ocultarActual,
                  autofillHints: const [AutofillHints.password],
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: context.tr(
                      'Contraseña actual',
                      'Current password',
                    ),
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      tooltip: _ocultarActual
                          ? context.tr(
                              'Mostrar contraseña actual',
                              'Show current password',
                            )
                          : context.tr(
                              'Ocultar contraseña actual',
                              'Hide current password',
                            ),
                      onPressed: () =>
                          setState(() => _ocultarActual = !_ocultarActual),
                      icon: Icon(
                        _ocultarActual
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  validator: (valor) {
                    if (valor == null || valor.isEmpty) {
                      return context.tr(
                        'Ingresa tu contraseña actual.',
                        'Enter your current password.',
                      );
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
              ],
              TextFormField(
                key: const Key('campoClaveNuevaCambio'),
                controller: _ctrlNueva,
                enabled: !_estaGuardando,
                obscureText: _ocultarNueva,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: context.tr('Nueva contraseña', 'New password'),
                  prefixIcon: const Icon(Icons.vpn_key_outlined),
                  suffixIcon: IconButton(
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    tooltip: _ocultarNueva
                        ? context.tr(
                            'Mostrar nueva contraseña',
                            'Show new password',
                          )
                        : context.tr(
                            'Ocultar nueva contraseña',
                            'Hide new password',
                          ),
                    onPressed: () =>
                        setState(() => _ocultarNueva = !_ocultarNueva),
                    icon: Icon(
                      _ocultarNueva
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: (valor) {
                  final error = ServicioSeguridadCuenta.validarNuevaClave(
                    valor,
                  );
                  if (error != null) return error;
                  if (!_esSoloGoogle && valor == _ctrlActual.text) {
                    return context.tr(
                      'Debe ser diferente a tu contraseña actual.',
                      'Must be different from your current password.',
                    );
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Container(
                key: const Key('checklistRequisitosClave'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: paleta.colorFondo,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: paleta.colorBorde),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(
                        'Requisitos de seguridad',
                        'Security requirements',
                      ),
                      style: TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                        color: paleta.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _RequisitoClaveItem(
                      paleta: paleta,
                      cumplido: cumpleLargo,
                      etiqueta: context.tr(
                        'Mínimo 11 caracteres',
                        'At least 11 characters',
                      ),
                    ),
                    _RequisitoClaveItem(
                      paleta: paleta,
                      cumplido: cumpleMayus,
                      etiqueta: context.tr(
                        'Al menos una letra mayúscula (A-Z)',
                        'At least one uppercase letter (A-Z)',
                      ),
                    ),
                    _RequisitoClaveItem(
                      paleta: paleta,
                      cumplido: cumpleMinus,
                      etiqueta: context.tr(
                        'Al menos una letra minúscula (a-z)',
                        'At least one lowercase letter (a-z)',
                      ),
                    ),
                    _RequisitoClaveItem(
                      paleta: paleta,
                      cumplido: cumpleNumero,
                      etiqueta: context.tr(
                        'Al menos un número (0-9)',
                        'At least one number (0-9)',
                      ),
                    ),
                    _RequisitoClaveItem(
                      paleta: paleta,
                      cumplido: cumpleSimbolo,
                      etiqueta: context.tr(
                        'Al menos un símbolo especial (!@#\$%...)',
                        'At least one special symbol (!@#\$%...)',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('campoConfirmarClaveCambio'),
                controller: _ctrlConfirmar,
                enabled: !_estaGuardando,
                obscureText: _ocultarConfirmar,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: _requiereCodigoOtp
                    ? TextInputAction.next
                    : TextInputAction.done,
                decoration: InputDecoration(
                  labelText: context.tr(
                    'Confirmar nueva contraseña',
                    'Confirm new password',
                  ),
                  prefixIcon: const Icon(Icons.check_circle_outline_rounded),
                  suffixIcon: IconButton(
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    tooltip: _ocultarConfirmar
                        ? context.tr(
                            'Mostrar confirmación',
                            'Show confirmation',
                          )
                        : context.tr(
                            'Ocultar confirmación',
                            'Hide confirmation',
                          ),
                    onPressed: () =>
                        setState(() => _ocultarConfirmar = !_ocultarConfirmar),
                    icon: Icon(
                      _ocultarConfirmar
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: (valor) {
                  if (valor == null || valor.isEmpty) {
                    return context.tr(
                      'Confirma tu nueva contraseña.',
                      'Confirm your new password.',
                    );
                  }
                  if (valor != _ctrlNueva.text) {
                    return context.tr(
                      'Las contraseñas no coinciden.',
                      'Passwords do not match.',
                    );
                  }
                  return null;
                },
              ),
              if (_requiereCodigoOtp) ...[
                const SizedBox(height: 16),
                Container(
                  key: const Key('seccionCodigoReautenticacion'),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: paleta.colorLavanda.withValues(alpha: 0.42),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: paleta.colorPrincipal.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Verificación de identidad por correo',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: paleta.colorPrincipalOscuro,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Ingresa el código de 6 dígitos que enviamos a tu correo para confirmar que eres tú.',
                        style: TextStyle(
                          fontSize: 12.4,
                          height: 1.35,
                          color: paleta.colorTexto,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        key: const Key('campoCodigoReautenticacion'),
                        controller: _ctrlCodigo,
                        enabled: !_estaGuardando,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        decoration: const InputDecoration(
                          labelText: 'Código de verificación (6 dígitos)',
                          prefixIcon: Icon(Icons.pin_outlined),
                        ),
                        validator: (valor) {
                          if (!_requiereCodigoOtp) return null;
                          final limpio = valor?.trim() ?? '';
                          if (limpio.length < 6) {
                            return 'Ingresa el código de 6 dígitos enviado a tu correo.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          key: const Key('botonReenviarCodigoReautenticacion'),
                          onPressed: _estaEnviandoCodigo || _estaGuardando
                              ? null
                              : () => unawaited(
                                  _solicitarCodigoReautenticacion(),
                                ),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(44, 44),
                          ),
                          icon: _estaEnviandoCodigo
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(
                            context.tr('Reenviar código', 'Resend code'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Material(
                color: paleta.colorFondo,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: paleta.colorBorde),
                ),
                clipBehavior: Clip.antiAlias,
                child: CheckboxListTile(
                  key: const Key('opcionCerrarOtrasSesiones'),
                  value: _cerrarOtrasSesiones,
                  onChanged: _estaGuardando
                      ? null
                      : (valor) => setState(
                          () => _cerrarOtrasSesiones = valor ?? true,
                        ),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  title: Text(
                    context.tr(
                      'Cerrar sesión en otros dispositivos',
                      'Sign out of other devices',
                    ),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: paleta.colorTexto,
                    ),
                  ),
                  subtitle: Text(
                    context.tr(
                      'Recomendado por seguridad. Tu sesión actual seguirá activa.',
                      'Recommended for security. Your current session will stay active.',
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      color: paleta.colorTextoSecundario,
                    ),
                  ),
                ),
              ),
              if (_mensajeInformativo != null) ...[
                const SizedBox(height: 12),
                _construirBannerEstado(
                  paleta: paleta,
                  mensaje: _mensajeInformativo!,
                  esError: false,
                ),
              ],
              if (_mensajeError != null) ...[
                const SizedBox(height: 12),
                _construirBannerEstado(
                  key: const Key('errorPantallaCambiarClave'),
                  paleta: paleta,
                  mensaje: _mensajeError!,
                  esError: true,
                ),
              ],
              const SizedBox(height: 18),
              ElevatedButton.icon(
                key: const Key('botonConfirmarCambiarClave'),
                onPressed: _estaGuardando ? null : _guardar,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                ),
                icon: _estaGuardando
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: paleta.colorSobrePrincipal,
                        ),
                      )
                    : const Icon(Icons.lock_reset_rounded, size: 20),
                label: Text(
                  _requiereCodigoOtp
                      ? context.tr(
                          'Confirmar código y guardar',
                          'Confirm code & save',
                        )
                      : (_esSoloGoogle
                            ? context.tr(
                                'Crear contraseña de acceso',
                                'Create access password',
                              )
                            : context.tr(
                                'Guardar nueva contraseña',
                                'Save new password',
                              )),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (!_esSoloGoogle) ...[
                const SizedBox(height: 10),
                TextButton.icon(
                  key: const Key('botonOlvideClaveDesdeCambio'),
                  onPressed: _estaEnviandoEmergencia || _estaGuardando
                      ? null
                      : _enviarEnlaceEmergencia,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(double.infinity, 44),
                  ),
                  icon: const Icon(Icons.mail_outline_rounded, size: 18),
                  label: Text(
                    _estaEnviandoEmergencia
                        ? context.tr('Enviando enlace...', 'Sending link...')
                        : context.tr(
                            '¿Olvidaste tu contraseña actual? Enviar enlace al correo',
                            'Forgot your current password? Email reset link',
                          ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirBannerEstado({
    Key? key,
    required PaletaPsicobloom paleta,
    required String mensaje,
    required bool esError,
  }) {
    final fondo = esError
        ? paleta.colorFondoError
        : paleta.colorFondoInformacion;
    final colorIcono = esError
        ? paleta.colorError
        : paleta.colorPrincipalOscuro;
    final colorTexto = esError ? paleta.colorError : paleta.colorTexto;

    return Semantics(
      liveRegion: true,
      child: Container(
        key: key,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: fondo,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorIcono.withValues(alpha: 0.28)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              esError
                  ? Icons.error_outline_rounded
                  : Icons.info_outline_rounded,
              color: colorIcono,
              size: 19,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                mensaje,
                style: TextStyle(
                  fontSize: 12.6,
                  height: 1.38,
                  color: colorTexto,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RequisitoClaveItem extends StatelessWidget {
  const _RequisitoClaveItem({
    required this.paleta,
    required this.cumplido,
    required this.etiqueta,
  });

  final PaletaPsicobloom paleta;
  final bool cumplido;
  final String etiqueta;

  @override
  Widget build(BuildContext context) {
    final color = cumplido ? paleta.colorExito : paleta.colorTextoSecundario;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        children: [
          Icon(
            cumplido
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              etiqueta,
              style: TextStyle(
                fontSize: 12.2,
                fontWeight: cumplido ? FontWeight.w600 : FontWeight.w400,
                color: cumplido
                    ? paleta.colorTexto
                    : paleta.colorTextoSecundario,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
