import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_enlace_autenticacion.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_recuperacion_clave.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/utilidades/traductor_errores_supabase.dart';

class ErrorSeguridadCuenta implements Exception {
  const ErrorSeguridadCuenta(this.mensaje, {this.codigo});

  static const String codigoReautenticacionRequerida =
      'reauthentication_needed';
  static const String codigoCodigoInvalido = 'reauthentication_not_valid';
  static const String codigoLimiteSemanalAlcanzado = 'limite_semanal_alcanzado';
  static const String codigoClaveActualIncorrecta = 'clave_actual_incorrecta';
  static const String codigoMismaClave = 'same_password';
  static const String codigoRateLimit = 'rate_limit';

  final String mensaje;
  final String? codigo;

  bool get requiereReautenticacion => codigo == codigoReautenticacionRequerida;

  bool get esLimiteSemanal => codigo == codigoLimiteSemanalAlcanzado;

  @override
  String toString() => mensaje;
}

/// Estado actual de seguridad y cuota semanal (maximo 2 cambios cada 7 dias)
/// para el cambio de contraseña de la persona autenticada.
class EstadoCambioClave {
  const EstadoCambioClave({
    this.puedeCambiar = true,
    this.cambiosUltimaSemana = 0,
    this.limiteSemanal = 2,
    this.cambiosRestantes = 2,
    this.ultimoCambioEn,
    this.proximoDisponibleEn,
    this.tieneClaveLocal = true,
    this.usaGoogle = false,
    this.proveedores = const <String>[],
    this.controlServidorActivo = false,
  });

  final bool puedeCambiar;
  final int cambiosUltimaSemana;
  final int limiteSemanal;
  final int cambiosRestantes;
  final DateTime? ultimoCambioEn;
  final DateTime? proximoDisponibleEn;
  final bool tieneClaveLocal;
  final bool usaGoogle;
  final List<String> proveedores;
  final bool controlServidorActivo;

  /// Cuenta creada unicamente con Google OAuth que aun no tiene clave local.
  bool get esSoloGoogle => usaGoogle && !tieneClaveLocal;

  /// Cuenta que puede acceder tanto con Google como con correo y contraseña.
  bool get esHibridaGoogleYClave => usaGoogle && tieneClaveLocal;

  factory EstadoCambioClave.desdeMapa(
    Map<String, dynamic> mapa, {
    bool controlServidorActivo = true,
  }) {
    int entero(dynamic valor, int respaldo) {
      if (valor is int) return valor;
      if (valor is num) return valor.toInt();
      if (valor is String) return int.tryParse(valor) ?? respaldo;
      return respaldo;
    }

    DateTime? fecha(dynamic valor) {
      if (valor is String && valor.trim().isNotEmpty) {
        return DateTime.tryParse(valor.trim())?.toLocal();
      }
      return null;
    }

    final limite = entero(mapa['limite_semanal'], 2);
    final usados = entero(mapa['cambios_ultima_semana'], 0);
    final restantes = entero(
      mapa['cambios_restantes'],
      (limite - usados).clamp(0, limite),
    );
    final listaProveedores = mapa['proveedores'] is List
        ? (mapa['proveedores'] as List)
              .map((item) => item.toString().trim().toLowerCase())
              .where((item) => item.isNotEmpty)
              .toList(growable: false)
        : const <String>[];

    return EstadoCambioClave(
      puedeCambiar: mapa['puede_cambiar'] != false,
      cambiosUltimaSemana: usados,
      limiteSemanal: limite,
      cambiosRestantes: restantes,
      ultimoCambioEn: fecha(mapa['ultimo_cambio_en']),
      proximoDisponibleEn: fecha(mapa['proximo_disponible_en']),
      tieneClaveLocal: mapa['tiene_clave_local'] == true,
      usaGoogle: mapa['usa_google'] == true,
      proveedores: listaProveedores,
      controlServidorActivo: controlServidorActivo,
    );
  }
}

/// Resultado tras completar un cambio o creacion de contraseña.
class ResultadoCambioClave {
  const ResultadoCambioClave({
    required this.estadoActualizado,
    required this.fueCreacionInicial,
    required this.cerroOtrasSesiones,
    required this.mensaje,
  });

  final EstadoCambioClave estadoActualizado;
  final bool fueCreacionInicial;
  final bool cerroOtrasSesiones;
  final String mensaje;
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

/// Gestiona el cambio autenticado de contraseña (cuota semanal de 2 cambios en
/// 7 dias, soporte completo para Google OAuth y reautenticacion OTP `nonce`) y
/// la eliminacion segura de cuenta (verificacion de bloqueos + Edge Function).
class ServicioSeguridadCuenta {
  const ServicioSeguridadCuenta({
    this.servicioSesion = const ServicioSesion(),
    this.servicioRecuperacion = const ServicioRecuperacionClave(),
  });

  final ServicioSesion servicioSesion;
  final ServicioRecuperacionClave servicioRecuperacion;

  /// Correo autenticado actual (util para avisos claros en la pantalla).
  String obtenerCorreoUsuarioActual() {
    if (!ConfiguracionSupabase.estaConfigurado) {
      return '';
    }
    try {
      return Supabase.instance.client.auth.currentUser?.email?.trim() ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Determina de forma sincronica si la cuenta actual parece ser solo de un
  /// proveedor externo (por ejemplo Google) sin identidad local de correo/clave.
  /// Para decisiones criticas se complementa con [consultarEstadoCambioClave].
  bool esCuentaSoloProveedorExterno() {
    if (!ConfiguracionSupabase.estaConfigurado) {
      return false;
    }
    try {
      final usuario = Supabase.instance.client.auth.currentUser;
      if (usuario == null) return false;
      final estadoLocal = _inferirEstadoDesdeUsuarioLocal(usuario);
      return estadoLocal.esSoloGoogle;
    } catch (_) {
      return false;
    }
  }

  EstadoCambioClave _inferirEstadoDesdeUsuarioLocal(User usuario) {
    final proveedores = <String>{};
    final identidades = usuario.identities;
    if (identidades != null) {
      for (final identidad in identidades) {
        final nombre = identidad.provider.trim().toLowerCase();
        if (nombre.isNotEmpty) proveedores.add(nombre);
      }
    }
    final metaProveedores = usuario.appMetadata['providers'];
    if (metaProveedores is List) {
      for (final item in metaProveedores) {
        final nombre = item.toString().trim().toLowerCase();
        if (nombre.isNotEmpty) proveedores.add(nombre);
      }
    }
    final proveedorPrincipal = usuario.appMetadata['provider']
        ?.toString()
        .trim()
        .toLowerCase();
    if (proveedorPrincipal != null && proveedorPrincipal.isNotEmpty) {
      proveedores.add(proveedorPrincipal);
    }

    final usaGoogle = proveedores.contains('google');
    final tieneCorreo = proveedores.contains('email');
    return EstadoCambioClave(
      tieneClaveLocal: tieneCorreo || !usaGoogle,
      usaGoogle: usaGoogle,
      proveedores: proveedores.toList(growable: false)..sort(),
      controlServidorActivo: false,
    );
  }

  /// Valida la nueva contraseña usando exactamente las mismas reglas de PsicoBloom.
  static String? validarNuevaClave(String? clave) =>
      ServicioEnlaceAutenticacion.validarClave(clave);

  /// Consulta en Supabase el estado de cuota semanal (maximo 2 cambios cada
  /// 7 dias) y si la cuenta posee contraseña local o es solo Google OAuth.
  Future<EstadoCambioClave> consultarEstadoCambioClave() async {
    if (!ConfiguracionSupabase.estaConfigurado) {
      return const EstadoCambioClave(controlServidorActivo: false);
    }

    final cliente = Supabase.instance.client;
    User? usuario = cliente.auth.currentUser;
    try {
      final respuestaUsuario = await cliente.auth.getUser();
      if (respuestaUsuario.user != null) {
        usuario = respuestaUsuario.user;
      }
    } catch (_) {
      // Conserva el usuario actual si el refresco falla transitoriamente.
    }

    if (usuario == null) {
      throw const ErrorSeguridadCuenta(
        'Tu sesión expiró. Vuelve a iniciar sesión para gestionar tu contraseña.',
      );
    }

    try {
      final respuesta = await cliente.rpc('consultar_estado_cambio_clave');
      if (respuesta is Map) {
        return EstadoCambioClave.desdeMapa(
          Map<String, dynamic>.from(respuesta),
          controlServidorActivo: true,
        );
      }
    } on PostgrestException catch (error) {
      if (_esRpcNoDesplegada(error)) {
        debugPrint(
          '[PsicoBloom][Seguridad] RPC consultar_estado_cambio_clave aun no ejecutada en Supabase; usando deteccion local.',
        );
        return _inferirEstadoDesdeUsuarioLocal(usuario);
      }
      throw ErrorSeguridadCuenta(
        TraductorErroresSupabase.traducirErrorBaseDatos(
          error,
          accionPorDefecto:
              'No se pudo consultar el estado de seguridad de tu cuenta.',
        ),
      );
    } catch (_) {
      return _inferirEstadoDesdeUsuarioLocal(usuario);
    }

    return _inferirEstadoDesdeUsuarioLocal(usuario);
  }

  /// Solicita a Supabase Auth el envio de un codigo de verificacion (nonce OTP)
  /// al correo del usuario para completar un cambio de contraseña protegido.
  Future<void> solicitarCodigoReautenticacion() async {
    if (!ConfiguracionSupabase.estaConfigurado) {
      throw const ErrorSeguridadCuenta(
        'El servicio de seguridad no está disponible en este momento.',
      );
    }
    try {
      await Supabase.instance.client.auth.reauthenticate();
    } on AuthException catch (error) {
      final codigo = (error.code ?? '').trim().toLowerCase();
      final estado = (error.statusCode ?? '').trim();
      final mensaje = error.message.toLowerCase();
      if (estado == '429' ||
          codigo.contains('rate_limit') ||
          mensaje.contains('rate limit') ||
          mensaje.contains('for security purposes')) {
        throw const ErrorSeguridadCuenta(
          'Ya enviamos un código hace un momento. Espera 60 segundos antes de solicitar otro.',
          codigo: ErrorSeguridadCuenta.codigoRateLimit,
        );
      }
      throw ErrorSeguridadCuenta(
        TraductorErroresSupabase.traducirErrorAutenticacion(
          error,
          accionPorDefecto: 'No pudimos enviar el código de verificación a tu correo. Inténtalo nuevamente.',
        ),
        codigo: error.code,
      );
    } catch (error) {
      throw ErrorSeguridadCuenta(
        TraductorErroresSupabase.traducirErrorAutenticacion(
          error,
          accionPorDefecto: 'No pudimos enviar el código de verificación a tu correo. Inténtalo nuevamente.',
        ),
      );
    }
  }

  /// Envia el enlace oficial de "Olvide mi contraseña" para emergencias de
  /// seguridad (nunca bloqueado por la cuota semanal, segun NIST SP 800-63B).
  Future<void> enviarEnlaceEmergenciaRecuperacion() async {
    final correo = obtenerCorreoUsuarioActual();
    if (correo.isEmpty) {
      throw const ErrorSeguridadCuenta(
        'No encontramos un correo asociado a tu sesión actual.',
      );
    }
    try {
      await servicioRecuperacion.solicitarEnlace(correo);
    } catch (error) {
      throw ErrorSeguridadCuenta(
        ServicioRecuperacionClave.explicarError(error),
      );
    }
  }

  /// Cambia o crea la contraseña de la cuenta autenticada respetando:
  /// - Cuota de servidor de 2 cambios voluntarios cada 7 dias.
  /// - Verificacion de contraseña actual (refrescando el token principal para
  ///   evitar fallos por sesiones antiguas > 24 h sin dejar sesiones huerfanas).
  /// - Reautenticacion OTP (`nonce`) cuando Supabase Auth lo exige o en cuentas
  ///   solo Google.
  /// - Cierre opcional de sesiones en otros dispositivos (OWASP ASVS V3.3.3).
  Future<ResultadoCambioClave> cambiarContrasena({
    required String claveActual,
    required String nuevaClave,
    String? codigoReautenticacion,
    bool cerrarOtrasSesiones = true,
    EstadoCambioClave? estadoPrevio,
  }) async {
    final errorNueva = validarNuevaClave(nuevaClave);
    if (errorNueva != null) {
      throw ErrorSeguridadCuenta(errorNueva);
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

    final estado = estadoPrevio ?? await consultarEstadoCambioClave();
    if (!estado.puedeCambiar) {
      throw ErrorSeguridadCuenta(
        _construirMensajeLimiteSemanal(estado),
        codigo: ErrorSeguridadCuenta.codigoLimiteSemanalAlcanzado,
      );
    }

    final esSoloGoogle = estado.esSoloGoogle;
    final codigoLimpio = codigoReautenticacion?.trim();
    final tieneCodigo = codigoLimpio != null && codigoLimpio.isNotEmpty;

    if (!esSoloGoogle) {
      if (claveActual.isEmpty) {
        throw ErrorSeguridadCuenta(
          TraduccionesPsicobloom.tr(
            'Ingresa tu contraseña actual.',
            'Enter your current password.',
          ),
        );
      }
      if (claveActual == nuevaClave) {
        throw ErrorSeguridadCuenta(
          TraduccionesPsicobloom.tr(
            'La nueva contraseña debe ser diferente a la actual.',
            'The new password must be different from the current one.',
          ),
          codigo: ErrorSeguridadCuenta.codigoMismaClave,
        );
      }

      // Cuando aun no se ingresa un codigo OTP, validamos la clave actual
      // refrescando la sesion principal con signInWithPassword:
      // - Si la clave actual falla, la sesion vigente permanece intacta.
      // - Si acierta, el JWT queda recien emitido (< 24 h) y satisface la
      //   politica de sesion reciente de Supabase Auth sin sesiones huerfanas.
      if (!tieneCodigo) {
        await _verificarClaveActualEnSesionPrincipal(
          cliente: cliente,
          correo: correo,
          claveActual: claveActual,
          idEsperado: usuario.id,
        );
      }
    }

    try {
      final respuesta = await cliente.auth.updateUser(
        UserAttributes(
          password: nuevaClave,
          nonce: tieneCodigo ? codigoLimpio : null,
        ),
      );
      if (respuesta.user?.id != usuario.id) {
        throw const ErrorSeguridadCuenta(
          'No se pudo confirmar la actualización de tu contraseña.',
        );
      }
    } on ErrorSeguridadCuenta {
      rethrow;
    } on AuthException catch (error) {
      debugPrint(
        '[PsicoBloom][Seguridad] AuthException en updateUser '
        '(code=${error.code}, status=${error.statusCode})',
      );
      throw _traducirErrorUpdateUser(error);
    } catch (error) {
      throw ErrorSeguridadCuenta(
        TraductorErroresSupabase.traducirErrorAutenticacion(
          error,
          accionPorDefecto: 'No pudimos actualizar tu contraseña en este momento. Inténtalo nuevamente.',
        ),
      );
    }

    // Opcional y recomendado por OWASP ASVS V3.3.3: revocar sesiones de otros
    // dispositivos manteniendo activa la sesion actual.
    var otrasSesionesCerradas = false;
    if (cerrarOtrasSesiones) {
      try {
        await cliente.auth.signOut(scope: SignOutScope.others);
        otrasSesionesCerradas = true;
      } catch (_) {
        // No revertimos el cambio exitoso si el cierre de otras sesiones falla.
      }
    }

    final estadoActualizado = await _registrarCambioEnServidor(
      cliente: cliente,
      esSoloGoogle: esSoloGoogle,
      cerroOtrasSesiones: otrasSesionesCerradas,
      estadoRespaldo: estado,
    );

    final mensajeExito = esSoloGoogle
        ? TraduccionesPsicobloom.tr(
            'Contraseña de acceso configurada correctamente. Ahora puedes ingresar con Google o con tu correo.',
            'Password created successfully. You can now sign in with Google or your email.',
          )
        : (otrasSesionesCerradas
              ? TraduccionesPsicobloom.tr(
                  'Contraseña actualizada correctamente y se cerraron las sesiones en otros dispositivos.',
                  'Password updated successfully and sessions on other devices were signed out.',
                )
              : TraduccionesPsicobloom.tr(
                  'Contraseña actualizada correctamente.',
                  'Password updated successfully.',
                ));

    return ResultadoCambioClave(
      estadoActualizado: estadoActualizado,
      fueCreacionInicial: esSoloGoogle,
      cerroOtrasSesiones: otrasSesionesCerradas,
      mensaje: mensajeExito,
    );
  }

  Future<EstadoCambioClave> _registrarCambioEnServidor({
    required SupabaseClient cliente,
    required bool esSoloGoogle,
    required bool cerroOtrasSesiones,
    required EstadoCambioClave estadoRespaldo,
  }) async {
    try {
      final respuesta = await cliente.rpc(
        'registrar_cambio_clave_exitoso',
        params: <String, dynamic>{
          'p_tipo_operacion': esSoloGoogle
              ? 'creacion_clave_oauth'
              : 'cambio_clave',
          'p_cerro_otras_sesiones': cerroOtrasSesiones,
        },
      );
      if (respuesta is Map) {
        return EstadoCambioClave.desdeMapa(
          Map<String, dynamic>.from(respuesta),
          controlServidorActivo: true,
        );
      }
    } on PostgrestException catch (error) {
      if (!_esRpcNoDesplegada(error)) {
        debugPrint(
          '[PsicoBloom][Seguridad] No se pudo auditar cambio de clave (${error.code}).',
        );
      }
    } catch (_) {}

    final nuevosUsados = estadoRespaldo.cambiosUltimaSemana + 1;
    final limite = estadoRespaldo.limiteSemanal;
    return EstadoCambioClave(
      puedeCambiar: nuevosUsados < limite,
      cambiosUltimaSemana: nuevosUsados,
      limiteSemanal: limite,
      cambiosRestantes: (limite - nuevosUsados).clamp(0, limite),
      ultimoCambioEn: DateTime.now(),
      tieneClaveLocal: true,
      usaGoogle: estadoRespaldo.usaGoogle,
      proveedores: estadoRespaldo.proveedores,
      controlServidorActivo: estadoRespaldo.controlServidorActivo,
    );
  }

  ErrorSeguridadCuenta _traducirErrorUpdateUser(AuthException error) {
    final codigo = (error.code ?? '').trim().toLowerCase();
    final estado = (error.statusCode ?? '').trim();
    final mensaje = error.message.toLowerCase();

    if (codigo == 'reauthentication_needed' ||
        mensaje.contains('password update requires reauthentication') ||
        mensaje.contains('reauthentication needed')) {
      return ErrorSeguridadCuenta(
        TraduccionesPsicobloom.tr(
          'Por tu seguridad, confirma tu identidad con el código de 6 dígitos que enviaremos a tu correo.',
          'For your security, verify your identity with the 6-digit code sent to your email.',
        ),
        codigo: ErrorSeguridadCuenta.codigoReautenticacionRequerida,
      );
    }

    if (codigo == 'reauthentication_not_valid' ||
        mensaje.contains('invalid nonce') ||
        mensaje.contains('reauthentication nonce')) {
      return ErrorSeguridadCuenta(
        TraduccionesPsicobloom.tr(
          'El código de verificación no es válido o expiró. Solicita uno nuevo e inténtalo otra vez.',
          'The verification code is invalid or expired. Request a new one and try again.',
        ),
        codigo: ErrorSeguridadCuenta.codigoCodigoInvalido,
      );
    }

    if (codigo == 'same_password' ||
        mensaje.contains('same password') ||
        mensaje.contains('different from the old password')) {
      return ErrorSeguridadCuenta(
        TraduccionesPsicobloom.tr(
          'Elige una contraseña diferente de la actual.',
          'Choose a password different from your current one.',
        ),
        codigo: ErrorSeguridadCuenta.codigoMismaClave,
      );
    }

    if (estado == '429' ||
        codigo.contains('rate_limit') ||
        mensaje.contains('rate limit') ||
        mensaje.contains('too many requests')) {
      return ErrorSeguridadCuenta(
        TraduccionesPsicobloom.tr(
          'Has realizado varios intentos. Espera un momento antes de volver a intentarlo.',
          'Too many attempts. Please wait a moment before trying again.',
        ),
        codigo: ErrorSeguridadCuenta.codigoRateLimit,
      );
    }

    return ErrorSeguridadCuenta(
      TraductorErroresSupabase.traducirErrorAutenticacion(
        error,
        accionPorDefecto: 'No pudimos actualizar tu contraseña en este momento. Inténtalo nuevamente.',
      ),
      codigo: error.code,
    );
  }

  Future<void> _verificarClaveActualEnSesionPrincipal({
    required SupabaseClient cliente,
    required String correo,
    required String claveActual,
    required String idEsperado,
  }) async {
    try {
      final respuesta = await cliente.auth.signInWithPassword(
        email: correo,
        password: claveActual,
      );
      if (respuesta.user?.id != idEsperado) {
        throw const ErrorSeguridadCuenta(
          'La contraseña actual ingresada es incorrecta.',
          codigo: ErrorSeguridadCuenta.codigoClaveActualIncorrecta,
        );
      }
    } on ErrorSeguridadCuenta {
      rethrow;
    } on AuthException catch (error) {
      final codigo = (error.code ?? '').trim().toLowerCase();
      final estado = (error.statusCode ?? '').trim();
      final mensaje = error.message.toLowerCase();
      if (codigo == 'invalid_credentials' ||
          mensaje.contains('invalid login credentials') ||
          mensaje.contains('invalid credentials')) {
        throw ErrorSeguridadCuenta(
          TraduccionesPsicobloom.tr(
            'La contraseña actual ingresada es incorrecta.',
            'The current password you entered is incorrect.',
          ),
          codigo: ErrorSeguridadCuenta.codigoClaveActualIncorrecta,
        );
      }
      if (estado == '429' ||
          codigo.contains('rate_limit') ||
          mensaje.contains('rate limit') ||
          mensaje.contains('too many requests')) {
        throw const ErrorSeguridadCuenta(
          'Demasiados intentos seguidos. Espera unos minutos antes de volver a intentarlo.',
          codigo: ErrorSeguridadCuenta.codigoRateLimit,
        );
      }
      throw ErrorSeguridadCuenta(
        TraductorErroresSupabase.traducirErrorAutenticacion(
          error,
          accionPorDefecto: 'No pudimos verificar tu contraseña actual. Inténtalo nuevamente.',
        ),
        codigo: error.code,
      );
    } catch (error) {
      throw ErrorSeguridadCuenta(
        TraductorErroresSupabase.traducirErrorAutenticacion(
          error,
          accionPorDefecto:
              'No pudimos verificar tu contraseña actual. Revisa tu conexión.',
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
          'La contraseña actual ingresada es incorrecta.',
          codigo: ErrorSeguridadCuenta.codigoClaveActualIncorrecta,
        );
      }
    } on ErrorSeguridadCuenta {
      rethrow;
    } on AuthException catch (error) {
      final codigo = (error.code ?? '').trim().toLowerCase();
      final mensaje = error.message.toLowerCase();
      if (codigo == 'invalid_credentials' ||
          mensaje.contains('invalid login credentials') ||
          mensaje.contains('invalid credentials')) {
        throw ErrorSeguridadCuenta(
          TraduccionesPsicobloom.tr(
            'La contraseña actual ingresada es incorrecta.',
            'The current password you entered is incorrect.',
          ),
          codigo: ErrorSeguridadCuenta.codigoClaveActualIncorrecta,
        );
      }
      throw ErrorSeguridadCuenta(
        TraductorErroresSupabase.traducirErrorAutenticacion(
          error,
          accionPorDefecto: 'No pudimos verificar tu contraseña actual. Inténtalo nuevamente.',
        ),
        codigo: error.code,
      );
    } finally {
      try {
        await clienteTemporal.auth.signOut(scope: SignOutScope.local);
      } catch (_) {}
      await clienteTemporal.dispose();
    }
  }

  static bool _esRpcNoDesplegada(PostgrestException error) {
    final codigo = (error.code ?? '').trim().toUpperCase();
    final mensaje = error.message.toLowerCase();
    return codigo == 'PGRST202' ||
        codigo == '42883' ||
        mensaje.contains('could not find the function') ||
        mensaje.contains('does not exist');
  }

  static String _construirMensajeLimiteSemanal(EstadoCambioClave estado) {
    final proximo = estado.proximoDisponibleEn;
    if (proximo != null) {
      final dia = proximo.day.toString().padLeft(2, '0');
      final mes = proximo.month.toString().padLeft(2, '0');
      final hora = proximo.hour.toString().padLeft(2, '0');
      final min = proximo.minute.toString().padLeft(2, '0');
      return 'Alcanzaste el límite de ${estado.limiteSemanal} cambios voluntarios de contraseña en 7 días. Podrás cambiarla nuevamente a partir del $dia/$mes/${proximo.year} a las $hora:$min. Si sospechas acceso no autorizado, usa "Olvidé mi contraseña" para restablecerla de inmediato.';
    }
    return 'Alcanzaste el límite de ${estado.limiteSemanal} cambios voluntarios de contraseña en 7 días. Si sospechas acceso no autorizado, usa "Olvidé mi contraseña" para restablecerla de inmediato.';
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
