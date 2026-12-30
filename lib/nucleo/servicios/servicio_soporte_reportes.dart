import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/nucleo/modelos/reporte_soporte.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_pagos_completos_citas.dart';

typedef EjecutorRpcSoporte = Future<dynamic> Function(
  String nombreFuncion, {
  Map<String, dynamic>? parametros,
});

typedef SubidorEvidenciaSoporte = Future<String> Function({
  required String bucket,
  required String rutaObjeto,
  required Uint8List bytes,
  required String tipoMime,
  required bool upsert,
});

typedef GeneradorUrlTemporalSoporte = Future<String?> Function(
  String bucket,
  String rutaObjeto,
);

typedef SelectorImagenSoporte =
    Future<ArchivoComprobanteSeleccionado?> Function(ImageSource origen);

class ErrorReporteSoporte implements Exception {
  const ErrorReporteSoporte(this.mensaje, {this.codigo});

  final String mensaje;
  final String? codigo;

  @override
  String toString() => mensaje;
}

/// Gestiona reportes de soporte y evidencias privadas exclusivamente mediante
/// las 7 RPC autorizadas y el bucket privado `evidencias-soporte`.
class ServicioSoporteReportes {
  const ServicioSoporteReportes({
    this.ejecutorRpc,
    this.subidorEvidenciaPrivada,
    this.generadorUrlTemporal,
    this.selectorImagen,
    this.lectorUsuarioActualId,
    this.generadorUuidArchivo,
  });

  static const String bucketEvidencias = ReglasReporteSoporte.bucketEvidencias;
  static const int segundosUrlTemporal = 120;

  /// Contador reactivo de reportes pendientes visible en la consola administrativa.
  static final ValueNotifier<int> contadorPendientesAdmin = ValueNotifier<int>(
    0,
  );

  final EjecutorRpcSoporte? ejecutorRpc;
  final SubidorEvidenciaSoporte? subidorEvidenciaPrivada;
  final GeneradorUrlTemporalSoporte? generadorUrlTemporal;
  final SelectorImagenSoporte? selectorImagen;
  final String? Function()? lectorUsuarioActualId;
  final String Function()? generadorUuidArchivo;

  bool get estaDisponible =>
      ejecutorRpc != null || ConfiguracionSupabase.estaConfigurado;

  SupabaseClient get _cliente {
    if (!ConfiguracionSupabase.estaConfigurado) {
      throw const ErrorReporteSoporte(
        'No se pudo conectar con el servidor de soporte.',
      );
    }
    return Supabase.instance.client;
  }

  String? _obtenerUidActual() {
    if (lectorUsuarioActualId != null) {
      return lectorUsuarioActualId!()?.trim();
    }
    if (!ConfiguracionSupabase.estaConfigurado) return null;
    return Supabase.instance.client.auth.currentUser?.id.trim();
  }

  Future<dynamic> _invocarRpc(
    String nombreFuncion, {
    Map<String, dynamic>? parametros,
  }) async {
    if (ejecutorRpc != null) {
      return ejecutorRpc!(nombreFuncion, parametros: parametros);
    }
    if (parametros == null) {
      return _cliente.rpc(nombreFuncion);
    }
    return _cliente.rpc(nombreFuncion, params: parametros);
  }

  /// Actualiza el contador global de reportes pendientes del administrador.
  static Future<int> refrescarPendientesAdmin(
    ServicioSoporteReportes servicio,
  ) async {
    if (!servicio.estaDisponible) return contadorPendientesAdmin.value;
    try {
      final total = await servicio.contarPendientesAdmin();
      if (contadorPendientesAdmin.value != total) {
        contadorPendientesAdmin.value = total;
      }
      return total;
    } catch (_) {
      return contadorPendientesAdmin.value;
    }
  }

  /// Genera una clave de idempotencia segura (1-128 caracteres).
  static String generarClaveIdempotencia() {
    final random = Random.secure();
    final sufijo = List<String>.generate(
      14,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
    return 'sop_${DateTime.now().microsecondsSinceEpoch}_$sufijo';
  }

  /// Valida tamano maximo (5 MiB) y firma real PNG o JPEG reutilizando la
  /// logica probada de comprobantes.
  static ArchivoComprobanteSeleccionado validarBytesEvidencia(Uint8List bytes) {
    try {
      return ServicioPagosCompletosCitas.validarBytesComprobante(bytes);
    } on ErrorPagoCompletoCita {
      throw const ErrorReporteSoporte(
        'La evidencia debe ser una imagen PNG o JPEG válida de hasta 5 MiB.',
      );
    }
  }

  /// Valida que la ruta corresponda a un objeto privado y nunca a una URL.
  static String validarRutaEvidencia(String ruta) {
    final limpia = ruta.trim();
    if (limpia.isEmpty) {
      throw const ErrorReporteSoporte(
        'La ruta de la evidencia no puede estar vacía.',
        codigo: '22023',
      );
    }
    final minusculas = limpia.toLowerCase();
    if (minusculas.startsWith('http://') ||
        minusculas.startsWith('https://') ||
        limpia.contains('..')) {
      throw const ErrorReporteSoporte(
        'Solo se permite registrar la ruta privada de la evidencia, no una URL.',
        codigo: '22023',
      );
    }
    return limpia;
  }

  /// RPC 1: Crea un reporte de soporte del usuario autenticado.
  /// Nunca envia `id_usuario` ni `rol`.
  Future<String> crearReportePropio({
    required String asunto,
    required String tipoInconveniente,
    required String descripcion,
    required String claveIdempotencia,
    String? idCita,
  }) async {
    final asuntoLimpio = asunto.trim();
    if (asuntoLimpio.length < ReglasReporteSoporte.asuntoMinimo ||
        asuntoLimpio.length > ReglasReporteSoporte.asuntoMaximo) {
      throw const ErrorReporteSoporte(
        'El asunto debe tener entre 5 y 140 caracteres.',
        codigo: '22023',
      );
    }
    final tipoValido = TipoInconvenienteSoporte.desdeValor(tipoInconveniente);
    if (tipoValido == null) {
      throw const ErrorReporteSoporte(
        'Selecciona un tipo de inconveniente válido.',
        codigo: '22023',
      );
    }
    final descripcionLimpia = descripcion.trim();
    if (descripcionLimpia.length < ReglasReporteSoporte.descripcionMinima ||
        descripcionLimpia.length > ReglasReporteSoporte.descripcionMaxima) {
      throw const ErrorReporteSoporte(
        'La descripción debe tener entre 10 y 3000 caracteres.',
        codigo: '22023',
      );
    }
    final claveLimpia = claveIdempotencia.trim();
    if (claveLimpia.isEmpty ||
        claveLimpia.length > ReglasReporteSoporte.claveIdempotenciaMaxima) {
      throw const ErrorReporteSoporte(
        'Clave de envío inválida para el reporte.',
        codigo: '22023',
      );
    }
    final idCitaLimpio = idCita?.trim();

    final respuesta = await _invocarRpc(
      'crear_reporte_soporte_propio',
      parametros: <String, dynamic>{
        'p_asunto': asuntoLimpio,
        'p_tipo_inconveniente': tipoValido.valor,
        'p_descripcion': descripcionLimpia,
        'p_clave_idempotencia': claveLimpia,
        'p_id_cita': (idCitaLimpio != null && idCitaLimpio.isNotEmpty)
            ? idCitaLimpio
            : null,
      },
    );

    final idReporte = respuesta?.toString().trim() ?? '';
    if (idReporte.isEmpty) {
      throw const ErrorReporteSoporte(
        'No se recibió confirmación del reporte creado.',
      );
    }
    return idReporte;
  }

  /// RPC 2: Lista los reportes propios del paciente o profesional autenticado.
  Future<List<ReporteSoporte>> listarReportesPropios({
    String? estado,
    int limite = 30,
    int offset = 0,
    String? idReporte,
  }) async {
    final estadoLimpio = estado?.trim().toLowerCase();
    final idReporteLimpio = idReporte?.trim();
    final respuesta = await _invocarRpc(
      'listar_reportes_soporte_propios',
      parametros: <String, dynamic>{
        'p_estado': (estadoLimpio != null && estadoLimpio.isNotEmpty)
            ? estadoLimpio
            : null,
        'p_limite': limite.clamp(1, 100),
        'p_offset': offset < 0 ? 0 : offset,
        'p_id_reporte': (idReporteLimpio != null && idReporteLimpio.isNotEmpty)
            ? idReporteLimpio
            : null,
      },
    );
    if (respuesta is! List) return const <ReporteSoporte>[];
    return respuesta
        .whereType<Map>()
        .map(
          (fila) => ReporteSoporte.desdeMapa(Map<String, dynamic>.from(fila)),
        )
        .toList(growable: false);
  }

  /// RPC 3: Registra la ruta privada de la evidencia una vez subida al bucket.
  Future<bool> adjuntarEvidenciaPropia({
    required String idReporte,
    required String ruta,
  }) async {
    final idLimpio = idReporte.trim();
    if (idLimpio.isEmpty) {
      throw const ErrorReporteSoporte('Identificador de reporte inválido.');
    }
    final rutaValidada = validarRutaEvidencia(ruta);
    final respuesta = await _invocarRpc(
      'adjuntar_evidencia_reporte_propio',
      parametros: <String, dynamic>{
        'p_id_reporte': idLimpio,
        'p_ruta': rutaValidada,
      },
    );
    return respuesta == true;
  }

  /// RPC 4: Lista los reportes de soporte para el administrador activo.
  Future<List<ReporteSoporte>> listarReportesAdmin({
    String? estado,
    int limite = 30,
    int offset = 0,
    String? idReporte,
  }) async {
    final estadoLimpio = estado?.trim().toLowerCase();
    final idReporteLimpio = idReporte?.trim();
    final respuesta = await _invocarRpc(
      'listar_reportes_soporte_admin',
      parametros: <String, dynamic>{
        'p_estado': (estadoLimpio != null && estadoLimpio.isNotEmpty)
            ? estadoLimpio
            : null,
        'p_limite': limite.clamp(1, 100),
        'p_offset': offset < 0 ? 0 : offset,
        'p_id_reporte': (idReporteLimpio != null && idReporteLimpio.isNotEmpty)
            ? idReporteLimpio
            : null,
      },
    );
    if (respuesta is! List) return const <ReporteSoporte>[];
    return respuesta
        .whereType<Map>()
        .map(
          (fila) => ReporteSoporte.desdeMapa(Map<String, dynamic>.from(fila)),
        )
        .toList(growable: false);
  }

  /// RPC 5: Devuelve la cantidad total de reportes pendientes para el admin.
  Future<int> contarPendientesAdmin() async {
    final respuesta = await _invocarRpc('contar_reportes_pendientes_admin');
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

  /// RPC 6: Resuelve un reporte pendiente registrando la respuesta administrativa.
  Future<bool> resolverReporteAdmin({
    required String idReporte,
    required String respuestaAdmin,
  }) async {
    final idLimpio = idReporte.trim();
    if (idLimpio.isEmpty) {
      throw const ErrorReporteSoporte('Identificador de reporte inválido.');
    }
    final respuestaLimpia = respuestaAdmin.trim();
    if (respuestaLimpia.length < ReglasReporteSoporte.respuestaAdminMinima ||
        respuestaLimpia.length > ReglasReporteSoporte.respuestaAdminMaxima) {
      throw const ErrorReporteSoporte(
        'La respuesta debe tener entre 5 y 2000 caracteres.',
        codigo: '22023',
      );
    }
    final respuesta = await _invocarRpc(
      'resolver_reporte_soporte_admin',
      parametros: <String, dynamic>{
        'p_id_reporte': idLimpio,
        'p_respuesta_admin': respuestaLimpia,
      },
    );
    return respuesta == true;
  }

  /// RPC 7: Obtiene el correo institucional de soporte desde Supabase.
  Future<String> obtenerContactoSoporte() async {
    try {
      final respuesta = await _invocarRpc('obtener_contacto_soporte');
      final correo = respuesta?.toString().trim() ?? '';
      return correo.isNotEmpty
          ? correo
          : ReglasReporteSoporte.correoSoporteRespaldo;
    } catch (_) {
      return ReglasReporteSoporte.correoSoporteRespaldo;
    }
  }

  /// Abre la galeria para seleccionar una captura o imagen PNG/JPEG (<= 5 MiB).
  Future<ArchivoComprobanteSeleccionado?> seleccionarImagenEvidencia({
    ImageSource origen = ImageSource.gallery,
  }) async {
    if (selectorImagen != null) {
      return selectorImagen!(origen);
    }
    final picker = ImagePicker();
    final seleccionado = await picker.pickImage(source: origen);
    if (seleccionado == null) return null;
    final bytes = await seleccionado.readAsBytes();
    return validarBytesEvidencia(bytes);
  }

  /// Sube la evidencia al bucket privado `evidencias-soporte` con `upsert: false`
  /// siguiendo exactamente la ruta `$idReporte/$uid/$uuidArchivo.<ext>`.
  Future<String> subirEvidenciaPrivada({
    required String idReporte,
    required ArchivoComprobanteSeleccionado archivo,
  }) async {
    final idLimpio = idReporte.trim();
    if (idLimpio.isEmpty) {
      throw const ErrorReporteSoporte('Identificador de reporte inválido.');
    }
    final uid = _obtenerUidActual();
    if (uid == null || uid.isEmpty) {
      throw const ErrorReporteSoporte(
        'Debes iniciar sesión para adjuntar una evidencia.',
        codigo: '42501',
      );
    }
    final validado = validarBytesEvidencia(archivo.bytes);
    final uuidArchivo =
        (generadorUuidArchivo ??
                ServicioPagosCompletosCitas.generarUuidArchivo)()
            .trim();
    final rutaObjeto =
        '$idLimpio/$uid/$uuidArchivo.${validado.extensionArchivo}';

    if (subidorEvidenciaPrivada != null) {
      return subidorEvidenciaPrivada!(
        bucket: bucketEvidencias,
        rutaObjeto: rutaObjeto,
        bytes: validado.bytes,
        tipoMime: validado.tipoMime,
        upsert: false,
      );
    }

    await _cliente.storage
        .from(bucketEvidencias)
        .uploadBinary(
          rutaObjeto,
          validado.bytes,
          fileOptions: FileOptions(
            contentType: validado.tipoMime,
            upsert: false,
          ),
        );
    return rutaObjeto;
  }

  /// Genera una URL firmada temporal para visualizar una evidencia privada.
  /// Nunca utiliza `getPublicUrl()`.
  Future<String?> obtenerUrlTemporalEvidencia(String rutaObjeto) async {
    final rutaValidada = validarRutaEvidencia(rutaObjeto);
    if (generadorUrlTemporal != null) {
      return generadorUrlTemporal!(bucketEvidencias, rutaValidada);
    }
    return _cliente.storage
        .from(bucketEvidencias)
        .createSignedUrl(rutaValidada, segundosUrlTemporal);
  }

  static String explicarError(Object error) {
    if (error is ErrorReporteSoporte) {
      return error.mensaje;
    }
    if (error is FormatException) {
      return error.message;
    }
    if (error is PostgrestException) {
      final texto = error.message.toLowerCase();
      if (texto.contains('no autorizado') ||
          texto.contains('acceso') ||
          texto.contains('permission') ||
          error.code == '42501') {
        return 'No tienes permiso para realizar esta acción sobre el reporte.';
      }
      if (texto.contains('resuelto')) {
        return 'Este reporte ya fue resuelto y no admite modificaciones.';
      }
      return error.message.trim().isNotEmpty
          ? error.message.trim()
          : 'No se pudo procesar el reporte. Inténtalo nuevamente.';
    }
    final texto = error.toString().toLowerCase();
    if (texto.contains('socketexception') ||
        texto.contains('failed host lookup') ||
        texto.contains('timeout') ||
        texto.contains('network') ||
        texto.contains('conexi') ||
        texto.contains('connection')) {
      return 'Sin conexión. Revisa tu internet e inténtalo nuevamente.';
    }
    if (texto.contains('storage') || texto.contains('evidencia')) {
      return 'No se pudo subir la evidencia al almacenamiento privado.';
    }
    return 'No se pudo completar la operación. Inténtalo nuevamente.';
  }
}
