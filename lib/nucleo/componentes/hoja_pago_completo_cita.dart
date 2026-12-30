import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/modelos/pago_completo_cita.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/boton_mensajes_barra.dart';
import 'package:boom/nucleo/componentes/dialogo_confirmar_envio_comprobante.dart';
import 'package:boom/nucleo/controladores/controlador_pagos_completos_citas.dart';
import 'package:boom/nucleo/modelos/chat_mensajeria.dart';
import 'package:boom/nucleo/servicios/servicio_chat.dart';
import 'package:boom/nucleo/servicios/servicio_pagos_completos_citas.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Pantalla de detalle y gestion de comprobante para pagos completos
/// posteriores a la atencion (paciente y profesional).
/// Utiliza exclusivamente URLs firmadas temporales y nunca marca un pago como
/// verificado automaticamente por el solo hecho de tener comprobante adjuntado.
class HojaPagoCompletoCita extends StatefulWidget {
  const HojaPagoCompletoCita({
    super.key,
    required this.idCita,
    required this.esProfesional,
    required this.controlador,
    this.pagoInicial,
    this.alActualizar,
    this.servicioChat = const ServicioChat(),
  });

  final String idCita;
  final bool esProfesional;
  final ControladorPagosCompletosCitas controlador;
  final PagoCompletoCita? pagoInicial;
  final VoidCallback? alActualizar;
  final ServicioChat servicioChat;

  @override
  State<HojaPagoCompletoCita> createState() => _HojaPagoCompletoCitaState();
}

class _HojaPagoCompletoCitaState extends State<HojaPagoCompletoCita> {
  PagoCompletoCita? _pagoActual;
  String? _urlQrTemporal;
  String? _urlComprobanteTemporal;
  bool _cargandoUrls = false;
  bool _errorUrlQr = false;
  bool _errorUrlComprobante = false;
  String? _mensajeError;
  String? _mensajeExito;

  bool get _procesando => widget.controlador.estaProcesandoCita(widget.idCita);

  @override
  void initState() {
    super.initState();
    _pagoActual =
        widget.controlador.pagoDeCita(widget.idCita) ?? widget.pagoInicial;
    widget.controlador.addListener(_alCambiarControlador);
    unawaited(_cargarUrlsTemporales());
  }

  @override
  void dispose() {
    widget.controlador.removeListener(_alCambiarControlador);
    super.dispose();
  }

  void _alCambiarControlador() {
    if (!mounted) return;
    final actualizado = widget.controlador.pagoDeCita(widget.idCita);
    setState(() {
      if (actualizado != null) {
        _pagoActual = actualizado;
      }
    });
  }

  Future<void> _recargarTodo() async {
    setState(() {
      _mensajeError = null;
      _mensajeExito = null;
    });
    await widget.controlador.cargarPagosPropios();
    if (!mounted) return;
    if (widget.controlador.mensajeErrorCarga != null) {
      setState(() => _mensajeError = widget.controlador.mensajeErrorCarga);
    }
    await _cargarUrlsTemporales();
  }

  Future<void> _cargarUrlsTemporales() async {
    final pago = _pagoActual;
    if (pago == null) return;

    setState(() {
      _cargandoUrls = true;
      _errorUrlQr = false;
      _errorUrlComprobante = false;
    });

    String? urlQr;
    String? urlComprobante;
    bool errorQr = false;
    bool errorComp = false;

    if (!widget.esProfesional &&
        pago.puedeAdjuntar &&
        !pago.tieneComprobante &&
        pago.tieneQrConfigurado) {
      urlQr = await widget.controlador.obtenerUrlTemporalQr(pago);
      errorQr = urlQr == null || urlQr.trim().isEmpty;
    }

    if (pago.tieneComprobante) {
      urlComprobante = await widget.controlador.obtenerUrlTemporalComprobante(
        pago,
      );
      errorComp = urlComprobante == null || urlComprobante.trim().isEmpty;
    }

    if (!mounted) return;
    setState(() {
      _urlQrTemporal = urlQr;
      _urlComprobanteTemporal = urlComprobante;
      _errorUrlQr = errorQr;
      _errorUrlComprobante = errorComp;
      _cargandoUrls = false;
    });
  }

  Future<void> _seleccionarYSubirComprobante() async {
    if (_procesando) return;
    setState(() {
      _mensajeError = null;
      _mensajeExito = null;
    });

    try {
      final archivo = await widget.controlador.servicio
          .seleccionarImagenComprobante();
      if (archivo == null || !mounted) return;

      final confirmado = await DialogoConfirmarEnvioComprobante.mostrar(
        context,
      );
      if (!confirmado || !mounted) return;

      final exito = await widget.controlador.subirYRegistrarComprobante(
        idCita: widget.idCita,
        archivo: archivo,
      );
      if (!mounted) return;

      if (exito) {
        _pagoActual =
            widget.controlador.pagoDeCita(widget.idCita) ?? _pagoActual;
        AvisoTemporalBloom.mostrarExito(
          context,
          clave: const Key('avisoExitoPagoCompletoPaciente'),
          mensaje: 'Comprobante adjuntado correctamente. Esto acredita el envío en la aplicación, no una verificación bancaria automática.',
        );
        widget.alActualizar?.call();
        await _cargarUrlsTemporales();
      } else {
        setState(() {
          _mensajeError =
              widget.controlador.mensajeErrorOperacion ??
              'No se pudo adjuntar el comprobante. Inténtalo nuevamente.';
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _mensajeError = ServicioPagosCompletosCitas.explicarError(error);
      });
    }
  }

  Future<void> _reintentarRegistroPendiente() async {
    if (_procesando) return;
    setState(() {
      _mensajeError = null;
      _mensajeExito = null;
    });

    final exito = await widget.controlador
        .reintentarRegistroComprobantePendiente(widget.idCita);
    if (!mounted) return;

    if (exito) {
      _pagoActual = widget.controlador.pagoDeCita(widget.idCita) ?? _pagoActual;
      AvisoTemporalBloom.mostrarExito(
        context,
        clave: const Key('avisoExitoPagoCompletoPaciente'),
        mensaje: 'Comprobante registrado correctamente sin volver a subir el archivo.',
      );
      widget.alActualizar?.call();
      await _cargarUrlsTemporales();
    } else {
      setState(() {
        _mensajeError =
            widget.controlador.mensajeErrorOperacion ??
            'No se pudo registrar el comprobante. Inténtalo nuevamente.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final pago = _pagoActual;
    final rutaPendiente = widget.controlador.rutaPendienteRegistro(
      widget.idCita,
    );

    return Scaffold(
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        title: Text(
          widget.esProfesional
              ? 'Comprobante de pago completo'
              : 'Pago completo de la consulta',
        ),
        actions: [
          IconButton(
            key: const Key('botonActualizarPagoCompleto'),
            tooltip: 'Actualizar',
            onPressed: (_procesando || _cargandoUrls)
                ? null
                : () => unawaited(_recargarTodo()),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: pago == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _mensajeError ??
                        'Esta cita no tiene un registro de pago completo.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: paleta.colorTextoSecundario),
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  _construirResumen(paleta, pago),
                  const SizedBox(height: 14),
                  if (_mensajeError != null) ...[
                    _construirBanner(
                      paleta,
                      _mensajeError!,
                      esError: true,
                      clave: const Key('bannerErrorPagoCompleto'),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (!widget.esProfesional &&
                      (_mensajeError != null || rutaPendiente != null)) ...[
                    OutlinedButton.icon(
                      key: const Key('botonEnviarMensajeErrorPagoCompleto'),
                      onPressed: _procesando
                          ? null
                          : () => unawaited(
                              CoordinadorChatPsicobloom.abrirConversacionDesdeCita(
                                context,
                                idCita: widget.idCita,
                                borradorInicial:
                                    BorradoresMensajeChat.trasIncidenciaPago,
                                servicioChat: widget.servicioChat,
                              ),
                            ),
                      icon: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 18,
                      ),
                      label: const Text('Enviar mensaje'),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_mensajeExito != null) ...[
                    _construirBanner(
                      paleta,
                      _mensajeExito!,
                      esError: false,
                      clave: const Key('bannerExitoPagoCompleto'),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (!widget.esProfesional &&
                      pago.puedeAdjuntar &&
                      !pago.tieneComprobante) ...[
                    _construirSeccionDatosPago(paleta, pago),
                    const SizedBox(height: 14),
                    _construirSeccionAdjuntar(paleta, rutaPendiente),
                    const SizedBox(height: 14),
                  ],
                  if (pago.tieneComprobante) ...[
                    _construirSeccionComprobante(paleta, pago),
                    const SizedBox(height: 14),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _construirResumen(PaletaPsicobloom paleta, PagoCompletoCita pago) {
    final String textoEstado;
    final Color colorFondoEstado;
    final Color colorTextoEstado;
    if (pago.tieneComprobante) {
      textoEstado = 'Comprobante adjuntado';
      colorFondoEstado = paleta.colorFondoInformacion;
      colorTextoEstado = paleta.colorInformacion;
    } else if (pago.puedeAdjuntar) {
      textoEstado = 'Pendiente de comprobante';
      colorFondoEstado = paleta.colorFondoAdvertencia;
      colorTextoEstado = paleta.colorAdvertencia;
    } else {
      textoEstado = 'Sin acción disponible';
      colorFondoEstado = paleta.colorLavanda;
      colorTextoEstado = paleta.colorPrincipalOscuro;
    }

    return Container(
      key: const Key('tarjetaResumenPagoCompleto'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Pago completo',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: paleta.colorTexto,
                  ),
                ),
              ),
              Container(
                key: const Key('chipEstadoPagoCompleto'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: colorFondoEstado,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  textoEstado,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: colorTextoEstado,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Valor de la consulta: ${pago.textoPrecioConsulta} ${pago.moneda}',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
              color: paleta.colorTexto,
            ),
          ),
          if (pago.textoComprobanteEnEcuador != null) ...[
            const SizedBox(height: 6),
            Text(
              'Registrado el: ${pago.textoComprobanteEnEcuador}',
              style: TextStyle(
                fontSize: 12.5,
                color: paleta.colorTextoSecundario,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirSeccionDatosPago(
    PaletaPsicobloom paleta,
    PagoCompletoCita pago,
  ) {
    return Container(
      key: const Key('seccionQrPagoCompleto'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Datos privados para transferir',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 10),
          if (!pago.tieneQrConfigurado)
            Container(
              key: const Key('avisoSinQrPagoCompleto'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: paleta.colorFondoAdvertencia,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'El profesional aún no ha configurado un código QR bancario para esta consulta.',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: paleta.colorAdvertencia,
                ),
              ),
            )
          else if (_cargandoUrls)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_urlQrTemporal != null && _urlQrTemporal!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                _urlQrTemporal!,
                key: const Key('imagenQrPagoCompleto'),
                height: 210,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => _construirAvisoImagenNoDisponible(
                  paleta,
                  'No se pudo cargar la imagen del código QR.',
                ),
              ),
            )
          else if (_errorUrlQr)
            _construirAvisoImagenNoDisponible(
              paleta,
              'No se pudo generar el enlace temporal del código QR. Toca actualizar para reintentar.',
            ),
          const SizedBox(height: 10),
          if (pago.tieneDatosBancarios) ...[
            if (pago.bancoBeneficiario != null)
              Text(
                'Banco: ${pago.bancoBeneficiario}',
                style: TextStyle(color: paleta.colorTexto, fontSize: 13.5),
              ),
            if (pago.titularBeneficiario != null)
              Text(
                'Titular: ${pago.titularBeneficiario}',
                style: TextStyle(color: paleta.colorTexto, fontSize: 13.5),
              ),
          ] else
            Text(
              'Datos bancarios no configurados por el profesional.',
              style: TextStyle(
                fontSize: 12.5,
                color: paleta.colorTextoSecundario,
              ),
            ),
        ],
      ),
    );
  }

  Widget _construirSeccionAdjuntar(
    PaletaPsicobloom paleta,
    String? rutaPendiente,
  ) {
    return Container(
      key: const Key('seccionAdjuntarComprobantePagoCompleto'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Adjuntar comprobante privado (PNG o JPEG, máx. 5 MiB)',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
              color: paleta.colorTexto,
            ),
          ),
          if (rutaPendiente != null) ...[
            const SizedBox(height: 10),
            Container(
              key: const Key('avisoComprobantePagoCompletoPendiente'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: paleta.colorFondoAdvertencia,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'El archivo ya se subió, pero faltó confirmar su registro en el servidor. Puedes reintentar sin volver a subir la misma imagen.',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: paleta.colorAdvertencia,
                ),
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              key: const Key('botonReintentarRegistroPagoCompleto'),
              onPressed: _procesando
                  ? null
                  : () => unawaited(_reintentarRegistroPendiente()),
              icon: _procesando
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.sync_rounded),
              label: Text(
                _procesando
                    ? 'Registrando comprobante...'
                    : 'Reintentar registro del comprobante',
              ),
            ),
          ],
          const SizedBox(height: 10),
          ElevatedButton.icon(
            key: const Key('botonAdjuntarComprobantePagoCompleto'),
            onPressed: _procesando
                ? null
                : () => unawaited(_seleccionarYSubirComprobante()),
            icon: _procesando
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.upload_file_outlined),
            label: Text(
              _procesando ? 'Subiendo comprobante...' : 'Adjuntar comprobante',
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirSeccionComprobante(
    PaletaPsicobloom paleta,
    PagoCompletoCita pago,
  ) {
    return Container(
      key: const Key('seccionVerComprobantePagoCompleto'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Comprobante de transferencia',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Solo visualización · no editable',
            style: TextStyle(fontSize: 12, color: paleta.colorTextoSecundario),
          ),
          const SizedBox(height: 10),
          if (_cargandoUrls)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_urlComprobanteTemporal != null &&
              _urlComprobanteTemporal!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                _urlComprobanteTemporal!,
                key: const Key('imagenComprobantePagoCompleto'),
                height: 240,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => _construirAvisoImagenNoDisponible(
                  paleta,
                  'No se pudo cargar la imagen del comprobante.',
                ),
              ),
            )
          else if (_errorUrlComprobante)
            _construirAvisoImagenNoDisponible(
              paleta,
              'No se pudo generar el enlace temporal del comprobante. Toca actualizar para reintentar.',
            ),
          const SizedBox(height: 12),
          Container(
            key: const Key('avisoNoVerificacionAutomaticaPagoCompleto'),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: paleta.colorFondoInformacion,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'El comprobante adjuntado acredita únicamente que fue subido a la aplicación; no constituye verificación automática del ingreso en la cuenta bancaria.',
              style: TextStyle(
                fontSize: 12.2,
                color: paleta.colorInformacion,
                fontWeight: FontWeight.w600,
                height: 1.32,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirAvisoImagenNoDisponible(
    PaletaPsicobloom paleta,
    String texto,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: paleta.colorFondo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Row(
        children: [
          Icon(
            Icons.broken_image_outlined,
            color: paleta.colorTextoSecundario,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 12.5,
                color: paleta.colorTextoSecundario,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirBanner(
    PaletaPsicobloom paleta,
    String mensaje, {
    required bool esError,
    required Key clave,
  }) {
    return Container(
      key: clave,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: esError ? paleta.colorFondoError : paleta.colorMenta,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: esError
              ? paleta.colorError.withValues(alpha: 0.4)
              : paleta.colorSecundario.withValues(alpha: 0.4),
        ),
      ),
      child: Text(
        mensaje,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: esError ? paleta.colorError : paleta.colorSecundario,
        ),
      ),
    );
  }
}
