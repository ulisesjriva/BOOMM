import 'dart:math';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/pago_completo_cita.dart';
import 'package:boom/modulos/profesional/servicios/servicio_cobro_profesional.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/utilidades/traductor_errores_supabase.dart';

typedef EjecutorRpcPagosCompletos = Future<dynamic> Function(
  String nombreFuncion, {
  Map<String, dynamic>? parametros,
});

typedef SubidorComprobantePagoCompleto = Future<String> Function({
  required String bucket,
  required String rutaObjeto,
  required Uint8List bytes,
  required String tipoMime,
  required bool upsert,
});

typedef GeneradorUrlTemporalPagoCompleto = Future<String?> Function(
  String bucket,
  String rutaObjeto,
);

typedef SelectorComprobantePagoCompleto =
    Future<ArchivoComprobanteSeleccionado?> Function(ImageSource origen);

class ErrorPagoCompletoCita implements Exception {
  final String mensaje;
  final String? codigo;

  const ErrorPagoCompletoCita(this.mensaje, {this.codigo});

  @override
  String toString() => mensaje;
}

/// Gestiona los pagos completos posteriores a la atencion mediante las RPC
/// autorizadas (`listar_pagos_completos_propios` y
/// `registrar_comprobante_pago_completo`) y el almacenamiento privado
/// (`comprobantes-pago-completo` y `qr-cobro-profesionales`).
class ServicioPagosCompletosCitas {
  static const String bucketQrPrivados =
      ServicioCobroProfesional.nombreBucketQrPrivado;
  static const String bucketComprobantesPagoCompleto =
      'comprobantes-pago-completo';
  static const int limiteBytesComprobante = 5 * 1024 * 1024; // 5 MiB
  static const int segundosUrlTemporal = 120;

  final EjecutorRpcPagosCompletos? ejecutorRpc;
  final SubidorComprobantePagoCompleto? subidorComprobantePrivado;
  final GeneradorUrlTemporalPagoCompleto? generadorUrlTemporal;
  final SelectorComprobantePagoCompleto? selectorComprobante;
  final String? Function()? lectorUsuarioActualId;
  final String Function()? generadorUuidArchivo;

  const ServicioPagosCompletosCitas({
    this.ejecutorRpc,
    this.subidorComprobantePrivado,
    this.generadorUrlTemporal,
    this.selectorComprobante,
    this.lectorUsuarioActualId,
    this.generadorUuidArchivo,
  });

  SupabaseClient get _cliente {
    if (!ConfiguracionSupabase.estaConfigurado) {
      throw const ErrorPagoCompletoCita(
        'No se pudo conectar con el servidor para gestionar el pago completo.',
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
  }) {
    if (ejecutorRpc != null) {
      return ejecutorRpc!(nombreFuncion, parametros: parametros);
    }
    return _cliente.rpc(nombreFuncion, params: parametros);
  }

  /// Genera un identificador UUID v4 criptograficamente seguro sin depender de
  /// paquetes externos.
  static String generarUuidArchivo() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0F) | 0x40;
    bytes[8] = (bytes[8] & 0x3F) | 0x80;
    String hex(int inicio, int fin) => bytes
        .sublist(inicio, fin)
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }

  /// Valida tamano maximo (5 MiB) y firma real de bytes PNG o JPEG.
  static ArchivoComprobanteSeleccionado validarBytesComprobante(
    Uint8List bytes,
  ) {
    if (bytes.isEmpty) {
      throw const ErrorPagoCompletoCita(
        'El archivo del comprobante está vacío.',
      );
    }
    if (bytes.lengthInBytes > limiteBytesComprobante) {
      throw const ErrorPagoCompletoCita(
        'El comprobante supera el límite permitido de 5 MiB.',
      );
    }
    try {
      final validado = ServicioCobroProfesional.validarBytesQr(bytes);
      return ArchivoComprobanteSeleccionado(
        bytes: validado.bytes,
        extensionArchivo: validado.extensionArchivo,
        tipoMime: validado.tipoMime,
      );
    } on ErrorCobroProfesional {
      throw const ErrorPagoCompletoCita(
        'El comprobante debe ser una imagen PNG o JPEG válida de hasta 5 MiB.',
      );
    }
  }

  /// Verifica que la ruta corresponda a un objeto privado y nunca a una URL
  /// firmada o publica.
  static String validarRutaComprobante(String ruta) {
    final limpia = ruta.trim();
    if (limpia.isEmpty) {
      throw const ErrorPagoCompletoCita(
        'La ruta del comprobante no puede estar vacía.',
        codigo: '22023',
      );
    }
    final minusculas = limpia.toLowerCase();
    if (minusculas.startsWith('http://') ||
        minusculas.startsWith('https://') ||
        limpia.contains('..')) {
      throw const ErrorPagoCompletoCita(
        'Solo se permite registrar la ruta privada del comprobante, no una URL.',
        codigo: '22023',
      );
    }
    return limpia;
  }

  Future<Map<String, PagoCompletoCita>> listarPagosCompletosPropios() async {
    final uid = _obtenerUidActual();
    if (uid == null || uid.isEmpty) {
      throw const ErrorPagoCompletoCita(
        'Debes iniciar sesión con una cuenta activa para consultar los pagos completos.',
        codigo: '42501',
      );
    }

    try {
      final respuesta = await _invocarRpc('listar_pagos_completos_propios');
      if (respuesta is! List) {
        throw const ErrorPagoCompletoCita(
          'La respuesta de pagos completos tiene un formato inesperado.',
        );
      }

      final mapa = <String, PagoCompletoCita>{};
      for (final fila in respuesta) {
        if (fila is! Map) {
          throw const ErrorPagoCompletoCita(
            'Uno de los registros de pago completo recibidos está malformado.',
          );
        }
        final pago = PagoCompletoCita.desdeMapa(
          Map<String, dynamic>.from(fila),
        );
        mapa[pago.idCita] = pago;
      }
      return Map<String, PagoCompletoCita>.unmodifiable(mapa);
    } on ErrorPagoCompletoCita {
      rethrow;
    } on FormatException {
      throw const ErrorPagoCompletoCita(
        'Los datos de pago completo recibidos no son consistentes. Inténtalo de nuevo.',
      );
    } on PostgrestException catch (error) {
      throw ErrorPagoCompletoCita(explicarError(error), codigo: error.code);
    } catch (_) {
      throw const ErrorPagoCompletoCita(
        'No se pudieron consultar los pagos completos. Revisa tu conexión e inténtalo de nuevo.',
      );
    }
  }

  Future<ArchivoComprobanteSeleccionado?> seleccionarImagenComprobante({
    ImageSource origen = ImageSource.gallery,
  }) async {
    try {
      if (selectorComprobante != null) {
        final seleccionado = await selectorComprobante!(origen);
        if (seleccionado == null) return null;
        return validarBytesComprobante(seleccionado.bytes);
      }

      final selector = ImagePicker();
      final archivo = await selector.pickImage(source: origen);
      if (archivo == null) return null;
      final bytes = await archivo.readAsBytes();
      return validarBytesComprobante(bytes);
    } on ErrorPagoCompletoCita {
      rethrow;
    } catch (_) {
      throw const ErrorPagoCompletoCita(
        'No se pudo acceder a la galería para seleccionar el comprobante.',
      );
    }
  }

  /// Sube el comprobante al bucket privado `comprobantes-pago-completo` bajo
  /// la estructura obligatoria `id_cita/uid_usuario/uuid_archivo.<ext>` con
  /// `upsert: false`.
  Future<String> subirComprobantePagoCompleto({
    required String idCita,
    required ArchivoComprobanteSeleccionado archivo,
  }) async {
    final uid = _obtenerUidActual();
    if (uid == null || uid.isEmpty) {
      throw const ErrorPagoCompletoCita(
        'Sesión no válida para subir el comprobante.',
        codigo: '42501',
      );
    }

    final idCitaLimpio = idCita.trim();
    if (idCitaLimpio.isEmpty) {
      throw const ErrorPagoCompletoCita(
        'Debes indicar la cita asociada al comprobante.',
        codigo: '22023',
      );
    }

    final validado = validarBytesComprobante(archivo.bytes);
    final uuidArchivo = (generadorUuidArchivo ?? generarUuidArchivo)().trim();
    final rutaObjeto =
        '$idCitaLimpio/$uid/$uuidArchivo.${validado.extensionArchivo}';

    try {
      if (subidorComprobantePrivado != null) {
        final rutaDevuelta = await subidorComprobantePrivado!(
          bucket: bucketComprobantesPagoCompleto,
          rutaObjeto: rutaObjeto,
          bytes: validado.bytes,
          tipoMime: validado.tipoMime,
          upsert: false,
        );
        return validarRutaComprobante(rutaDevuelta);
      }

      await _cliente.storage
          .from(bucketComprobantesPagoCompleto)
          .uploadBinary(
            rutaObjeto,
            validado.bytes,
            fileOptions: FileOptions(
              upsert: false,
              contentType: validado.tipoMime,
            ),
          );
      return rutaObjeto;
    } on ErrorPagoCompletoCita {
      rethrow;
    } on StorageException catch (error) {
      throw ErrorPagoCompletoCita(
        TraductorErroresSupabase.traducirErrorAlmacenamiento(
          error,
          accionPorDefecto:
              'No se pudo subir el comprobante privado en este momento.',
        ),
      );
    } catch (_) {
      throw const ErrorPagoCompletoCita(
        'No se pudo subir el comprobante. Revisa tu conexión e inténtalo nuevamente.',
      );
    }
  }

  /// Registra en el servidor la ruta privada ya subida mediante la RPC
  /// `registrar_comprobante_pago_completo`.
  Future<bool> registrarComprobantePagoCompleto({
    required String idCita,
    required String rutaComprobante,
  }) async {
    final uid = _obtenerUidActual();
    if (uid == null || uid.isEmpty) {
      throw const ErrorPagoCompletoCita(
        'Sesión no válida para registrar el comprobante.',
        codigo: '42501',
      );
    }

    final idCitaLimpio = idCita.trim();
    if (idCitaLimpio.isEmpty) {
      throw const ErrorPagoCompletoCita(
        'Debes indicar la cita asociada al comprobante.',
        codigo: '22023',
      );
    }

    final rutaLimpia = validarRutaComprobante(rutaComprobante);

    try {
      final respuesta = await _invocarRpc(
        'registrar_comprobante_pago_completo',
        parametros: <String, dynamic>{
          'p_id_cita': idCitaLimpio,
          'p_ruta': rutaLimpia,
        },
      );

      if (respuesta is bool) {
        return respuesta;
      }
      if (respuesta is List &&
          respuesta.isNotEmpty &&
          respuesta.first is bool) {
        return respuesta.first as bool;
      }
      if (respuesta is Map) {
        final valor = respuesta['registrar_comprobante_pago_completo'];
        if (valor is bool) {
          return valor;
        }
      }

      throw const ErrorPagoCompletoCita(
        'El servidor devolvió una respuesta inesperada al registrar el comprobante.',
      );
    } on ErrorPagoCompletoCita {
      rethrow;
    } on PostgrestException catch (error) {
      throw ErrorPagoCompletoCita(explicarError(error), codigo: error.code);
    } catch (_) {
      throw const ErrorPagoCompletoCita(
        'No se pudo registrar el comprobante en el servidor. Puedes reintentar sin volver a subir el archivo.',
      );
    }
  }

  /// Genera una URL firmada temporal para mostrar imagenes privadas.
  /// Nunca utiliza `getPublicUrl()`.
  Future<String?> obtenerUrlTemporalPrivada({
    required String bucket,
    required String rutaObjeto,
  }) async {
    final limpia = rutaObjeto.trim();
    if (limpia.isEmpty) return null;
    try {
      if (generadorUrlTemporal != null) {
        return await generadorUrlTemporal!(bucket, limpia);
      }
      return await _cliente.storage
          .from(bucket)
          .createSignedUrl(limpia, segundosUrlTemporal);
    } catch (_) {
      return null;
    }
  }

  static String explicarError(Object error) {
    if (error is ErrorPagoCompletoCita) return error.mensaje;
    if (error is PostgrestException) {
      if (error.code == '42501') {
        return error.message.trim().isNotEmpty
            ? error.message.trim()
            : 'No tienes permisos para realizar esta operación de pago completo.';
      }
      if (error.code == '22023' || error.code == '23P01') {
        return error.message.trim().isNotEmpty
            ? error.message.trim()
            : 'No se puede completar esta acción en el estado actual de la cita.';
      }
      if (error.code == 'PGRST202' || error.code == '42883') {
        return 'El flujo de pago completo aún no está habilitado en el servidor.';
      }
      return TraductorErroresSupabase.traducirErrorBaseDatos(
        error,
        accionPorDefecto: 'No se pudo procesar el pago completo.',
      );
    }
    return 'No se pudo completar la operación de pago completo. Revisa tu conexión.';
  }
}
