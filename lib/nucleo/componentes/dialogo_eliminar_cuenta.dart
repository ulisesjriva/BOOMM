import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/modulos/autenticacion/servicios/servicio_seguridad_cuenta.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_opciones_acceso.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Dialogo de baja segura de cuenta.
/// Verifica previamente en el servidor que no existan citas activas ni
/// adelantos/devoluciones pendientes antes de habilitar la confirmacion final.
class DialogoEliminarCuenta extends StatefulWidget {
  const DialogoEliminarCuenta({
    super.key,
    this.servicio = const ServicioSeguridadCuenta(),
    this.alCompletarEliminacion,
  });

  final ServicioSeguridadCuenta servicio;
  final VoidCallback? alCompletarEliminacion;

  static Future<bool> mostrar(
    BuildContext context, {
    ServicioSeguridadCuenta servicio = const ServicioSeguridadCuenta(),
    VoidCallback? alCompletarEliminacion,
  }) async {
    final resultado = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DialogoEliminarCuenta(
        servicio: servicio,
        alCompletarEliminacion: alCompletarEliminacion,
      ),
    );
    return resultado == true;
  }

  @override
  State<DialogoEliminarCuenta> createState() => _DialogoEliminarCuentaState();
}

class _DialogoEliminarCuentaState extends State<DialogoEliminarCuenta> {
  final _ctrlConfirmacion = TextEditingController();
  final _ctrlClave = TextEditingController();
  final _ctrlMotivo = TextEditingController();

  bool _verificando = true;
  bool _procesando = false;
  bool _ocultarClave = true;
  ElegibilidadEliminacionCuenta? _elegibilidad;
  String? _mensajeError;

  bool get _esSoloOAuth => widget.servicio.esCuentaSoloProveedorExterno();

  bool get _palabraValida {
    final texto = _ctrlConfirmacion.text.trim().toUpperCase();
    return texto == 'ELIMINAR' || texto == 'DELETE';
  }

  bool get _puedeConfirmar {
    if (_verificando || _procesando) return false;
    if (_elegibilidad?.puedeEliminar != true) return false;
    if (!_palabraValida) return false;
    if (!_esSoloOAuth && _ctrlClave.text.isEmpty) return false;
    return true;
  }

  @override
  void initState() {
    super.initState();
    unawaited(_cargarElegibilidad());
  }

  @override
  void dispose() {
    _ctrlConfirmacion.dispose();
    _ctrlClave.dispose();
    _ctrlMotivo.dispose();
    super.dispose();
  }

  Future<void> _cargarElegibilidad() async {
    setState(() {
      _verificando = true;
      _mensajeError = null;
    });
    try {
      final estado = await widget.servicio.verificarElegibilidadEliminacion();
      if (!mounted) return;
      setState(() {
        _elegibilidad = estado;
        _verificando = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _verificando = false;
        _mensajeError = error.toString();
      });
    }
  }

  Future<void> _ejecutarEliminacion() async {
    if (!_puedeConfirmar) return;
    setState(() {
      _procesando = true;
      _mensajeError = null;
    });

    try {
      final resultado = await widget.servicio.eliminarCuenta(
        claveConfirmacion: _esSoloOAuth ? null : _ctrlClave.text,
        motivo: _ctrlMotivo.text.trim().isEmpty
            ? null
            : _ctrlMotivo.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      if (widget.alCompletarEliminacion != null) {
        widget.alCompletarEliminacion!();
      } else {
        Navigator.of(context).pushAndRemoveUntil<void>(
          MaterialPageRoute<void>(
            builder: (_) => const PantallaOpcionesAcceso(),
          ),
          (_) => false,
        );
      }
      AvisoTemporalBloom.mostrarInformacion(
        context,
        mensaje: resultado.mensaje,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _procesando = false;
        _mensajeError = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);

    return AlertDialog(
      key: const Key('dialogoEliminarCuenta'),
      backgroundColor: paleta.colorSuperficie,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: paleta.colorFondoError,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              Icons.delete_forever_outlined,
              color: paleta.colorError,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              context.tr('Eliminar mi cuenta', 'Delete my account'),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: paleta.colorError,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(child: _construirContenido(paleta)),
      actions: [
        TextButton(
          key: const Key('botonCancelarEliminarCuenta'),
          onPressed: _procesando
              ? null
              : () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(minimumSize: const Size(88, 44)),
          child: Text(context.tr('Cancelar', 'Cancel')),
        ),
        if (!_verificando && _elegibilidad?.puedeEliminar == true)
          ElevatedButton.icon(
            key: const Key('botonConfirmarEliminarCuenta'),
            onPressed: _puedeConfirmar ? _ejecutarEliminacion : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: paleta.colorError,
              foregroundColor: Colors.white,
              minimumSize: const Size(140, 44),
            ),
            icon: _procesando
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.delete_outline_rounded, size: 18),
            label: Text(
              _procesando
                  ? context.tr('Eliminando...', 'Deleting...')
                  : context.tr('Eliminar cuenta', 'Delete account'),
            ),
          ),
      ],
    );
  }

  Widget _construirContenido(PaletaPsicobloom paleta) {
    if (_verificando) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: paleta.colorPrincipal),
            const SizedBox(height: 14),
            Text(
              context.tr(
                'Verificando citas activas, adelantos y devoluciones pendientes...',
                'Checking active appointments, deposits, and pending refunds...',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.2,
                color: paleta.colorTextoSecundario,
              ),
            ),
          ],
        ),
      );
    }

    if (_elegibilidad == null && _mensajeError != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: paleta.colorFondoError,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _mensajeError!,
              style: TextStyle(fontSize: 13, color: paleta.colorError),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _cargarElegibilidad,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(context.tr('Reintentar verificación', 'Retry check')),
          ),
        ],
      );
    }

    final estado = _elegibilidad!;
    if (!estado.puedeEliminar) {
      return Column(
        key: const Key('bloqueoEliminacionCuenta'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: paleta.colorFondoAdvertencia,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: paleta.colorAdvertencia.withValues(alpha: 0.4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.gpp_maybe_outlined,
                      color: paleta.colorAdvertencia,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Aún no puedes eliminar tu cuenta',
                        style: TextStyle(
                          fontSize: 14.2,
                          fontWeight: FontWeight.w800,
                          color: paleta.colorAdvertencia,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  estado.motivoBloqueo ?? 'Tienes gestiones activas que deben finalizar antes de dar de baja tu cuenta.',
                  style: TextStyle(
                    fontSize: 13.2,
                    height: 1.4,
                    color: paleta.colorTexto,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (estado.citasActivas > 0)
            _FilaPendiente(
              paleta: paleta,
              icono: Icons.event_busy_outlined,
              texto: 'Citas activas o pendientes: ${estado.citasActivas}',
            ),
          if (estado.adelantosPendientes > 0 || estado.incidenciasAbiertas > 0)
            _FilaPendiente(
              paleta: paleta,
              icono: Icons.receipt_long_outlined,
              texto:
                  'Adelantos o incidencias en trámite: ${estado.adelantosPendientes + estado.incidenciasAbiertas}',
            ),
          if (estado.devolucionesPendientes > 0)
            _FilaPendiente(
              paleta: paleta,
              icono: Icons.currency_exchange_rounded,
              texto:
                  'Devoluciones o revisiones pendientes: ${estado.devolucionesPendientes}',
            ),
        ],
      );
    }

    return Column(
      key: const Key('formularioConfirmarEliminacionCuenta'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: paleta.colorFondoError,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            estado.tieneHistorialProtegido
                ? 'Esta acción es irreversible. Se cerrará tu acceso de forma permanente y se anonimizarán tus datos personales, conservando únicamente los registros históricos cerrados requeridos.'
                : 'Esta acción es irreversible. Se eliminará tu cuenta y perderás acceso a PsicoBloom.',
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: paleta.colorTexto,
            ),
          ),
        ),
        const SizedBox(height: 14),
        TextFormField(
          key: const Key('campoPalabraEliminarCuenta'),
          controller: _ctrlConfirmacion,
          enabled: !_procesando,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Escribe ELIMINAR para confirmar',
            hintText: 'ELIMINAR',
            prefixIcon: Icon(Icons.warning_amber_rounded),
          ),
        ),
        if (!_esSoloOAuth) ...[
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('campoClaveEliminarCuenta'),
            controller: _ctrlClave,
            enabled: !_procesando,
            obscureText: _ocultarClave,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Contraseña actual',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                onPressed: () => setState(() => _ocultarClave = !_ocultarClave),
                icon: Icon(
                  _ocultarClave
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('campoMotivoEliminarCuenta'),
          controller: _ctrlMotivo,
          enabled: !_procesando,
          maxLines: 2,
          maxLength: 200,
          decoration: InputDecoration(
            labelText: context.tr('Motivo (opcional)', 'Reason (optional)'),
            hintText: context.tr(
              'Cuéntanos brevemente cómo podemos mejorar',
              'Tell us briefly how we can improve',
            ),
          ),
        ),
        if (_mensajeError != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: paleta.colorFondoError,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _mensajeError!,
              style: TextStyle(fontSize: 12.6, color: paleta.colorError),
            ),
          ),
        ],
      ],
    );
  }
}

class _FilaPendiente extends StatelessWidget {
  const _FilaPendiente({
    required this.paleta,
    required this.icono,
    required this.texto,
  });

  final PaletaPsicobloom paleta;
  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icono, size: 17, color: paleta.colorError),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: paleta.colorTexto,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
