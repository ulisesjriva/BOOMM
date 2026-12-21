import 'package:flutter/material.dart';

import 'package:boom/modelos/gestion_cancelacion_cita.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/componentes/notificacion_flotante_bloom.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_cancelaciones_citas.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Modos de presentacion disponibles para la pantalla de gestion de reserva.
enum ModoGestionReserva { completo, historial, cancelar }

/// Boton reutilizable para abrir historial o cancelacion segun el modo indicado.
class BotonGestionCancelacion extends StatelessWidget {
  const BotonGestionCancelacion({
    super.key,
    required this.idCita,
    required this.servicioAdelantos,
    required this.alActualizar,
    this.etiquetaBoton,
    this.iconoBoton,
    this.resumenCita,
    this.rellenoSuperior = 6.0,
    this.modo = ModoGestionReserva.completo,
    this.colorContenido,
    this.claveBoton,
  });

  final String idCita;
  final ServicioAdelantosCitas servicioAdelantos;
  final VoidCallback alActualizar;
  final String? etiquetaBoton;
  final IconData? iconoBoton;
  final ResumenCitaParaHistorial? resumenCita;
  final double rellenoSuperior;
  final ModoGestionReserva modo;
  final Color? colorContenido;
  final Key? claveBoton;

  @override
  Widget build(BuildContext context) {
    final etiquetaFinal =
        etiquetaBoton ??
        context.tr('Cancelación e historial', 'Cancellation & history');
    return Padding(
      padding: EdgeInsets.only(top: rellenoSuperior),
      child: Semantics(
        button: true,
        label: etiquetaFinal,
        child: TextButton.icon(
          key: claveBoton ?? Key('gestionCancelacion_$idCita'),
          style: TextButton.styleFrom(
            foregroundColor:
                colorContenido ?? context.paleta.colorPrincipalOscuro,
            minimumSize: const Size(44, 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            tapTargetSize: MaterialTapTargetSize.padded,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: Icon(iconoBoton ?? Icons.history_rounded, size: 18),
          label: Text(
            etiquetaFinal,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          onPressed: () async {
            await Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => PantallaGestionCancelacionCita(
                  idCita: idCita,
                  resumenCita: resumenCita,
                  modo: modo,
                  servicio: ServicioCancelacionesCitas(
                    ejecutorRpc: servicioAdelantos.ejecutorRpc,
                    lectorUsuarioActualId:
                        servicioAdelantos.lectorUsuarioActualId,
                  ),
                ),
              ),
            );
            if (modo != ModoGestionReserva.historial) {
              alActualizar();
            }
          },
        ),
      ),
    );
  }
}

/// Muestra de forma separada el acceso al historial y, cuando aplica, a la cancelacion.
class AccionesHistorialYCancelacion extends StatelessWidget {
  const AccionesHistorialYCancelacion({
    super.key,
    required this.idCita,
    required this.servicioAdelantos,
    required this.alActualizar,
    required this.permiteCancelar,
    this.resumenCita,
    this.rellenoSuperior = 6.0,
    this.claveVerHistorial,
    this.claveCancelarCita,
    this.etiquetaHistorial = 'Ver historial',
    this.modoHistorial = ModoGestionReserva.historial,
  });

  final String idCita;
  final ServicioAdelantosCitas servicioAdelantos;
  final VoidCallback alActualizar;
  final bool permiteCancelar;
  final ResumenCitaParaHistorial? resumenCita;
  final double rellenoSuperior;
  final Key? claveVerHistorial;
  final Key? claveCancelarCita;
  final String etiquetaHistorial;
  final ModoGestionReserva modoHistorial;

  @override
  Widget build(BuildContext context) {
    final etiquetaHistorialLocalizada = etiquetaHistorial == 'Ver historial'
        ? context.tr('Ver historial', 'View history')
        : etiquetaHistorial;
    return Padding(
      padding: EdgeInsets.only(top: rellenoSuperior),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Semantics(
            hint: context.tr(
              'Abre el historial de la reserva sin modificarla',
              'Opens the booking history without modifying it',
            ),
            child: BotonGestionCancelacion(
              claveBoton:
                  claveVerHistorial ?? Key('botonVerHistorialCita_$idCita'),
              idCita: idCita,
              servicioAdelantos: servicioAdelantos,
              alActualizar: alActualizar,
              etiquetaBoton: etiquetaHistorialLocalizada,
              iconoBoton: Icons.history_rounded,
              modo: modoHistorial,
              colorContenido: context.paleta.colorPrincipalOscuro,
              rellenoSuperior: 0,
              resumenCita: resumenCita,
            ),
          ),
          if (permiteCancelar)
            Semantics(
              hint: context.tr(
                'Abre el formulario para cancelar esta cita',
                'Opens the form to cancel this appointment',
              ),
              child: BotonGestionCancelacion(
                claveBoton:
                    claveCancelarCita ?? Key('botonCancelarCita_$idCita'),
                idCita: idCita,
                servicioAdelantos: servicioAdelantos,
                alActualizar: alActualizar,
                etiquetaBoton: context.tr(
                  'Cancelar cita',
                  'Cancel appointment',
                ),
                iconoBoton: Icons.event_busy_outlined,
                modo: ModoGestionReserva.cancelar,
                colorContenido: context.paleta.colorError,
                rellenoSuperior: 0,
                resumenCita: resumenCita,
              ),
            ),
        ],
      ),
    );
  }
}

class PantallaGestionCancelacionCita extends StatefulWidget {
  const PantallaGestionCancelacionCita({
    super.key,
    required this.idCita,
    this.servicio = const ServicioCancelacionesCitas(),
    this.resumenCita,
    this.modo = ModoGestionReserva.completo,
  });

  final String idCita;
  final ServicioCancelacionesCitas servicio;
  final ResumenCitaParaHistorial? resumenCita;
  final ModoGestionReserva modo;

  @override
  State<PantallaGestionCancelacionCita> createState() =>
      _PantallaGestionCancelacionCitaState();
}

class _PantallaGestionCancelacionCitaState
    extends State<PantallaGestionCancelacionCita> {
  final _motivo = TextEditingController();
  final _revision = TextEditingController();
  final _referencia = TextEditingController();

  GestionCancelacionCita? _gestion;
  bool _ocupada = false;
  bool _pagoReportado = false;
  String? _error;
  String? _aviso;
  String? _url;
  String? _rutaPendiente;
  String? _referenciaPendiente;

  // Retiene el archivo ya subido al volver a abrir; clave separada por sesion/cita.
  static final Map<String, ({String ruta, String referencia})> _pendientes = {};

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    NotificacionFlotanteBloom.cerrarActual(context);
    _motivo.dispose();
    _revision.dispose();
    _referencia.dispose();
    super.dispose();
  }

  String _explicar(Object error) => error is FormatException
      ? error.message.toString()
      : ServicioAdelantosCitas.explicarError(error);

  Future<void> _mostrar(GestionCancelacionCita gestion) async {
    String? url;
    String? errorImagen;
    if (gestion.rutaComprobante != null) {
      try {
        url = await widget.servicio.obtenerUrlDevolucion(
          gestion.rutaComprobante!,
        );
      } catch (_) {
        errorImagen = 'La devolución está registrada. Desliza hacia abajo para renovar la vista del comprobante.';
      }
    }
    if (!mounted) return;
    final clave = widget.servicio.claveSesion(widget.idCita);
    if (gestion.estadoDevolucion == 'registrada') {
      _pendientes.remove(clave);
    }
    final pendiente = gestion.rol == 'profesional' ? _pendientes[clave] : null;
    setState(() {
      _gestion = gestion;
      _url = url;
      _rutaPendiente = pendiente?.ruta;
      _referenciaPendiente = pendiente?.referencia;
      if (pendiente != null) {
        _referencia.text = pendiente.referencia;
      }
      if (errorImagen != null) {
        _aviso = errorImagen;
      }
    });
  }

  Future<void> _cargar() async {
    if (_ocupada) return;
    setState(() {
      _ocupada = true;
      _error = null;
    });
    try {
      await _mostrar(await widget.servicio.obtener(widget.idCita));
    } catch (error) {
      if (mounted) {
        setState(() => _error = _explicar(error));
      }
    } finally {
      if (mounted) {
        setState(() => _ocupada = false);
      }
    }
  }

  Future<void> _operar(Future<GestionCancelacionCita> Function() accion) async {
    if (_ocupada) return;
    setState(() {
      _ocupada = true;
      _error = null;
      _aviso = null;
    });
    try {
      final gestionActualizada = await accion();
      await _mostrar(gestionActualizada);
      if (mounted) {
        final mensajeFlotante = gestionActualizada.estadoCita == 'cancelada'
            ? context.tr(
                'Acción registrada correctamente en la reserva.',
                'Action recorded successfully for the booking.',
              )
            : context.tr(
                'Estado de la cita actualizado correctamente.',
                'Appointment status updated successfully.',
              );
        NotificacionFlotanteBloom.mostrar(
          context,
          mensaje: mensajeFlotante,
          tipo: TipoNotificacionFlotante.exito,
        );
      }
    } catch (error) {
      if (mounted) {
        final detalle = _explicar(error);
        setState(() => _error = detalle);
        NotificacionFlotanteBloom.mostrar(
          context,
          mensaje: detalle,
          tipo: TipoNotificacionFlotante.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _ocupada = false);
      }
    }
  }

  Future<void> _cancelar() async {
    if (_ocupada) return;
    try {
      ServicioCancelacionesCitas.validarTexto(_motivo.text);
    } catch (error) {
      setState(() => _error = _explicar(error));
      return;
    }

    GestionCancelacionCita previa;
    setState(() {
      _ocupada = true;
      _error = null;
    });
    try {
      previa = await widget.servicio.obtener(widget.idCita);
      await _mostrar(previa);
    } catch (error) {
      if (mounted) {
        setState(() {
          _ocupada = false;
          _error = _explicar(error);
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() => _ocupada = false);
    if (!previa.puedeCancelar) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        backgroundColor: context.paleta.colorSuperficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          contexto.tr('Confirmar cancelación', 'Confirm cancellation'),
        ),
        content: SingleChildScrollView(
          child: Text(
            contexto.tr(
              'Adelanto de la cita: ${previa.textoMonto}.\n\n'
                  '${previa.textoConsecuencia}\n\n'
                  '${_pagoReportado ? "Has indicado una transferencia que deberá verificar el profesional. " : ""}'
                  'La cita se cancelará y el horario quedará liberado. No se realiza ninguna transferencia automática.',
              'Appointment deposit: ${previa.textoMonto}.\n\n'
                  '${previa.textoConsecuencia}\n\n'
                  '${_pagoReportado ? "You reported a transfer that the specialist will verify. " : ""}'
                  'The appointment will be cancelled and the time slot will be released. No automatic bank transfer is performed.',
            ),
            style: const TextStyle(height: 1.35),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contexto, false),
            child: Text(contexto.tr('Volver', 'Back')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: context.paleta.colorError,
              minimumSize: const Size(132, 42),
            ),
            onPressed: () => Navigator.pop(contexto, true),
            child: Text(contexto.tr('Cancelar cita', 'Cancel appointment')),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    await _operar(
      () => widget.servicio.cancelar(
        previa,
        _motivo.text,
        pagoReportado: _pagoReportado,
      ),
    );
  }

  Future<void> _revisar(bool recibido) async {
    if (_ocupada) return;
    try {
      ServicioCancelacionesCitas.validarTexto(_revision.text);
    } catch (error) {
      setState(() => _error = _explicar(error));
      return;
    }
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        backgroundColor: context.paleta.colorSuperficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          contexto.tr(
            'Registrar verificación bancaria',
            'Record bank verification',
          ),
        ),
        content: Text(
          recibido
              ? contexto.tr(
                  'Confirma únicamente si verificaste el ingreso real en tu cuenta. La cita seguirá cancelada.',
                  'Confirm only if you verified the actual deposit in your account. The appointment will remain cancelled.',
                )
              : contexto.tr(
                  'Registrarás que no recibiste el ingreso reportado. Conservaremos el historial y el motivo. La cita seguirá cancelada.',
                  'You will record that you did not receive the reported deposit. We will keep the history and reason. The appointment will remain cancelled.',
                ),
          style: const TextStyle(height: 1.35),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contexto, false),
            child: Text(contexto.tr('Volver', 'Back')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(148, 42)),
            onPressed: () => Navigator.pop(contexto, true),
            child: Text(contexto.tr('Confirmar resultado', 'Confirm result')),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    await _operar(
      () =>
          widget.servicio.revisarPago(widget.idCita, recibido, _revision.text),
    );
  }

  Future<void> _registrarDevolucion() async {
    if (_ocupada) return;
    try {
      ServicioCancelacionesCitas.validarTexto(_referencia.text, maximo: 150);
    } catch (error) {
      setState(() => _error = _explicar(error));
      return;
    }
    final referencia = _referenciaPendiente ?? _referencia.text.trim();
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        backgroundColor: context.paleta.colorSuperficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          contexto.tr('Registrar devolución manual', 'Record manual refund'),
        ),
        content: Text(
          contexto.tr(
            'Declaro haber devuelto ${_gestion!.textoMonto}. Adjuntaré su comprobante privado. '
                'La app registra esta declaración; no ejecuta ni verifica automáticamente una transferencia bancaria.',
            'I declare that I refunded ${_gestion!.textoMonto}. I will attach the private receipt. '
                'The app records this declaration; it does not automatically execute or verify bank transfers.',
          ),
          style: const TextStyle(height: 1.35),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contexto, false),
            child: Text(contexto.tr('Volver', 'Back')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(156, 42)),
            onPressed: () => Navigator.pop(contexto, true),
            child: Text(contexto.tr('Adjuntar comprobante', 'Attach receipt')),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    await _operar(() async {
      if (_rutaPendiente == null) {
        final archivo = await const ServicioAdelantosCitas()
            .seleccionarImagenComprobante();
        if (archivo == null) return widget.servicio.obtener(widget.idCita);
        final ruta = await widget.servicio.subirDevolucion(
          widget.idCita,
          archivo,
        );
        _rutaPendiente = ruta;
        _referenciaPendiente = referencia;
        _pendientes[widget.servicio.claveSesion(widget.idCita)] = (
          ruta: ruta,
          referencia: referencia,
        );
      }
      return widget.servicio.registrarDevolucion(
        widget.idCita,
        _rutaPendiente!,
        referencia,
      );
    });
  }

  Widget _construirCampoTexto(
    TextEditingController controlador,
    String etiqueta, {
    String? sugerencia,
    int maximo = 500,
    bool habilitado = true,
  }) {
    return TextField(
      controller: controlador,
      enabled: !_ocupada && habilitado,
      maxLength: maximo,
      minLines: 2,
      maxLines: 4,
      decoration: InputDecoration(
        labelText: etiqueta,
        hintText: sugerencia,
        filled: true,
        fillColor: context.paleta.colorFondo,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = _gestion;
    final String tituloPantalla;
    switch (widget.modo) {
      case ModoGestionReserva.historial:
        tituloPantalla = 'Historial de la reserva';
      case ModoGestionReserva.cancelar:
        tituloPantalla = 'Cancelar cita';
      case ModoGestionReserva.completo:
        tituloPantalla = (g != null && !g.puedeCancelar && !g.estaCancelada)
            ? 'Historial de la reserva'
            : 'Cancelación y devolución';
    }

    return Scaffold(
      backgroundColor: context.paleta.colorFondo,
      appBar: AppBar(title: Text(tituloPantalla)),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: ContenedorRecargaBloom(
            alRecargar: _cargar,
            child: ListView(
              physics: ContenedorRecargaBloom.fisicaDesplazamiento,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              children: [
                if (_ocupada && g == null)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: context.paleta.colorPrincipal,
                      ),
                    ),
                  )
                else ...[
                  if (_ocupada)
                    Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: ClipRRect(
                        borderRadius: BorderRadius.all(Radius.circular(8)),
                        child: LinearProgressIndicator(
                          color: context.paleta.colorPrincipal,
                        ),
                      ),
                    ),
                  if (_error != null) ...[
                    _construirBannerMensaje(_error!, esError: true),
                    const SizedBox(height: 12),
                  ],
                  if (_aviso != null) ...[
                    _construirBannerMensaje(_aviso!, esError: false),
                    const SizedBox(height: 12),
                  ],
                  if (g != null) ..._construirContenidoSegunModo(g),
                ],
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _construirContenidoSegunModo(GestionCancelacionCita g) {
    switch (widget.modo) {
      case ModoGestionReserva.historial:
        return [
          _construirTarjetaResumenEconomicoYCita(g),
          const SizedBox(height: 14),
          _construirTarjetaHistorialCronologico(g),
          if (g.rutaComprobante != null) ...[
            const SizedBox(height: 14),
            _construirTarjetaComprobanteDevolucion(),
          ],
        ];
      case ModoGestionReserva.cancelar:
        return [
          _construirTarjetaResumenEconomicoYCita(g),
          const SizedBox(height: 14),
          if (g.puedeCancelar)
            _construirTarjetaFormularioCancelacion(g)
          else
            _construirTarjetaCancelacionNoDisponible(g),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('botonVerHistorialDesdeCancelar'),
              style: TextButton.styleFrom(
                foregroundColor: context.paleta.colorPrincipalOscuro,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              ),
              onPressed: _ocupada ? null : _abrirSoloHistorial,
              icon: const Icon(Icons.history_rounded, size: 18),
              label: const Text(
                'Ver historial de la reserva',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ];
      case ModoGestionReserva.completo:
        return [
          _construirTarjetaResumenEconomicoYCita(g),
          if (g.puedeCancelar) ...[
            const SizedBox(height: 14),
            _construirTarjetaFormularioCancelacion(g),
          ],
          if (g.puedeRevisarPago) ...[
            const SizedBox(height: 14),
            _construirTarjetaRevisionBancaria(),
          ],
          if (g.puedeRegistrarDevolucion) ...[
            const SizedBox(height: 14),
            _construirTarjetaRegistroDevolucion(),
          ],
          const SizedBox(height: 14),
          _construirTarjetaHistorialCronologico(g),
          if (g.rutaComprobante != null) ...[
            const SizedBox(height: 14),
            _construirTarjetaComprobanteDevolucion(),
          ],
        ];
    }
  }

  Future<void> _abrirSoloHistorial() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PantallaGestionCancelacionCita(
          idCita: widget.idCita,
          resumenCita: widget.resumenCita,
          servicio: widget.servicio,
          modo: ModoGestionReserva.historial,
        ),
      ),
    );
  }

  Widget _construirTarjetaCancelacionNoDisponible(GestionCancelacionCita g) {
    final yaCancelada = g.estaCancelada;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            yaCancelada ? Icons.check_circle_outline : Icons.info_outline,
            color: yaCancelada
                ? context.paleta.colorExito
                : context.paleta.colorInformacion,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  yaCancelada ? 'Cita cancelada' : 'Cancelación no disponible',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: context.paleta.colorTexto,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  yaCancelada
                      ? 'Esta reserva ya se encuentra cancelada. Puedes revisar los movimientos registrados en su historial.'
                      : 'Esta reserva ya no admite cancelación desde aquí. Puedes consultar su historial completo.',
                  style: TextStyle(
                    fontSize: 13,
                    color: context.paleta.colorTextoSecundario,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirBannerMensaje(String texto, {required bool esError}) {
    final colorBase = esError
        ? context.paleta.colorError
        : context.paleta.colorAdvertencia;
    final colorFondo = esError
        ? context.paleta.colorFondoError
        : context.paleta.colorFondoAdvertencia;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorFondo,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorBase.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                esError
                    ? Icons.error_outline_rounded
                    : Icons.info_outline_rounded,
                size: 20,
                color: colorBase,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  texto,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colorBase,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          if (esError) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _ocupada ? null : _cargar,
                style: TextButton.styleFrom(
                  foregroundColor: colorBase,
                  minimumSize: const Size(0, 34),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Reintentar'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirTarjetaResumenEconomicoYCita(GestionCancelacionCita g) {
    final contexto = widget.resumenCita;
    final esCancelada = g.estaCancelada || g.estadoCita == 'cancelada';
    final Color colorFondoChip = esCancelada
        ? context.paleta.colorFondoError
        : (g.puedeCancelar
              ? context.paleta.colorLavanda
              : context.paleta.colorSuperficieElevada);
    final Color colorTextoChip = esCancelada
        ? context.paleta.colorError
        : (g.puedeCancelar
              ? context.paleta.colorPrincipalOscuro
              : context.paleta.colorTextoSecundario);

    return Container(
      key: const Key('tarjetaResumenGestionCancelacion'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
        boxShadow: [
          BoxShadow(
            color: context.paleta.colorTexto.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.receipt_long_outlined,
                size: 20,
                color: context.paleta.colorPrincipal,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Resumen de la reserva',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: context.paleta.colorTexto,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: colorFondoChip,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  g.etiquetaEstadoCitaLegible,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: colorTextoChip,
                  ),
                ),
              ),
            ],
          ),
          if (contexto != null &&
              (contexto.nombrePersona != null ||
                  contexto.fechaLegible != null)) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.paleta.colorFondo,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: context.paleta.colorBorde.withValues(alpha: 0.7),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (contexto.nombrePersona != null)
                    Text(
                      contexto.rolPersona != null
                          ? '${contexto.rolPersona}: ${contexto.nombrePersona}'
                          : contexto.nombrePersona!,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                  if (contexto.fechaLegible != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      contexto.rangoHorario != null
                          ? '${contexto.fechaLegible} · ${contexto.rangoHorario}'
                          : contexto.fechaLegible!,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: context.paleta.colorPrincipalOscuro,
                      ),
                    ),
                  ],
                  if (contexto.modalidad != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Modalidad: ${contexto.modalidad}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: context.paleta.colorTextoSecundario,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: context.paleta.colorLavanda.withValues(alpha: 0.42),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: context.paleta.colorPrincipal.withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.payments_outlined,
                      size: 18,
                      color: context.paleta.colorPrincipalOscuro,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Adelanto: ${g.textoMonto}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: context.paleta.colorPrincipalOscuro,
                        ),
                      ),
                    ),
                    Text(
                      g.etiquetaEstadoPagoLegible,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: context.paleta.colorPrincipal,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  g.textoConsecuencia,
                  style: TextStyle(
                    fontSize: 13,
                    color: context.paleta.colorTexto,
                    height: 1.35,
                  ),
                ),
                if (g.estaCancelada) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: context.paleta.colorSuperficie,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: context.paleta.colorBorde),
                    ),
                    child: Text(
                      g.etiquetaDevolucion,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: context.paleta.colorPrincipalOscuro,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Linea de tiempo clara con todos los hitos reales de la reserva y su devolucion.
  Widget _construirTarjetaHistorialCronologico(GestionCancelacionCita g) {
    final hitos = <_HitoHistorialReserva>[];
    final contexto = widget.resumenCita;

    hitos.add(
      _HitoHistorialReserva(
        icono: Icons.event_note_rounded,
        color: context.paleta.colorPrincipal,
        titulo: 'Solicitud registrada',
        detalle: contexto?.fechaSolicitudEcuador != null
            ? 'Creada el ${contexto!.fechaSolicitudEcuador}.'
            : 'Reserva registrada en tu historial de PsicoBloom.',
      ),
    );

    hitos.add(
      _HitoHistorialReserva(
        icono: g.montoCentavos == 0
            ? Icons.check_circle_outline_rounded
            : Icons.account_balance_wallet_outlined,
        color: g.estadoPago == 'recibido'
            ? context.paleta.colorExito
            : context.paleta.colorPrincipalOscuro,
        titulo: g.montoCentavos == 0
            ? 'Reserva sin adelanto económico'
            : 'Estado del adelanto (${g.textoMonto})',
        detalle: g.montoCentavos == 0
            ? 'No se requirió pago previo para esta cita.'
            : '${g.etiquetaEstadoPagoLegible}.',
      ),
    );

    if (g.estaCancelada) {
      final autor = g.etiquetaActorCancelacion != null
          ? 'Cancelada por ${g.etiquetaActorCancelacion}'
          : 'Cita cancelada';
      final partesDetalle = <String>[
        if (g.fechaCancelacion != null) 'Fecha: ${g.fechaCancelacion}',
        if (g.motivo != null && g.motivo!.trim().isNotEmpty)
          'Motivo: ${g.motivo!.trim()}',
      ];
      hitos.add(
        _HitoHistorialReserva(
          icono: Icons.cancel_outlined,
          color: context.paleta.colorError,
          titulo: autor,
          detalle: partesDetalle.isNotEmpty
              ? partesDetalle.join('\n')
              : 'La cita fue cancelada y el horario quedó liberado.',
        ),
      );
    } else if (g.puedeCancelar) {
      hitos.add(
        _HitoHistorialReserva(
          icono: Icons.schedule_rounded,
          color: context.paleta.colorSecundario,
          titulo: 'Reserva activa',
          detalle: 'Aún puedes cancelar esta cita antes de su hora de inicio si necesitas liberar el turno.',
        ),
      );
    } else if (g.estadoCita.trim().toLowerCase() == 'rechazada') {
      hitos.add(
        _HitoHistorialReserva(
          icono: Icons.highlight_off_rounded,
          color: context.paleta.colorError,
          titulo: 'Solicitud rechazada',
          detalle: 'El profesional rechazó la solicitud. El registro se conserva en tu historial.',
        ),
      );
    } else if (g.estadoCita.trim().toLowerCase() == 'rechazada') {
      hitos.add(
        _HitoHistorialReserva(
          icono: Icons.highlight_off_rounded,
          color: context.paleta.colorError,
          titulo: 'Solicitud rechazada',
          detalle: 'El profesional rechazó la solicitud. El registro se conserva en tu historial.',
        ),
      );
    } else {
      final esPendienteVencida =
          g.estadoCita.trim().toLowerCase() == 'pendiente';
      hitos.add(
        _HitoHistorialReserva(
          icono: Icons.inventory_2_outlined,
          color: context.paleta.colorTextoSecundario,
          titulo: esPendienteVencida
              ? 'Solicitud expirada sin confirmación'
              : 'Etapa de cancelación cerrada',
          detalle: esPendienteVencida
              ? 'La fecha programada ya pasó sin confirmarse. Este registro se conserva como consulta histórica.'
              : 'La fecha programada ya comenzó o concluyó, por lo que no admite cambios y se conserva en tu historial.',
        ),
      );
    }

    if (g.motivoRevision != null || g.fechaRevisionPago != null) {
      final partes = <String>[
        if (g.fechaRevisionPago != null) 'Revisado el ${g.fechaRevisionPago}',
        if (g.motivoRevision != null && g.motivoRevision!.trim().isNotEmpty)
          'Verificación del ingreso: ${g.motivoRevision!.trim()}',
      ];
      hitos.add(
        _HitoHistorialReserva(
          icono: g.estadoPago == 'recibido'
              ? Icons.verified_outlined
              : Icons.rule_outlined,
          color: g.estadoPago == 'recibido'
              ? context.paleta.colorExito
              : context.paleta.colorAdvertencia,
          titulo: g.estadoPago == 'recibido'
              ? 'Ingreso bancario verificado'
              : 'Revisión bancaria registrada',
          detalle: partes.join('\n'),
        ),
      );
    }

    if (g.estadoDevolucion == 'pendiente_devolucion' ||
        g.estadoDevolucion == 'registrada' ||
        g.referencia != null) {
      final partesDev = <String>[
        if (g.fechaRegistroDevolucion != null)
          'Registrada el ${g.fechaRegistroDevolucion}',
        if (g.referencia != null && g.referencia!.trim().isNotEmpty)
          'Referencia de devolución: ${g.referencia!.trim()}',
        if (g.estadoDevolucion == 'pendiente_devolucion') 'Pendiente de que el profesional registre el comprobante de devolución.',
      ];
      hitos.add(
        _HitoHistorialReserva(
          icono: g.estadoDevolucion == 'registrada'
              ? Icons.task_alt_rounded
              : Icons.hourglass_top_rounded,
          color: g.estadoDevolucion == 'registrada'
              ? context.paleta.colorSecundario
              : context.paleta.colorAdvertencia,
          titulo: g.etiquetaDevolucion,
          detalle: partesDev.join('\n'),
        ),
      );
    }

    return Container(
      key: const Key('seccionHistorialGestionCita'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.timeline_rounded,
                size: 20,
                color: context.paleta.colorPrincipal,
              ),
              SizedBox(width: 8),
              Text(
                'Historial de la reserva',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: context.paleta.colorTexto,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...List<Widget>.generate(hitos.length, (indice) {
            final hito = hitos[indice];
            final esUltimo = indice == hitos.length - 1;
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 28,
                    child: Column(
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: hito.color.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(hito.icono, size: 15, color: hito.color),
                        ),
                        if (!esUltimo)
                          Expanded(
                            child: Container(
                              width: 2,
                              margin: const EdgeInsets.symmetric(vertical: 3),
                              color: context.paleta.colorBorde,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: esUltimo ? 0 : 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hito.titulo,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: context.paleta.colorTexto,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            hito.detalle,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: context.paleta.colorTextoSecundario,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _construirTarjetaFormularioCancelacion(GestionCancelacionCita g) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Cancelar esta cita',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: context.paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Indica brevemente el motivo para dejar constancia en el historial y liberar el horario.',
            style: TextStyle(
              fontSize: 12.5,
              color: context.paleta.colorTextoSecundario,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 12),
          _construirCampoTexto(
            _motivo,
            'Motivo de cancelación (5 a 500 caracteres)',
            sugerencia:
                'Ej.: Surgió un imprevisto laboral y necesito cancelar.',
          ),
          if (g.rol == 'paciente' &&
              g.montoCentavos > 0 &&
              g.estadoPago == 'no_reportado') ...[
            const SizedBox(height: 6),
            Material(
              color: context.paleta.colorSuperficie,
              child: CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _pagoReportado,
                activeColor: context.paleta.colorPrincipal,
                onChanged: _ocupada
                    ? null
                    : (valor) =>
                          setState(() => _pagoReportado = valor ?? false),
                title: const Text(
                  'Ya realicé la transferencia aunque aún no adjunté comprobante',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'El profesional revisará el ingreso en su cuenta.',
                  style: TextStyle(fontSize: 12),
                ),
                controlAffinity: ListTileControlAffinity.leading,
              ),
            ),
          ],
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: _ocupada ? null : _cancelar,
            style: ElevatedButton.styleFrom(
              backgroundColor: context.paleta.colorError,
              minimumSize: const Size(double.infinity, 46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.event_busy_outlined, size: 19),
            label: Text(
              context.tr(
                'Revisar y cancelar cita',
                'Review and cancel appointment',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaRevisionBancaria() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr(
              'Verificación de ingreso bancario',
              'Bank deposit verification',
            ),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: context.paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            context.tr(
              'Comprueba el movimiento real en tu cuenta bancaria antes de registrar el resultado.',
              'Check the actual transaction in your bank account before recording the result.',
            ),
            style: TextStyle(
              fontSize: 13,
              color: context.paleta.colorTextoSecundario,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          _construirCampoTexto(
            _revision,
            context.tr('Observación de la verificación', 'Verification note'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _ocupada ? null : () => _revisar(false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.paleta.colorError,
                    side: BorderSide(color: context.paleta.colorError),
                    minimumSize: const Size(0, 44),
                  ),
                  child: Text(
                    context.tr('Ingreso no recibido', 'Deposit not received'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: _ocupada ? null : () => _revisar(true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.paleta.colorSecundario,
                    minimumSize: const Size(0, 44),
                  ),
                  child: Text(
                    context.tr('Ingreso recibido', 'Deposit received'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaRegistroDevolucion() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Registrar devolución al paciente',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: context.paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Realiza la transferencia desde tu banca y luego adjunta aquí el comprobante privado. Si falla el envío, reintenta sin volver a transferir.',
            style: TextStyle(
              fontSize: 13,
              color: context.paleta.colorTextoSecundario,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          _construirCampoTexto(
            _referencia,
            'Referencia o número de comprobante',
            maximo: 150,
            habilitado: _rutaPendiente == null,
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: _ocupada ? null : _registrarDevolucion,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 46),
            ),
            icon: const Icon(Icons.upload_file_rounded, size: 19),
            label: Text(
              _rutaPendiente == null
                  ? 'Adjuntar y registrar devolución'
                  : 'Reintentar registro del comprobante ya subido',
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaComprobanteDevolucion() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Comprobante privado de devolución',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: context.paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 10),
          if (_url != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                _url!,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stack) => Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'No se pudo mostrar la imagen. Estira la pantalla hacia abajo para renovar el acceso.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: context.paleta.colorTextoSecundario,
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'Declaración registrada por el profesional (no constituye confirmación bancaria automática).',
            style: TextStyle(
              fontSize: 12,
              color: context.paleta.colorTextoSecundario,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _HitoHistorialReserva {
  const _HitoHistorialReserva({
    required this.icono,
    required this.color,
    required this.titulo,
    required this.detalle,
  });

  final IconData icono;
  final Color color;
  final String titulo;
  final String detalle;
}
