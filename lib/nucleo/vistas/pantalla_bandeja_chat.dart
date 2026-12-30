import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/controladores/controlador_bandeja_chat.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/modelos/chat_mensajeria.dart';
import 'package:boom/nucleo/servicios/servicio_chat.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_conversacion_chat.dart';

/// Bandeja compartida de conversaciones paciente-profesional.
class PantallaBandejaChat extends StatefulWidget {
  const PantallaBandejaChat({
    super.key,
    this.servicioChat = const ServicioChat(),
    this.servicioNotificaciones = const ServicioNotificacionesSistema(),
    this.intervaloConsultaPeriodica = const Duration(seconds: 8),
  });

  final ServicioChat servicioChat;
  final ServicioNotificacionesSistema servicioNotificaciones;
  final Duration intervaloConsultaPeriodica;

  @override
  State<PantallaBandejaChat> createState() => _PantallaBandejaChatState();
}

class _PantallaBandejaChatState extends State<PantallaBandejaChat>
    with WidgetsBindingObserver {
  late final ControladorBandejaChat _controlador;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controlador = ControladorBandejaChat(servicio: widget.servicioChat)
      ..addListener(_actualizar);
    unawaited(_controlador.cargarConversaciones(reiniciar: true));
  }

  void _actualizar() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(
        _controlador.cargarConversaciones(reiniciar: true, silencioso: true),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controlador.removeListener(_actualizar);
    _controlador.dispose();
    super.dispose();
  }

  Future<void> _abrirConversacion(ConversacionChat conversacion) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PantallaConversacionChat(
          idConversacion: conversacion.idConversacion,
          conversacionInicial: conversacion,
          servicioChat: widget.servicioChat,
          servicioNotificaciones: widget.servicioNotificaciones,
          intervaloConsultaPeriodica: widget.intervaloConsultaPeriodica,
        ),
      ),
    );
    if (!mounted) return;
    unawaited(
      _controlador.cargarConversaciones(reiniciar: true, silencioso: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;

    return Scaffold(
      key: const Key('pantallaBandejaChat'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        backgroundColor: paleta.colorSuperficie,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          key: const Key('botonRegresarBandejaChat'),
          tooltip: context.tr('Regresar', 'Back'),
          onPressed: () => Navigator.of(context).maybePop(),
          icon: Icon(Icons.arrow_back_rounded, color: paleta.colorTexto),
        ),
        title: Text(
          context.tr('Mensajes', 'Messages'),
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: paleta.colorTexto,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: paleta.colorBorde),
        ),
      ),
      body: ContenedorRecargaBloom(
        alRecargar: () => _controlador.cargarConversaciones(reiniciar: true),
        child: _construirCuerpo(paleta),
      ),
    );
  }

  Widget _construirCuerpo(PaletaPsicobloom paleta) {
    if (_controlador.estaCargando && _controlador.conversaciones.isEmpty) {
      return Center(
        child: CircularProgressIndicator(color: paleta.colorPrincipal),
      );
    }

    if (_controlador.mensajeError != null &&
        _controlador.conversaciones.isEmpty) {
      return ListView(
        physics: ContenedorRecargaBloom.fisicaDesplazamiento,
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 48),
          Icon(
            Icons.wifi_off_rounded,
            size: 40,
            color: paleta.colorTextoSecundario,
          ),
          const SizedBox(height: 12),
          Text(
            _controlador.mensajeError!,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: paleta.colorTextoSecundario),
          ),
          const SizedBox(height: 16),
          Center(
            child: OutlinedButton.icon(
              key: const Key('botonReintentarBandejaChat'),
              onPressed: () =>
                  unawaited(_controlador.cargarConversaciones(reiniciar: true)),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(context.tr('Reintentar', 'Retry')),
            ),
          ),
        ],
      );
    }

    final conversaciones = _controlador.conversaciones;
    if (conversaciones.isEmpty) {
      return ListView(
        physics: ContenedorRecargaBloom.fisicaDesplazamiento,
        padding: const EdgeInsets.all(28),
        children: [
          const SizedBox(height: 56),
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: paleta.colorLavanda,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.chat_bubble_outline_rounded,
                color: paleta.colorPrincipal,
                size: 30,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            context.tr(
              'Aún no tienes conversaciones',
              'You have no conversations yet',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            context.tr(
              'Cuando inicies una conversación desde una cita o recibas un mensaje, aparecerá aquí.',
              'When you start a conversation from an appointment or receive a message, it will appear here.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.2,
              color: paleta.colorTextoSecundario,
              height: 1.35,
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      key: const Key('listaConversacionesChat'),
      physics: ContenedorRecargaBloom.fisicaDesplazamiento,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: conversaciones.length + (_controlador.hayMas ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, indice) {
        if (indice >= conversaciones.length) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: OutlinedButton.icon(
                key: const Key('botonCargarMasConversacionesChat'),
                onPressed: _controlador.cargandoMas
                    ? null
                    : () => unawaited(_controlador.cargarMas()),
                icon: _controlador.cargandoMas
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: paleta.colorPrincipal,
                        ),
                      )
                    : const Icon(Icons.expand_more_rounded, size: 18),
                label: Text(context.tr('Cargar más', 'Load more')),
              ),
            ),
          );
        }
        return _construirTarjetaConversacion(paleta, conversaciones[indice]);
      },
    );
  }

  Widget _construirTarjetaConversacion(
    PaletaPsicobloom paleta,
    ConversacionChat conversacion,
  ) {
    final fechaTexto = formatearFechaListaConversacionEcuador(
      conversacion.ultimoMensajeEn ?? conversacion.actualizadoEn,
      enIngles: context.esIngles,
    );
    final tieneNoLeidos = conversacion.tieneNoLeidos;

    return Material(
      color: paleta.colorSuperficie,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: Key('itemConversacionChat_${conversacion.idConversacion}'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => unawaited(_abrirConversacion(conversacion)),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: tieneNoLeidos
                  ? paleta.colorPrincipal.withValues(alpha: 0.4)
                  : paleta.colorBorde,
            ),
          ),
          child: Row(
            children: [
              _AvatarInterlocutorChat(
                nombre: conversacion.nombreOtroUsuario,
                fotoUrl: conversacion.fotoOtroUsuario,
                radio: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (tieneNoLeidos) ...[
                          Container(
                            key: Key(
                              'puntoPendienteConversacion_${conversacion.idConversacion}',
                            ),
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                              color: paleta.colorPrincipal,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                        Expanded(
                          child: Text(
                            conversacion.nombreOtroUsuario,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: tieneNoLeidos
                                  ? FontWeight.w800
                                  : FontWeight.w700,
                              color: paleta.colorTexto,
                            ),
                          ),
                        ),
                        if (fechaTexto.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            fechaTexto,
                            style: TextStyle(
                              fontSize: 11.2,
                              fontWeight: tieneNoLeidos
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: tieneNoLeidos
                                  ? paleta.colorPrincipal
                                  : paleta.colorTextoSecundario,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversacion.ultimoMensaje?.trim().isNotEmpty ==
                                    true
                                ? conversacion.ultimoMensaje!.trim()
                                : context.tr(
                                    'Sin mensajes todavía',
                                    'No messages yet',
                                  ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.8,
                              fontWeight: tieneNoLeidos
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: tieneNoLeidos
                                  ? paleta.colorTexto
                                  : paleta.colorTextoSecundario,
                            ),
                          ),
                        ),
                        if (!conversacion.puedeEnviar) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: paleta.colorFondo,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: paleta.colorBorde),
                            ),
                            child: Text(
                              context.tr('Solo lectura', 'Read-only'),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: paleta.colorTextoSecundario,
                              ),
                            ),
                          ),
                        ],
                        if (tieneNoLeidos) ...[
                          const SizedBox(width: 8),
                          Container(
                            key: Key(
                              'badgeNoLeidosConversacion_${conversacion.idConversacion}',
                            ),
                            constraints: const BoxConstraints(
                              minWidth: 20,
                              minHeight: 20,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: BoxDecoration(
                              color: paleta.colorPrincipal,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              conversacion.noLeidos > 99
                                  ? '99+'
                                  : '${conversacion.noLeidos}',
                              style: TextStyle(
                                color: paleta.colorSobrePrincipal,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvatarInterlocutorChat extends StatelessWidget {
  const _AvatarInterlocutorChat({
    required this.nombre,
    this.fotoUrl,
    this.radio = 22,
  });

  final String nombre;
  final String? fotoUrl;
  final double radio;

  String get _inicial {
    final limpio = nombre.trim();
    if (limpio.isEmpty) return 'P';
    return limpio[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final url = fotoUrl?.trim() ?? '';
    return CircleAvatar(
      radius: radio,
      backgroundColor: paleta.colorLavanda,
      backgroundImage: url.isNotEmpty ? NetworkImage(url) : null,
      onBackgroundImageError: url.isNotEmpty ? (_, _) {} : null,
      child: url.isEmpty
          ? Text(
              _inicial,
              style: TextStyle(
                color: paleta.colorPrincipalOscuro,
                fontWeight: FontWeight.w800,
                fontSize: radio * 0.72,
              ),
            )
          : null,
    );
  }
}
