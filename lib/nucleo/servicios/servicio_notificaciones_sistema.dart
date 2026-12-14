import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';

typedef EjecutorRpcNotificaciones = Future<dynamic> Function(
  String nombreFuncion, {
  Map<String, dynamic>? parametros,
});

/// Cliente de acceso a las RPC de tokens FCM, preferencias e historial de
/// notificaciones definidas en Supabase (Script 35).
class ServicioNotificacionesSistema {
  final EjecutorRpcNotificaciones? ejecutorRpc;

  const ServicioNotificacionesSistema({this.ejecutorRpc});

  bool get estaDisponible =>
      ejecutorRpc != null || ConfiguracionSupabase.estaConfigurado;

  Future<dynamic> _invocarRpc(
    String nombreFuncion, {
    Map<String, dynamic>? parametros,
  }) async {
    if (ejecutorRpc != null) {
      return ejecutorRpc!(nombreFuncion, parametros: parametros);
    }
    return Supabase.instance.client.rpc(nombreFuncion, params: parametros);
  }

  /// Registra o actualiza el token FCM del dispositivo actual para el usuario
  /// autenticado (si otro usuario usaba el mismo telefono, lo reasigna).
  Future<void> registrarTokenFcm(
    String tokenFcm, {
    String plataforma = 'android',
  }) async {
    final limpio = tokenFcm.trim();
    if (!estaDisponible || limpio.length < 20) {
      return;
    }
    await _invocarRpc(
      'registrar_token_fcm_propio',
      parametros: <String, dynamic>{
        'p_token_fcm': limpio,
        'p_plataforma': plataforma,
      },
    );
  }

  /// Desvincula el token FCM del dispositivo antes de cerrar sesion.
  Future<void> eliminarTokenFcm(String tokenFcm) async {
    final limpio = tokenFcm.trim();
    if (!estaDisponible || limpio.isEmpty) {
      return;
    }
    await _invocarRpc(
      'eliminar_token_fcm_propio',
      parametros: <String, dynamic>{'p_token_fcm': limpio},
    );
  }

  /// Consulta las preferencias de notificaciones del usuario actual.
  Future<PreferenciasNotificaciones> obtenerPreferencias() async {
    if (!estaDisponible) {
      return const PreferenciasNotificaciones();
    }
    final respuesta = await _invocarRpc(
      'obtener_preferencias_notificaciones_propias',
    );
    if (respuesta is List && respuesta.isNotEmpty && respuesta.first is Map) {
      return PreferenciasNotificaciones.desdeMapa(
        Map<String, dynamic>.from(respuesta.first as Map),
      );
    }
    if (respuesta is Map) {
      return PreferenciasNotificaciones.desdeMapa(
        Map<String, dynamic>.from(respuesta),
      );
    }
    return const PreferenciasNotificaciones();
  }

  /// Persiste las preferencias de notificaciones del usuario actual.
  Future<void> guardarPreferencias(
    PreferenciasNotificaciones preferencias,
  ) async {
    if (!estaDisponible) {
      return;
    }
    await _invocarRpc(
      'guardar_preferencias_notificaciones_propias',
      parametros: <String, dynamic>{
        'p_push_habilitado': preferencias.pushHabilitado,
        'p_recordatorios_habilitados': preferencias.recordatoriosHabilitados,
        'p_resumen_diario_habilitado': preferencias.resumenDiarioHabilitado,
      },
    );
  }

  /// Lista las notificaciones recientes persistidas para el usuario actual.
  Future<List<NotificacionSistema>> listarNotificaciones({
    int limite = 30,
  }) async {
    if (!estaDisponible) {
      return const <NotificacionSistema>[];
    }
    final respuesta = await _invocarRpc(
      'listar_notificaciones_propias',
      parametros: <String, dynamic>{'p_limite': limite},
    );
    if (respuesta is! List) {
      return const <NotificacionSistema>[];
    }
    return respuesta
        .whereType<Map>()
        .map(
          (fila) =>
              NotificacionSistema.desdeMapa(Map<String, dynamic>.from(fila)),
        )
        .toList(growable: false);
  }

  /// Marca una notificacion especifica como leida en el servidor.
  Future<void> marcarLeida(String idEvento) async {
    final limpio = idEvento.trim();
    if (!estaDisponible || limpio.isEmpty) {
      return;
    }
    await _invocarRpc(
      'marcar_notificacion_leida_propia',
      parametros: <String, dynamic>{'p_id_evento': limpio},
    );
  }

  /// Marca todas las notificaciones del usuario actual como leidas.
  Future<void> marcarTodasLeidas() async {
    if (!estaDisponible) {
      return;
    }
    await _invocarRpc('marcar_todas_notificaciones_leidas_propias');
  }
}
