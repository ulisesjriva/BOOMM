import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/modelos/chat_mensajeria.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_chat.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_bandeja_chat.dart';
import 'package:boom/nucleo/vistas/pantalla_conversacion_chat.dart';

/// Boton accesible de mensajes para la barra superior de Paciente y Profesional.
/// Muestra un contador independiente de mensajes sin leer (`1..9` o `9+`).
class BotonMensajesBarra extends StatelessWidget {
  const BotonMensajesBarra({
    super.key,
    required this.noLeidos,
    required this.alPresionar,
    this.claveBoton = const Key('botonMensajesBarra'),
    this.claveBadge = const Key('badgeMensajesBarra'),
    this.colorIcono,
    this.colorBordeBadge,
    this.tamanoIcono = 23,
  });

  final int noLeidos;
  final VoidCallback alPresionar;
  final Key claveBoton;
  final Key claveBadge;
  final Color? colorIcono;
  final Color? colorBordeBadge;
  final double tamanoIcono;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final etiquetaAccesible = noLeidos == 0
        ? context.tr(
            'Mensajes, sin mensajes nuevos',
            'Messages, no new messages',
          )
        : noLeidos == 1
        ? context.tr(
            'Mensajes, 1 mensaje sin leer',
            'Messages, 1 unread message',
          )
        : context.tr(
            'Mensajes, $noLeidos mensajes sin leer',
            'Messages, $noLeidos unread messages',
          );

    return Semantics(
      button: true,
      label: etiquetaAccesible,
      child: IconButton(
        key: claveBoton,
        tooltip: context.tr('Mensajes', 'Messages'),
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        onPressed: alPresionar,
        icon: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(
              noLeidos > 0
                  ? Icons.chat_bubble_rounded
                  : Icons.chat_bubble_outline_rounded,
              color: colorIcono ?? paleta.colorTexto,
              size: tamanoIcono,
            ),
            if (noLeidos > 0)
              Positioned(
                right: -6,
                top: -5,
                child: Container(
                  key: claveBadge,
                  constraints: const BoxConstraints(
                    minWidth: 17,
                    minHeight: 17,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: paleta.colorPrincipal,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: colorBordeBadge ?? paleta.colorFondo,
                      width: 1.4,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    noLeidos > 9 ? '9+' : '$noLeidos',
                    style: TextStyle(
                      color: paleta.colorSobrePrincipal,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Coordinador compartido para abrir la bandeja o una conversacion especifica
/// desde las barras superiores, citas canceladas, incidencias de pago o FCM.
class CoordinadorChatPsicobloom {
  const CoordinadorChatPsicobloom._();

  static Future<void> abrirBandejaConversaciones(
    BuildContext context, {
    ServicioChat servicioChat = const ServicioChat(),
    ServicioNotificacionesSistema servicioNotificaciones =
        const ServicioNotificacionesSistema(),
    Duration intervaloConsultaPeriodica = const Duration(seconds: 8),
  }) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PantallaBandejaChat(
          servicioChat: servicioChat,
          servicioNotificaciones: servicioNotificaciones,
          intervaloConsultaPeriodica: intervaloConsultaPeriodica,
        ),
      ),
    );
    if (servicioChat.estaDisponible) {
      unawaited(ServicioChat.refrescarContadorGlobal(servicioChat));
    }
  }

  /// Abre o recupera la conversacion asociada a una cita via RPC sin enviar
  /// ningun mensaje automaticamente. Permite precargar un borrador editable.
  static Future<void> abrirConversacionDesdeCita(
    BuildContext context, {
    required String idCita,
    String? borradorInicial,
    String? nombreOtroUsuario,
    String? fotoOtroUsuario,
    ServicioChat servicioChat = const ServicioChat(),
    ServicioNotificacionesSistema servicioNotificaciones =
        const ServicioNotificacionesSistema(),
    Duration intervaloConsultaPeriodica = const Duration(seconds: 8),
  }) async {
    try {
      final idConversacion = await servicioChat.abrirConversacionPropia(idCita);
      if (!context.mounted) return;
      final resumenInicial =
          (nombreOtroUsuario != null && nombreOtroUsuario.trim().isNotEmpty)
          ? ConversacionChat(
              idConversacion: idConversacion,
              idPaciente: '',
              idProfesional: '',
              idOtroUsuario: '',
              nombreOtroUsuario: nombreOtroUsuario.trim(),
              fotoOtroUsuario: fotoOtroUsuario,
              puedeEnviar: true,
            )
          : null;

      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => PantallaConversacionChat(
            idConversacion: idConversacion,
            conversacionInicial: resumenInicial,
            idCitaContexto: idCita,
            borradorInicial: borradorInicial,
            servicioChat: servicioChat,
            servicioNotificaciones: servicioNotificaciones,
            intervaloConsultaPeriodica: intervaloConsultaPeriodica,
          ),
        ),
      );
      if (servicioChat.estaDisponible) {
        unawaited(ServicioChat.refrescarContadorGlobal(servicioChat));
      }
    } catch (error) {
      if (!context.mounted) return;
      AvisoTemporalBloom.mostrarError(
        context,
        clave: const Key('avisoErrorAbrirConversacionChat'),
        mensaje: ServicioChat.explicarError(error),
      );
    }
  }

  /// Abre la conversacion indicada por una notificacion FCM o de la bandeja.
  /// Si falta `id_conversacion`, muestra un error discreto sin fallar.
  static Future<void> abrirConversacionDesdeNotificacion(
    BuildContext context, {
    required DestinoNotificacionPush destino,
    ServicioChat servicioChat = const ServicioChat(),
    ServicioNotificacionesSistema servicioNotificaciones =
        const ServicioNotificacionesSistema(),
    Duration intervaloConsultaPeriodica = const Duration(seconds: 8),
  }) async {
    final idConversacion = destino.idConversacion?.trim() ?? '';
    if (idConversacion.isEmpty) {
      if (!context.mounted) return;
      AvisoTemporalBloom.mostrarError(
        context,
        clave: const Key('avisoErrorDestinoChatInvalido'),
        mensaje: context.tr(
          'No se pudo abrir el mensaje porque falta la conversación.',
          'Could not open the message because the conversation is missing.',
        ),
      );
      return;
    }
    if (!context.mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PantallaConversacionChat(
          idConversacion: idConversacion,
          idCitaContexto: destino.idCita,
          servicioChat: servicioChat,
          servicioNotificaciones: servicioNotificaciones,
          intervaloConsultaPeriodica: intervaloConsultaPeriodica,
        ),
      ),
    );
    if (servicioChat.estaDisponible) {
      unawaited(ServicioChat.refrescarContadorGlobal(servicioChat));
    }
  }
}
