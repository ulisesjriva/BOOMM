import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_enlace_autenticacion.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/nucleo/utilidades/traductor_errores_supabase.dart';

class ErrorSeguridadCuenta implements Exception {
  const ErrorSeguridadCuenta(this.mensaje, {this.codigo});

  final String mensaje;
  final String? codigo;

  @override
  String toString() => mensaje;
}

/// Estado de elegibilidad retornado por el servidor antes de eliminar una cuenta.
class ElegibilidadEliminacionCuenta {
  const ElegibilidadEliminacionCuenta({
    required this.puedeEliminar,
    this.citasActivas = 0,
    this.adelantosPendientes = 0,
    this.incidenciasAbiertas = 0,
    this.devolucionesPendientes = 0,
    this.tieneHistorialProtegido = false,
    this.motivoBloqueo,
  });

  final bool puedeEliminar;
  final int citasActivas;
  final int adelantosPendientes;
  final int incidenciasAbiertas;
  final int devolucionesPendientes;
  final bool tieneHistorialProtegido;
  final String? motivoBloqueo;

  factory ElegibilidadEliminacionCuenta.desdeMapa(Map<String, dynamic> mapa) {
    int entero(dynamic valor) {
      if (valor is int) return valor;
      if (valor is num) return valor.toInt();
      if (valor is String) return int.tryParse(valor) ?? 0;
      return 0;
    }

    return ElegibilidadEliminacionCuenta(
      puedeEliminar: mapa['puede_eliminar'] == true,
      citasActivas: entero(mapa['citas_activas']),
      adelantosPendientes: entero(mapa['adelantos_pendientes']),
      incidenciasAbiertas: entero(mapa['incidencias_abiertas']),
      devolucionesPendientes: entero(mapa['devoluciones_pendientes']),
      tieneHistorialProtegido: mapa['tiene_historial_protegido'] == true,
      motivoBloqueo: mapa['motivo_bloqueo']?.toString().trim(),
    );
  }
}

/// Resultado tras completar la baja segura de una cuenta.
class ResultadoEliminacionCuenta {
  const ResultadoEliminacionCuenta({
    required this.eliminada,
    required this.modoBaja,
    required this.mensaje,
  });

  final bool eliminada;
  final String modoBaja;
  final String mensaje;
}

/// Gestiona el cambio autenticado de contraseña y la eliminacion segura de
/// cuenta (verificacion de bloqueos + Edge Function `eliminar-cuenta`).
class ServicioSeguridadCuenta {
  const ServicioSeguridadCuenta({this.servicioSesion = const ServicioSesion()});

  final ServicioSesion servicioSesion;

  /// Determina si la cuenta actual inicio sesion unicamente con un proveedor
  /// externo (por ejemplo Google) sin identidad local de correo/contraseña.
  bool esCuentaSoloProveedorExterno() {
    if (!ConfiguracionSupabase.estaConfigurado) {
      return false;
    }
    try {
      final usuario = Supabase.instance.client.auth.currentUser;
      if (usuario == null) return false;
      final identidades = usuario.identities;
      if (identidades != null && identidades.isNotEmpty) {
        final tieneCorreoClave = identidades.any(
          (i) => i.provider.trim().toLowerCase() == 'email',
        );
        return !tieneCorreoClave;
      }
      final proveedor = usuario.appMetadata['provider']
          ?.toString()
          .toLowerCase();
      return proveedor != null && proveedor.isNotEmpty && proveedor != 'email';
    } catch (_) {
      return false;
    }
  }

  /// Valida la nueva contraseña usando exactamente las mismas reglas de PsicoBloom.
  static String? validarNuevaClave(String? clave) =>
      ServicioEnlaceAutenticacion.validarClave(clave);

  /// Verifica la contraseña actual en un cliente temporal aislado (sin alterar
  /// la sesion principal) y actualiza la contraseña en Supabase Auth.
  Future<void> cambiarContrasena({
    required String claveActual,
    required String nuevaClave,
  }) async {
    final errorNueva = validarNuevaClave(nuevaClave);
    if (errorNueva != null) {
      throw ErrorSeguridadCuenta(errorNueva);
    }

    final soloExterno = esCuentaSoloProveedorExterno();
    if (!soloExterno) {
      if (claveActual.isEmpty) {
        throw const ErrorSeguridadCuenta('Ingresa tu contraseña actual.');
      }
      if (claveActual == nuevaClave) {
        throw const ErrorSeguridadCuenta(
          'La nueva contraseña debe ser diferente a la actual.',
        );
      }
    }

    if (!ConfiguracionSupabase.estaConfigurado) {
      throw const ErrorSeguridadCuenta(
        'El servicio de seguridad no está disponible en este momento.',
      );
    }

    final cliente = Supabase.instance.client;
    final usuario = cliente.auth.currentUser;
    final correo = usuario?.email?.trim() ?? '';
    if (usuario == null || correo.isEmpty) {
      throw const ErrorSeguridadCuenta(
        'Tu sesión expiró. Vuelve a iniciar sesión para cambiar tu contraseña.',
      );
    }

    if (!soloExterno) {
      await _verificarClaveActualAislada(
        correo: correo,
        claveActual: claveActual,
        idEsperado: usuario.id,
      );
    }

    try {
      final respuesta = await cliente.auth.updateUser(
        UserAttributes(password: nuevaClave),
      );
      if (respuesta.user?.id != usuario.id) {
        throw const ErrorSeguridadCuenta(
          'No se pudo confirmar la actualización de tu contraseña.',
        );
      }
    } on ErrorSeguridadCuenta {
      rethrow;
    } catch (error) {
      throw ErrorSeguridadCuenta(
        TraductorErroresSupabase.traducirErrorAutenticacion(
          error,
          accionPorDefecto: 'No pudimos actualizar tu contraseña en este momento. Inténtalo nuevamente.',
        ),
      );
    }
  }

  Future<void> _verificarClaveActualAislada({
    required String correo,
    required String claveActual,
    required String idEsperado,
  }) async {
    final clienteTemporal = SupabaseClient(
      ConfiguracionSupabase.url,
      ConfiguracionSupabase.claveAnon,
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    try {
      final respuesta = await clienteTemporal.auth.signInWithPassword(
        email: correo,
        password: claveActual,
      );
      if (respuesta.user?.id != idEsperado) {
        throw const ErrorSeguridadCuenta(
          'La contraseña actual no es correcta.',
        );
      }
    } on AuthException {
      throw const ErrorSeguridadCuenta(
        'La contraseña actual ingresada es incorrecta.',
      );
    } finally {
      try {
        await clienteTemporal.auth.signOut(scope: SignOutScope.local);
      } catch (_) {}
      await clienteTemporal.dispose();
    }
  }

  /// Consulta en Supabase si el usuario tiene citas activas, adelantos en curso
  /// o devoluciones pendientes que impidan eliminar su cuenta.
  Future<ElegibilidadEliminacionCuenta>
  verificarElegibilidadEliminacion() async {
    if (!ConfiguracionSupabase.estaConfigurado) {
      throw const ErrorSeguridadCuenta(
        'No hay conexión configurada con el servidor para verificar tu cuenta.',
      );
    }
    try {
      final respuesta = await Supabase.instance.client.rpc(
        'verificar_elegibilidad_eliminacion_cuenta',
      );
      if (respuesta is Map) {
        return ElegibilidadEliminacionCuenta.desdeMapa(
          Map<String, dynamic>.from(respuesta),
        );
      }
      throw const ErrorSeguridadCuenta(
        'No se recibió una respuesta válida al verificar tu cuenta.',
      );
    } on ErrorSeguridadCuenta {
      rethrow;
    } on PostgrestException catch (error) {
      throw ErrorSeguridadCuenta(
        TraductorErroresSupabase.traducirErrorBaseDatos(
          error,
          accionPorDefecto: 'No se pudo comprobar el estado de tus citas y adelantos antes de eliminar tu cuenta.',
        ),
      );
    } catch (_) {
      throw const ErrorSeguridadCuenta(
        'No se pudo comprobar tu cuenta en este momento. Revisa tu conexión.',
      );
    }
  }

  /// Ejecuta la baja segura via Edge Function `eliminar-cuenta` y cierra sesion.
  Future<ResultadoEliminacionCuenta> eliminarCuenta({
    String? claveConfirmacion,
    String? motivo,
  }) async {
    if (!ConfiguracionSupabase.estaConfigurado) {
      throw const ErrorSeguridadCuenta(
        'El servicio de eliminación de cuenta no está disponible en este momento.',
      );
    }

    final cliente = Supabase.instance.client;
    final usuario = cliente.auth.currentUser;
    final correo = usuario?.email?.trim() ?? '';
    if (usuario == null) {
      throw const ErrorSeguridadCuenta(
        'Debes mantener una sesión activa para eliminar tu cuenta.',
      );
    }

    if (!esCuentaSoloProveedorExterno()) {
      final claveLimpia = claveConfirmacion ?? '';
      if (claveLimpia.isEmpty) {
        throw const ErrorSeguridadCuenta(
          'Ingresa tu contraseña actual para confirmar la eliminación.',
        );
      }
      if (correo.isNotEmpty) {
        await _verificarClaveActualAislada(
          correo: correo,
          claveActual: claveLimpia,
          idEsperado: usuario.id,
        );
      }
    }

    try {
      final respuesta = await cliente.functions.invoke(
        'eliminar-cuenta',
        body: <String, dynamic>{
          if (motivo != null && motivo.trim().isNotEmpty)
            'motivo': motivo.trim(),
        },
      );

      final datos = respuesta.data is Map
          ? Map<String, dynamic>.from(respuesta.data as Map)
          : const <String, dynamic>{};

      if (respuesta.status >= 400 || datos['eliminada'] != true) {
        final mensajeServidor = datos['mensaje']?.toString().trim();
        throw ErrorSeguridadCuenta(
          (mensajeServidor != null && mensajeServidor.isNotEmpty)
              ? mensajeServidor
              : 'No se pudo eliminar tu cuenta en este momento.',
          codigo: datos['codigo']?.toString(),
        );
      }

      await servicioSesion.cerrarSesion();

      return ResultadoEliminacionCuenta(
        eliminada: true,
        modoBaja: datos['modoBaja']?.toString() ?? 'eliminacion_total',
        mensaje:
            datos['mensaje']?.toString() ??
            'Tu cuenta fue eliminada correctamente.',
      );
    } on ErrorSeguridadCuenta {
      rethrow;
    } on FunctionException catch (error) {
      final detalle = error.details;
      if (detalle is Map && detalle['mensaje'] is String) {
        throw ErrorSeguridadCuenta(
          (detalle['mensaje'] as String).trim(),
          codigo: detalle['codigo']?.toString(),
        );
      }
      throw const ErrorSeguridadCuenta(
        'No se pudo completar la eliminación de tu cuenta. Comprueba que no tengas citas o adelantos pendientes.',
      );
    } catch (_) {
      throw const ErrorSeguridadCuenta(
        'No se pudo conectar con el servidor para eliminar tu cuenta.',
      );
    }
  }
}
