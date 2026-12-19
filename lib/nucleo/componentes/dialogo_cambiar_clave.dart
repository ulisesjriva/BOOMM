import 'package:flutter/material.dart';

import 'package:boom/modulos/autenticacion/servicios/servicio_seguridad_cuenta.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Dialogo accesible para cambiar la contraseña desde una sesion autenticada.
/// Soporta verificacion de contraseña actual y adapta la interfaz para cuentas
/// que ingresaron solo con Google OAuth.
class DialogoCambiarClave extends StatefulWidget {
  const DialogoCambiarClave({
    super.key,
    this.servicio = const ServicioSeguridadCuenta(),
  });

  final ServicioSeguridadCuenta servicio;

  static Future<bool> mostrar(
    BuildContext context, {
    ServicioSeguridadCuenta servicio = const ServicioSeguridadCuenta(),
  }) async {
    final resultado = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DialogoCambiarClave(servicio: servicio),
    );
    return resultado == true;
  }

  @override
  State<DialogoCambiarClave> createState() => _DialogoCambiarClaveState();
}

class _DialogoCambiarClaveState extends State<DialogoCambiarClave> {
  final _claveFormulario = GlobalKey<FormState>();
  final _ctrlActual = TextEditingController();
  final _ctrlNueva = TextEditingController();
  final _ctrlConfirmar = TextEditingController();

  bool _ocultarActual = true;
  bool _ocultarNueva = true;
  bool _ocultarConfirmar = true;
  bool _estaGuardando = false;
  String? _mensajeError;

  bool get _esSoloOAuth => widget.servicio.esCuentaSoloProveedorExterno();

  @override
  void dispose() {
    _ctrlActual.dispose();
    _ctrlNueva.dispose();
    _ctrlConfirmar.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_estaGuardando ||
        !(_claveFormulario.currentState?.validate() ?? false)) {
      return;
    }
    setState(() {
      _estaGuardando = true;
      _mensajeError = null;
    });

    try {
      await widget.servicio.cambiarContrasena(
        claveActual: _ctrlActual.text,
        nuevaClave: _ctrlNueva.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: _esSoloOAuth
            ? 'Contraseña de acceso configurada correctamente.'
            : 'Contraseña actualizada correctamente.',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _estaGuardando = false;
        _mensajeError = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);

    return AlertDialog(
      key: const Key('dialogoCambiarClave'),
      backgroundColor: paleta.colorSuperficie,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 16, 8),
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: paleta.colorLavanda,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              Icons.lock_reset_rounded,
              color: paleta.colorPrincipalOscuro,
              size: 21,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _esSoloOAuth ? 'Crear contraseña' : 'Cambiar contraseña',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: paleta.colorTexto,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _claveFormulario,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_esSoloOAuth) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: paleta.colorFondoInformacion,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Tu cuenta usa acceso con Google. Aquí puedes definir una contraseña adicional para ingresar también con tu correo.',
                    style: TextStyle(
                      fontSize: 12.6,
                      height: 1.38,
                      color: paleta.colorTexto,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ] else ...[
                TextFormField(
                  key: const Key('campoClaveActualCambio'),
                  controller: _ctrlActual,
                  enabled: !_estaGuardando,
                  obscureText: _ocultarActual,
                  decoration: InputDecoration(
                    labelText: 'Contraseña actual',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      tooltip: _ocultarActual
                          ? 'Mostrar contraseña actual'
                          : 'Ocultar contraseña actual',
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
                      return 'Ingresa tu contraseña actual.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                key: const Key('campoClaveNuevaCambio'),
                controller: _ctrlNueva,
                enabled: !_estaGuardando,
                obscureText: _ocultarNueva,
                decoration: InputDecoration(
                  labelText: 'Nueva contraseña',
                  prefixIcon: const Icon(Icons.vpn_key_outlined),
                  suffixIcon: IconButton(
                    tooltip: _ocultarNueva
                        ? 'Mostrar nueva contraseña'
                        : 'Ocultar nueva contraseña',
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
                  if (!_esSoloOAuth && valor == _ctrlActual.text) {
                    return 'Debe ser diferente a tu contraseña actual.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('campoConfirmarClaveCambio'),
                controller: _ctrlConfirmar,
                enabled: !_estaGuardando,
                obscureText: _ocultarConfirmar,
                decoration: InputDecoration(
                  labelText: 'Confirmar contraseña',
                  prefixIcon: const Icon(Icons.check_circle_outline_rounded),
                  suffixIcon: IconButton(
                    tooltip: _ocultarConfirmar
                        ? 'Mostrar confirmación'
                        : 'Ocultar confirmación',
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
                    return 'Confirma tu nueva contraseña.';
                  }
                  if (valor != _ctrlNueva.text) {
                    return 'Las contraseñas no coinciden.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              Text(
                'Requisitos: mínimo 11 caracteres con mayúscula, minúscula, número y símbolo.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: paleta.colorTextoSecundario,
                ),
              ),
              if (_mensajeError != null) ...[
                const SizedBox(height: 12),
                Container(
                  key: const Key('errorDialogoCambiarClave'),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: paleta.colorFondoError,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: paleta.colorError,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _mensajeError!,
                          style: TextStyle(
                            fontSize: 12.6,
                            color: paleta.colorError,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('botonCancelarCambiarClave'),
          onPressed: _estaGuardando
              ? null
              : () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(minimumSize: const Size(88, 44)),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          key: const Key('botonConfirmarCambiarClave'),
          onPressed: _estaGuardando ? null : _guardar,
          style: ElevatedButton.styleFrom(minimumSize: const Size(120, 44)),
          child: _estaGuardando
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: paleta.colorSobrePrincipal,
                  ),
                )
              : const Text('Guardar'),
        ),
      ],
    );
  }
}
