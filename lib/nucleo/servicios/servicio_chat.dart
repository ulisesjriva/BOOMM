import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/nucleo/modelos/chat_mensajeria.dart';

typedef EjecutorRpcChat = Future<dynamic> Function(
  String nombreFuncion, {
  Map<String, dynamic>? parametros,
});

/// Servicio compartido de mensajeria privada paciente-profesional.
/// Accede exclusivamente mediante las 6 RPC autorizadas de Supabase (nunca
/// mediante `.from()` ni Realtime).
class ServicioChat {
  const ServicioChat({this.ejecutorRpc});

  final EjecutorRpcChat? ejecutorRpc;

  /// Contador global independiente de mensajes sin leer para la insignia de
  /// la barra superior en Paciente y Profesional.
  static final ValueNotifier<int> contadorNoLeidos = ValueNotifier<int>(0);

  /// Indica si existe cliente Supabase configurado o doble de prueba inyectado.
  bool get estaDisponible =>
      ejecutorRpc != null || ConfiguracionSupabase.estaConfigurado;

  /// Actualiza el contador global sin interrumpir la UI ante errores de red.
  static Future<int> refrescarContadorGlobal(ServicioChat servicio) async {
    if (!servicio.estaDisponible) return contadorNoLeidos.value;
    try {
      final total = await servicio.contarMensajesNoLeidosPropios();
      if (contadorNoLeidos.value != total) {
        contadorNoLeidos.value = total;
      }
      return total;
    } catch (_) {
      return contadorNoLeidos.value;
    }
  }

  /// Genera una clave de idempotencia unica para proteger cada envio frente a
  /// reintentos por fallos temporales de red.
  static String generarClaveIdempotencia() {
    final random = Random.secure();
    final sufijo = List<String>.generate(
      14,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
    return 'msg_${DateTime.now().microsecondsSinceEpoch}_$sufijo';
  }

  Future<dynamic> _invocarRpc(
    String nombreFuncion, {
    Map<String, dynamic>? parametros,
  }) async {
    if (ejecutorRpc != null) {
      return ejecutorRpc!(nombreFuncion, parametros: parametros);
    }
    final cliente = Supabase.instance.client;
    if (parametros == null) {
      return cliente.rpc(nombreFuncion);
    }
    return cliente.rpc(nombreFuncion, params: parametros);
  }

  /// RPC 1: Abre o recupera la conversacion asociada a una cita.
  /// Funciona tambien para citas canceladas, rechazadas o finalizadas y nunca
  /// envia mensajes automaticamente.
  Future<String> abrirConversacionPropia(String idCita) async {
    final idLimpio = idCita.trim();
    if (idLimpio.isEmpty) {
      throw const FormatException('Identificador de cita no válido.');
    }
    final respuesta = await _invocarRpc(
      'abrir_conversacion_propia',
      parametros: <String, dynamic>{'p_id_cita': idLimpio},
    );
    final idConversacion = respuesta?.toString().trim() ?? '';
    if (idConversacion.isEmpty) {
      throw const FormatException('No se pudo abrir la conversación.');
    }
    return idConversacion;
  }

  /// RPC 2: Lista las conversaciones del usuario autenticado (max. 100 por consulta).
  Future<List<ConversacionChat>> listarConversacionesPropias({
    int limite = 30,
    int offset = 0,
  }) async {
    final limiteValido = limite.clamp(1, 100);
    final offsetValido = offset < 0 ? 0 : offset;
    final respuesta = await _invocarRpc(
      'listar_conversaciones_propias',
      parametros: <String, dynamic>{
        'p_limite': limiteValido,
        'p_offset': offsetValido,
      },
    );
    if (respuesta is! List) {
      return const <ConversacionChat>[];
    }
    return respuesta
        .whereType<Map>()
        .map(
          (fila) => ConversacionChat.desdeMapa(Map<String, dynamic>.from(fila)),
        )
        .toList(growable: false);
  }

  /// RPC 3: Lista mensajes de una conversacion propia ordenados del mas reciente
  /// al mas antiguo en el servidor.
  Future<List<MensajeChat>> listarMensajesConversacionPropia({
    required String idConversacion,
    int limite = 50,
    String? antesDe,
  }) async {
    final idLimpio = idConversacion.trim();
    if (idLimpio.isEmpty) {
      throw const FormatException('Conversación no válida.');
    }
    final limiteValido = limite.clamp(1, 100);
    final antesDeLimpio = antesDe?.trim();
    final respuesta = await _invocarRpc(
      'listar_mensajes_conversacion_propia',
      parametros: <String, dynamic>{
        'p_id_conversacion': idLimpio,
        'p_limite': limiteValido,
        'p_antes_de': (antesDeLimpio != null && antesDeLimpio.isNotEmpty)
            ? antesDeLimpio
            : null,
      },
    );
    if (respuesta is! List) {
      return const <MensajeChat>[];
    }
    return respuesta
        .whereType<Map>()
        .map((fila) => MensajeChat.desdeMapa(Map<String, dynamic>.from(fila)))
        .toList(growable: false);
  }

  /// RPC 4: Registra un nuevo mensaje propio validando contenido no vacio y
  /// maximo 2000 caracteres. No envia manualmente `id_remitente`.
  Future<MensajeChat> enviarMensajePropio({
    required String idConversacion,
    required String contenido,
    required String claveIdempotencia,
    String? idCita,
  }) async {
    final idConvLimpio = idConversacion.trim();
    if (idConvLimpio.isEmpty) {
      throw const FormatException('Conversación no válida.');
    }
    final textoLimpio = contenido.trim();
    if (textoLimpio.isEmpty) {
      throw const FormatException('Escribe un mensaje antes de enviar.');
    }
    if (textoLimpio.length > BorradoresMensajeChat.maximoCaracteresMensaje) {
      throw const FormatException(
        'El mensaje no puede superar los 2000 caracteres.',
      );
    }
    final claveLimpia = claveIdempotencia.trim();
    if (claveLimpia.isEmpty) {
      throw const FormatException('Clave de envío no válida.');
    }
    final idCitaLimpio = idCita?.trim();

    final respuesta = await _invocarRpc(
      'enviar_mensaje_propio',
      parametros: <String, dynamic>{
        'p_id_conversacion': idConvLimpio,
        'p_contenido': textoLimpio,
        'p_clave_idempotencia': claveLimpia,
        'p_id_cita': (idCitaLimpio != null && idCitaLimpio.isNotEmpty)
            ? idCitaLimpio
            : null,
      },
    );

    if (respuesta is List && respuesta.isNotEmpty && respuesta.first is Map) {
      return MensajeChat.desdeMapa(Map<String, dynamic>.from(respuesta.first));
    }
    if (respuesta is Map) {
      return MensajeChat.desdeMapa(Map<String, dynamic>.from(respuesta));
    }
    throw const FormatException(
      'No se recibió confirmación del mensaje enviado.',
    );
  }

  /// RPC 5: Marca como leidos los mensajes recibidos hasta `hastaIdMensaje` y
  /// sincroniza tambien las notificaciones asociadas en el backend.
  Future<int> marcarMensajesLeidosPropios({
    required String idConversacion,
    required String hastaIdMensaje,
  }) async {
    final idConvLimpio = idConversacion.trim();
    final idMensajeLimpio = hastaIdMensaje.trim();
    if (idConvLimpio.isEmpty || idMensajeLimpio.isEmpty) {
      return 0;
    }
    final respuesta = await _invocarRpc(
      'marcar_mensajes_leidos_propios',
      parametros: <String, dynamic>{
        'p_id_conversacion': idConvLimpio,
        'p_hasta_id_mensaje': idMensajeLimpio,
      },
    );
    if (respuesta is int) return respuesta < 0 ? 0 : respuesta;
    if (respuesta is num) {
      final total = respuesta.toInt();
      return total < 0 ? 0 : total;
    }
    if (respuesta is String) {
      final total = int.tryParse(respuesta.trim()) ?? 0;
      return total < 0 ? 0 : total;
    }
    return 0;
  }

  /// RPC 6: Devuelve el total real de mensajes sin leer del usuario actual.
  Future<int> contarMensajesNoLeidosPropios() async {
    final respuesta = await _invocarRpc('contar_mensajes_no_leidos_propios');
    if (respuesta is int) return respuesta < 0 ? 0 : respuesta;
    if (respuesta is num) {
      final total = respuesta.toInt();
      return total < 0 ? 0 : total;
    }
    if (respuesta is String) {
      final total = int.tryParse(respuesta.trim()) ?? 0;
      return total < 0 ? 0 : total;
    }
    return 0;
  }

  /// Traduce errores tecnicos de red o Supabase a mensajes claros en español.
  static String explicarError(Object error) {
    if (error is FormatException) {
      return error.message;
    }
    if (error is PostgrestException) {
      final texto = error.message.toLowerCase();
      if (texto.contains('no autorizado') ||
          texto.contains('acceso') ||
          texto.contains('permission') ||
          error.code == '42501') {
        return 'No tienes acceso a esta conversación.';
      }
      if (texto.contains('solo lectura') || texto.contains('puede_enviar')) {
        return 'Esta conversación no permite enviar nuevos mensajes.';
      }
      if (texto.contains('2000') || texto.contains('longitud')) {
        return 'El mensaje no puede superar los 2000 caracteres.';
      }
      return error.message.trim().isNotEmpty
          ? error.message.trim()
          : 'No se pudo completar la operación en el chat.';
    }
    final texto = error.toString().toLowerCase();
    if (texto.contains('socketexception') ||
        texto.contains('failed host lookup') ||
        texto.contains('network') ||
        texto.contains('conexi') ||
        texto.contains('connection') ||
        texto.contains('timeout') ||
        texto.contains('red')) {
      return 'Sin conexión. Revisa tu internet e inténtalo nuevamente.';
    }
    if (texto.contains('no tienes acceso') ||
        texto.contains('no autorizado') ||
        texto.contains('acceso denegado')) {
      return 'No tienes acceso a esta conversación.';
    }
    return 'No se pudo completar la operación. Inténtalo nuevamente.';
  }
}
