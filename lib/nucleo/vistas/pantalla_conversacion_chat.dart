import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/nucleo/controladores/controlador_conversacion_chat.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/modelos/chat_mensajeria.dart';
import 'package:boom/nucleo/servicios/servicio_chat.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Pantalla compartida de conversacion individual paciente-profesional.
/// Solo texto (sin audios, llamadas, archivos adjuntos ni videollamadas).
class PantallaConversacionChat extends StatefulWidget {
  const PantallaConversacionChat({
    super.key,
    required this.idConversacion,
    this.conversacionInicial,
    this.idCitaContexto,
    this.borradorInicial,
    this.servicioChat = const ServicioChat(),
    this.servicioNotificaciones = const ServicioNotificacionesSistema(),
    this.intervaloConsultaPeriodica = const Duration(seconds: 8),
  });

  final String idConversacion;
  final ConversacionChat? conversacionInicial;
  final String? idCitaContexto;
  final String? borradorInicial;
  final ServicioChat servicioChat;
  final ServicioNotificacionesSistema servicioNotificaciones;
  final Duration intervaloConsultaPeriodica;

  @override
  State<PantallaConversacionChat> createState() =>
      _PantallaConversacionChatState();
}

class _PantallaConversacionChatState extends State<PantallaConversacionChat>
    with WidgetsBindingObserver {
  late final ControladorConversacionChat _controlador;
  late final TextEditingController _controladorTexto;
  final ScrollController _controladorScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controladorTexto = TextEditingController(
      text: widget.borradorInicial ?? '',
    );
    _controlador = ControladorConversacionChat(
      idConversacion: widget.idConversacion,
      servicio: widget.servicioChat,
      servicioNotificaciones: widget.servicioNotificaciones,
      conversacionInicial: widget.conversacionInicial,
      idCitaContexto: widget.idCitaContexto,
      intervaloConsultaPeriodica: widget.intervaloConsultaPeriodica,
    )..addListener(_alCambiarControlador);

    unawaited(_iniciarConversacion());
  }

  Future<void> _iniciarConversacion() async {
    await _controlador.cargarMensajes(silencioso: false);
    if (!mounted) return;
    _desplazarAlFinal();
    _controlador.iniciarConsultaPeriodica();
  }

  void _alCambiarControlador() {
    if (mounted) {
      setState(() {});
    }
  }

  void _desplazarAlFinal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controladorScroll.hasClients) return;
      _controladorScroll.jumpTo(_controladorScroll.position.maxScrollExtent);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    if (state == AppLifecycleState.resumed) {
      unawaited(_controlador.cargarMensajes(silencioso: true));
      _controlador.iniciarConsultaPeriodica();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _controlador.pausarConsultaPeriodica();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controlador.pausarConsultaPeriodica();
    _controlador.removeListener(_alCambiarControlador);
    _controlador.dispose();
    _controladorTexto.dispose();
    _controladorScroll.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_controlador.enviando) return;
    final textoActual = _controladorTexto.text;
    final enviado = await _controlador.enviarMensaje(textoActual);
    if (!mounted) return;
    if (enviado) {
      _controladorTexto.clear();
      _desplazarAlFinal();
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final conv = _controlador.conversacion;
    final nombre = conv?.nombreOtroUsuario.trim().isNotEmpty == true
        ? conv!.nombreOtroUsuario.trim()
        : context.tr('Conversación', 'Conversation');
    final fotoUrl = conv?.fotoOtroUsuario?.trim() ?? '';

    return Scaffold(
      key: const Key('pantallaConversacionChat'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        backgroundColor: paleta.colorSuperficie,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          key: const Key('botonRegresarConversacionChat'),
          tooltip: context.tr('Regresar', 'Back'),
          onPressed: () => Navigator.of(context).maybePop(),
          icon: Icon(Icons.arrow_back_rounded, color: paleta.colorTexto),
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: paleta.colorLavanda,
              backgroundImage: fotoUrl.isNotEmpty
                  ? NetworkImage(fotoUrl)
                  : null,
              onBackgroundImageError: fotoUrl.isNotEmpty ? (_, _) {} : null,
              child: fotoUrl.isEmpty
                  ? Text(
                      nombre.isNotEmpty ? nombre[0].toUpperCase() : 'P',
                      style: TextStyle(
                        color: paleta.colorPrincipalOscuro,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                nombre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: paleta.colorTexto,
                ),
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: paleta.colorBorde),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(child: _construirAreaMensajes(paleta)),
            if (_controlador.mensajeErrorEnvio != null)
              _construirBannerErrorEnvio(paleta),
            if (!_controlador.puedeEnviar)
              _construirBannerSoloLectura(paleta)
            else if (_controlador.mensajeErrorCarga == null ||
                _controlador.mensajes.isNotEmpty)
              _construirBarraRedaccion(paleta),
          ],
        ),
      ),
    );
  }

  Widget _construirAreaMensajes(PaletaPsicobloom paleta) {
    if (_controlador.estaCargando && _controlador.mensajes.isEmpty) {
      return Center(
        child: CircularProgressIndicator(color: paleta.colorPrincipal),
      );
    }

    if (_controlador.mensajeErrorCarga != null &&
        _controlador.mensajes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 40,
                color: paleta.colorError,
              ),
              const SizedBox(height: 12),
              Text(
                _controlador.mensajeErrorCarga!,
                key: const Key('textoErrorCargaConversacionChat'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: paleta.colorTextoSecundario,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  OutlinedButton.icon(
                    key: const Key('botonReintentarCargaChat'),
                    onPressed: () => unawaited(
                      _controlador.cargarMensajes(silencioso: false),
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(context.tr('Reintentar', 'Retry')),
                  ),
                  TextButton(
                    key: const Key('botonVolverDesdeErrorChat'),
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: Text(context.tr('Volver', 'Back')),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final mensajes = _controlador.mensajes;
    if (mensajes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.chat_bubble_outline_rounded,
                size: 36,
                color: paleta.colorPrincipal,
              ),
              const SizedBox(height: 10),
              Text(
                context.tr(
                  'Aún no hay mensajes en esta conversación.',
                  'There are no messages in this conversation yet.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: paleta.colorTexto,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _controlador.puedeEnviar
                    ? context.tr(
                        'Puedes escribir un mensaje cuando lo necesites.',
                        'You can write a message whenever you need.',
                      )
                    : context.tr(
                        'Esta conversación está en modo solo lectura.',
                        'This conversation is read-only.',
                      ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.8,
                  color: paleta.colorTextoSecundario,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      key: const Key('listaMensajesChat'),
      controller: _controladorScroll,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      itemCount: mensajes.length + (_controlador.hayMensajesAnteriores ? 1 : 0),
      itemBuilder: (context, indice) {
        if (_controlador.hayMensajesAnteriores && indice == 0) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OutlinedButton.icon(
                key: const Key('botonCargarMensajesAnterioresChat'),
                onPressed: _controlador.cargandoAnteriores
                    ? null
                    : () => unawaited(_controlador.cargarMensajesAnteriores()),
                style: OutlinedButton.styleFrom(
                  backgroundColor: paleta.colorSuperficie,
                  shape: const StadiumBorder(),
                  side: BorderSide(color: paleta.colorBorde),
                ),
                icon: _controlador.cargandoAnteriores
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: paleta.colorPrincipal,
                        ),
                      )
                    : const Icon(Icons.history_rounded, size: 17),
                label: Text(
                  context.tr(
                    'Cargar mensajes anteriores',
                    'Load older messages',
                  ),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          );
        }

        final idxMensaje = _controlador.hayMensajesAnteriores
            ? indice - 1
            : indice;
        return _construirBurbujaMensaje(paleta, mensajes[idxMensaje]);
      },
    );
  }

  Widget _construirBurbujaMensaje(
    PaletaPsicobloom paleta,
    MensajeChat mensaje,
  ) {
    final esPropio = mensaje.esPropio;
    final horaTexto = formatearHoraMensajeEcuador(mensaje.creadoEn);
    final anchoMax = MediaQuery.sizeOf(context).width * 0.76;

    return Align(
      key: Key('burbujaMensajeChat_${mensaje.idMensaje}'),
      alignment: esPropio ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: anchoMax),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(13, 9, 13, 8),
        decoration: BoxDecoration(
          color: esPropio ? paleta.colorPrincipal : paleta.colorSuperficie,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(esPropio ? 16 : 4),
            bottomRight: Radius.circular(esPropio ? 4 : 16),
          ),
          border: esPropio ? null : Border.all(color: paleta.colorBorde),
        ),
        child: Column(
          crossAxisAlignment: esPropio
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              mensaje.contenido,
              style: TextStyle(
                fontSize: 13.8,
                color: esPropio
                    ? paleta.colorSobrePrincipal
                    : paleta.colorTexto,
                height: 1.32,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (horaTexto.isNotEmpty)
                  Text(
                    horaTexto,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: esPropio
                          ? paleta.colorSobrePrincipal.withValues(alpha: 0.82)
                          : paleta.colorTextoSecundario,
                    ),
                  ),
                if (esPropio) ...[
                  const SizedBox(width: 4),
                  Icon(
                    mensaje.estaLeido
                        ? Icons.done_all_rounded
                        : Icons.check_rounded,
                    key: Key('estadoLecturaMensaje_${mensaje.idMensaje}'),
                    size: 13,
                    color: mensaje.estaLeido
                        ? const Color(0xFFBBF7D0)
                        : paleta.colorSobrePrincipal.withValues(alpha: 0.78),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _construirBannerErrorEnvio(PaletaPsicobloom paleta) {
    return Container(
      key: const Key('bannerErrorEnvioChat'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: paleta.colorFondoError,
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, size: 17, color: paleta.colorError),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _controlador.mensajeErrorEnvio!,
              style: TextStyle(
                fontSize: 12.2,
                fontWeight: FontWeight.w600,
                color: paleta.colorError,
              ),
            ),
          ),
          IconButton(
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            padding: EdgeInsets.zero,
            onPressed: _controlador.limpiarErrorEnvio,
            icon: Icon(Icons.close_rounded, size: 16, color: paleta.colorError),
          ),
        ],
      ),
    );
  }

  Widget _construirBannerSoloLectura(PaletaPsicobloom paleta) {
    return Container(
      key: const Key('avisoSoloLecturaChat'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        border: Border(top: BorderSide(color: paleta.colorBorde)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.lock_outline_rounded,
            size: 18,
            color: paleta.colorTextoSecundario,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              context.tr(
                'Esta conversación está en modo solo lectura. No puedes enviar nuevos mensajes.',
                'This conversation is read-only. You cannot send new messages.',
              ),
              style: TextStyle(
                fontSize: 12.8,
                fontWeight: FontWeight.w600,
                color: paleta.colorTextoSecundario,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirBarraRedaccion(PaletaPsicobloom paleta) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        border: Border(top: BorderSide(color: paleta.colorBorde)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              key: const Key('campoMensajeChat'),
              controller: _controladorTexto,
              minLines: 1,
              maxLines: 4,
              maxLength: BorradoresMensajeChat.maximoCaracteresMensaje,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(fontSize: 14, color: paleta.colorTexto),
              decoration: InputDecoration(
                hintText: context.tr(
                  'Escribe un mensaje...',
                  'Write a message...',
                ),
                counterText: '',
                filled: true,
                fillColor: paleta.colorFondo,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide(color: paleta.colorBorde),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide(color: paleta.colorBorde),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide(
                    color: paleta.colorPrincipal,
                    width: 1.4,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 44,
            height: 44,
            child: ElevatedButton(
              key: const Key('botonEnviarMensajeChat'),
              onPressed: _controlador.enviando
                  ? null
                  : () => unawaited(_enviar()),
              style: ElevatedButton.styleFrom(
                backgroundColor: paleta.colorPrincipal,
                foregroundColor: paleta.colorSobrePrincipal,
                padding: EdgeInsets.zero,
                minimumSize: const Size(44, 44),
                shape: const CircleBorder(),
              ),
              child: _controlador.enviando
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: paleta.colorSobrePrincipal,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 19),
            ),
          ),
        ],
      ),
    );
  }
}
