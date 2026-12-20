import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';

/// Traduce excepciones técnicas de autenticación, base de datos, almacenamiento
/// y red en mensajes claros y naturales en español para las personas usuarias.
/// Nunca expone nombres internos de tablas, funciones SQL, códigos HTTP ni
/// mensajes crudos en inglés.
class TraductorErroresSupabase {
  const TraductorErroresSupabase._();

  static final RegExp _patronCorreo = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final RegExp _patronMinuscula = RegExp(r'[a-z]');
  static final RegExp _patronMayuscula = RegExp(r'[A-Z]');
  static final RegExp _patronNumero = RegExp(r'[0-9]');
  static final RegExp _patronSimbolo = RegExp(r'[!-/:-@\[-`{-~]');

  static String _t(String es, String en) => TraduccionesPsicobloom.tr(es, en);

  /// Valida el formato de un correo electrónico en formularios.
  static String? validarCorreo(String? valor) {
    final correo = valor?.trim() ?? '';
    if (correo.isEmpty) {
      return _t(
        'Ingresa tu correo electrónico para continuar.',
        'Enter your email address to continue.',
      );
    }
    if (!_patronCorreo.hasMatch(correo)) {
      return _t(
        'Revisa tu correo electrónico. Parece que tiene un formato incorrecto.',
        'Check your email address. It appears to have an invalid format.',
      );
    }
    return null;
  }

  /// Verifica si una contraseña cumple la política real del proyecto:
  /// mínimo 11 caracteres, mayúscula, minúscula, número y símbolo.
  static bool cumpleRequisitosClave(String clave) {
    if (clave.length < 11) return false;
    return _patronMinuscula.hasMatch(clave) &&
        _patronMayuscula.hasMatch(clave) &&
        _patronNumero.hasMatch(clave) &&
        _patronSimbolo.hasMatch(clave);
  }

  /// Valida la contraseña en el formulario de registro.
  static String? validarClaveRegistro(String? valor) {
    if (valor == null || valor.isEmpty) {
      return _t(
        'Ingresa una contraseña para continuar.',
        'Enter a password to continue.',
      );
    }
    if (valor.length < 11) {
      return _t(
        'La contraseña debe contener al menos 11 caracteres',
        'Password must be at least 11 characters long',
      );
    }
    if (!cumpleRequisitosClave(valor)) {
      return _t(
        'Tu contraseña aún no cumple los requisitos: incluye mayúscula, minúscula, número y símbolo.',
        'Your password does not meet the requirements yet: include uppercase, lowercase, number, and symbol.',
      );
    }
    return null;
  }

  /// Valida que la confirmación coincida exactamente con la contraseña ingresada.
  static String? validarConfirmacionClave(
    String? confirmacion,
    String claveOriginal,
  ) {
    if (confirmacion == null || confirmacion.isEmpty) {
      return _t(
        'Confirma tu contraseña para continuar.',
        'Confirm your password to continue.',
      );
    }
    if (confirmacion != claveOriginal) {
      return _t(
        'Las contraseñas no coinciden. Revísalas e inténtalo nuevamente.',
        'Passwords do not match. Please review and try again.',
      );
    }
    return null;
  }

  /// Determina si una excepción corresponde a un fallo de red o falta de Internet.
  static bool esErrorDeConexion(Object error) {
    if (error is SocketException ||
        error is TimeoutException ||
        error is AuthRetryableFetchException) {
      return true;
    }
    final texto = error.toString().toLowerCase();
    return texto.contains('socketexception') ||
        texto.contains('failed host lookup') ||
        texto.contains('network is unreachable') ||
        texto.contains('connection refused') ||
        texto.contains('connection timed out') ||
        texto.contains('software caused connection abort') ||
        texto.contains('clientexception') ||
        texto.contains('xmlhttprequest error');
  }

  /// Traduce errores de autenticación (`AuthException`, `PostgrestException`, red)
  /// a un mensaje comprensible para la persona usuaria.
  static String traducirErrorAutenticacion(
    Object error, {
    String accionPorDefecto = 'No pudimos completar tu solicitud en este momento. Inténtalo nuevamente en unos minutos.',
  }) {
    if (esErrorDeConexion(error)) {
      return _t(
        'No pudimos conectarnos. Revisa tu conexión a Internet e inténtalo nuevamente.',
        'Could not connect. Check your Internet connection and try again.',
      );
    }

    if (error is AuthWeakPasswordException) {
      return _t(
        'Tu contraseña aún no cumple los requisitos. Usa al menos 11 caracteres e incluye mayúsculas, minúsculas, números y un símbolo.',
        'Your password does not meet the requirements yet. Use at least 11 characters with uppercase, lowercase, numbers, and a symbol.',
      );
    }

    if (error is AuthException) {
      final codigo = (error.code ?? '').trim().toLowerCase();
      final estado = (error.statusCode ?? '').trim();
      final mensaje = error.message.toLowerCase();

      if (estado == '429' ||
          codigo.contains('rate_limit') ||
          codigo.contains('over_email_send_rate_limit') ||
          codigo.contains('over_request_rate_limit') ||
          mensaje.contains('rate limit') ||
          mensaje.contains('too many requests') ||
          mensaje.contains('for security purposes, you can only request')) {
        return _t(
          'Has realizado varios intentos. Espera un momento antes de volver a intentarlo.',
          'Too many attempts. Please wait a moment before trying again.',
        );
      }

      if (codigo == 'invalid_credentials' ||
          mensaje.contains('invalid login credentials') ||
          mensaje.contains('invalid credentials')) {
        return _t(
          'El correo o la contraseña son incorrectos. Revísalos e inténtalo nuevamente.',
          'Email or password is incorrect. Please check and try again.',
        );
      }

      if (codigo == 'email_not_confirmed' ||
          mensaje.contains('email not confirmed')) {
        return _t(
          'Confirma tu correo electrónico mediante el enlace enviado antes de iniciar sesión.',
          'Confirm your email address using the link sent before logging in.',
        );
      }

      if (codigo == 'user_already_exists' ||
          codigo == 'email_exists' ||
          mensaje.contains('user already registered') ||
          mensaje.contains('already been registered')) {
        return _t(
          'Este correo electrónico ya está registrado. Intenta iniciar sesión o recupera tu contraseña.',
          'This email is already registered. Try logging in or resetting your password.',
        );
      }

      if (codigo == 'reauthentication_needed' ||
          mensaje.contains('password update requires reauthentication') ||
          mensaje.contains('reauthentication needed')) {
        return _t(
          'Por tu seguridad, confirma tu identidad con el código de verificación enviado a tu correo.',
          'For your security, confirm your identity with the verification code sent to your email.',
        );
      }

      if (codigo == 'reauthentication_not_valid' ||
          mensaje.contains('invalid nonce') ||
          mensaje.contains('reauthentication nonce')) {
        return _t(
          'El código de verificación no es válido o ya expiró. Solicita uno nuevo e inténtalo otra vez.',
          'The verification code is invalid or expired. Request a new one and try again.',
        );
      }

      if (codigo == 'same_password' ||
          mensaje.contains('same password') ||
          mensaje.contains('different from the old password') ||
          (mensaje.contains('different') && mensaje.contains('password'))) {
        return _t(
          'Elige una contraseña diferente de la anterior.',
          'Choose a password different from the previous one.',
        );
      }

      if (mensaje.contains('pwned') ||
          mensaje.contains('leaked') ||
          mensaje.contains('data breach') ||
          mensaje.contains('password is known to be weak')) {
        return _t(
          'Esta contraseña aparece en filtraciones de seguridad conocidas. Elige una contraseña única y más segura.',
          'This password appears in known security breaches. Choose a unique, stronger password.',
        );
      }

      if (codigo == 'weak_password' ||
          mensaje.contains('password should') ||
          mensaje.contains('password must') ||
          mensaje.contains('weak password') ||
          mensaje.contains('at least one character')) {
        return _t(
          'Tu contraseña aún no cumple los requisitos. Usa al menos 11 caracteres e incluye mayúsculas, minúsculas, números y un símbolo.',
          'Your password does not meet the requirements yet. Use at least 11 characters with uppercase, lowercase, numbers, and a symbol.',
        );
      }

      if (codigo == 'session_not_found' ||
          codigo == 'refresh_token_not_found' ||
          codigo == 'session_expired') {
        return _t(
          'Tu sesión ha expirado. Vuelve a iniciar sesión para continuar.',
          'Your session has expired. Please log in again to continue.',
        );
      }

      if (codigo == 'access_denied' ||
          mensaje.contains('access_denied') ||
          mensaje.contains('access denied') ||
          mensaje.contains('cancelled') ||
          mensaje.contains('canceled')) {
        return _t(
          'Se canceló el inicio de sesión con Google. Puedes intentarlo nuevamente cuando quieras.',
          'Google sign-in was cancelled. You can try again whenever you want.',
        );
      }

      if (codigo == 'bad_oauth_state' ||
          codigo == 'bad_oauth_callback' ||
          codigo == 'oauth_provider_not_supported' ||
          mensaje.contains('oauth')) {
        return _t(
          'No pudimos completar el acceso con Google. Inténtalo nuevamente.',
          'We couldn\'t complete Google sign-in. Please try again.',
        );
      }

      if (codigo == 'otp_expired' ||
          codigo == 'bad_jwt' ||
          codigo == 'flow_state_expired' ||
          codigo == 'flow_state_not_found' ||
          mensaje.contains('expired') ||
          mensaje.contains('invalid token') ||
          mensaje.contains('token has expired')) {
        return _t(
          'Este enlace ya no es válido o ha expirado. Solicita uno nuevo para continuar.',
          'This link is no longer valid or has expired. Request a new one to continue.',
        );
      }

      if (codigo == 'email_address_invalid' ||
          (codigo == 'validation_failed' && mensaje.contains('email')) ||
          mensaje.contains('invalid email') ||
          mensaje.contains('unable to validate email')) {
        return _t(
          'Revisa tu correo electrónico. Parece que tiene un formato incorrecto.',
          'Check your email address. It appears to have an invalid format.',
        );
      }

      if (codigo == 'user_banned' ||
          mensaje.contains('banned') ||
          mensaje.contains('user is disabled')) {
        return _t(
          'Tu cuenta no se encuentra activa en este momento. Si necesitas ayuda, comunícate con soporte.',
          'Your account is not active at this time. Contact support if you need help.',
        );
      }

      if (mensaje.contains('password')) {
        return _t(
          'Tu contraseña aún no cumple los requisitos. Usa al menos 11 caracteres e incluye mayúsculas, minúsculas, números y un símbolo.',
          'Your password does not meet the requirements yet. Use at least 11 characters with uppercase, lowercase, numbers, and a symbol.',
        );
      }

      if (mensaje.contains('network') ||
          mensaje.contains('connection') ||
          mensaje.contains('socket') ||
          mensaje.contains('fetch')) {
        return _t(
          'No pudimos conectarnos. Revisa tu conexión a Internet e inténtalo nuevamente.',
          'Could not connect. Check your Internet connection and try again.',
        );
      }

      return accionPorDefecto;
    }

    if (error is PostgrestException) {
      return traducirErrorBaseDatos(error, accionPorDefecto: accionPorDefecto);
    }

    return accionPorDefecto;
  }

  /// Traduce excepciones de base de datos (`PostgrestException`) sin revelar
  /// nombres de funciones RPC, tablas ni consultas internas.
  static String traducirErrorBaseDatos(
    Object error, {
    String accionPorDefecto = 'No pudimos completar la operación en este momento. Inténtalo nuevamente.',
  }) {
    if (esErrorDeConexion(error)) {
      return 'No pudimos conectarnos. Revisa tu conexión a Internet e inténtalo nuevamente.';
    }

    if (error is PostgrestException) {
      final codigo = (error.code ?? '').trim();
      if (codigo == '42501') {
        return 'No tienes permisos para realizar esta acción o tu cuenta no se encuentra activa.';
      }
      if (codigo == '23505') {
        return 'Esta información ya se encuentra registrada. Revisa los datos e inténtalo nuevamente.';
      }
      if (codigo == '22023' || codigo == '23514') {
        return 'Algunos de los datos ingresados no son válidos. Revísalos e inténtalo nuevamente.';
      }
      if (codigo == 'PGRST301' || codigo == '401') {
        return 'Tu sesión ha expirado. Inicia sesión nuevamente para continuar.';
      }
      return accionPorDefecto;
    }

    return accionPorDefecto;
  }

  /// Traduce excepciones de almacenamiento de archivos (`StorageException`).
  static String traducirErrorAlmacenamiento(
    Object error, {
    String accionPorDefecto = 'No pudimos guardar la fotografía en este momento. Inténtalo nuevamente.',
  }) {
    if (esErrorDeConexion(error)) {
      return 'No pudimos conectarnos. Revisa tu conexión a Internet e inténtalo nuevamente.';
    }

    if (error is StorageException) {
      final estado = (error.statusCode ?? '').trim();
      final mensaje = error.message.toLowerCase();

      if (estado == '413' ||
          mensaje.contains('payload too large') ||
          mensaje.contains('exceeded the maximum allowed size')) {
        return 'La fotografía supera el límite de 5 MB. Elige una imagen más ligera.';
      }
      if (estado == '401' ||
          estado == '403' ||
          mensaje.contains('row-level security') ||
          mensaje.contains('not authorized') ||
          mensaje.contains('permission')) {
        return 'No tienes permisos para actualizar esta fotografía. Inicia sesión nuevamente e inténtalo de nuevo.';
      }
      if (mensaje.contains('mime') ||
          mensaje.contains('invalid_mime_type') ||
          mensaje.contains('format')) {
        return 'El formato de la imagen no es compatible. Usa una fotografía en formato JPG, PNG o WebP.';
      }
      return accionPorDefecto;
    }

    return accionPorDefecto;
  }
}
