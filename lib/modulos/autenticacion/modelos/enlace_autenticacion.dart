enum TipoEnlaceAutenticacion {
  confirmacion,
  recuperacion,
  abrirAcceso,
  invalido,
}

/// Datos de un enlace propio. El token solo vive en memoria y nunca se imprime.
class EnlaceAutenticacion {
  static const dominio = 'psicobloom-7201a.web.app';
  static const ruta = '/autenticacion.html';

  final TipoEnlaceAutenticacion tipo;
  final String? tokenHash;

  const EnlaceAutenticacion._(this.tipo, [this.tokenHash]);

  String get identidadEnMemoria => '${tipo.name}:${tokenHash ?? ''}';

  static const List<String> _parametrosOAuthExito = ['code', 'access_token'];
  static const List<String> _parametrosOAuthError = [
    'error',
    'error_code',
    'error_description',
  ];

  static bool esUrlWebPropia(Uri uri) =>
      uri.scheme == 'https' &&
      uri.host == dominio &&
      (!uri.hasPort || uri.port == 443) &&
      uri.userInfo.isEmpty &&
      uri.path == ruta;

  static bool esEnlaceAccesoPropio(Uri uri) =>
      uri.scheme == 'psicobloom' &&
      uri.host == 'acceso' &&
      !uri.hasPort &&
      uri.userInfo.isEmpty &&
      (uri.path.isEmpty || uri.path == '/');

  static Map<String, String>? _extraerParametrosOAuth(
    Uri uri, {
    bool incluirWeb = false,
  }) {
    if (incluirWeb) {
      if (esUrlWebPropia(uri)) return null;
    } else {
      if (!esEnlaceAccesoPropio(uri)) return null;
    }
    try {
      final valores = <String, String>{
        ...uri.queryParameters,
        ...Uri.splitQueryString(uri.fragment),
      };
      if (valores.containsKey('token_hash')) return null;
      return valores;
    } on FormatException {
      return null;
    }
  }

  /// Indica si el enlace corresponde a un retorno OAuth que debe procesar
  /// el SDK de Supabase (tanto con codigo/token como con error de proveedor).
  static bool esCallbackOAuth(Uri uri, {bool incluirWeb = false}) {
    final valores = _extraerParametrosOAuth(uri, incluirWeb: incluirWeb);
    if (valores == null) return false;
    return _parametrosOAuthExito.any(valores.containsKey) ||
        _parametrosOAuthError.any(valores.containsKey);
  }

  /// Indica si el enlace corresponde a un retorno OAuth con codigo o sesion.
  static bool esCallbackOAuthExitoso(Uri uri, {bool incluirWeb = false}) {
    final valores = _extraerParametrosOAuth(uri, incluirWeb: incluirWeb);
    if (valores == null) return false;
    if (_parametrosOAuthError.any(valores.containsKey)) return false;
    return _parametrosOAuthExito.any(valores.containsKey);
  }

  /// Extrae codigo y descripcion cuando el retorno OAuth informa un error
  /// o cancelacion del proveedor externo.
  static ({String? codigo, String? descripcion})? extraerErrorCallbackOAuth(
    Uri uri, {
    bool incluirWeb = false,
  }) {
    final valores = _extraerParametrosOAuth(uri, incluirWeb: incluirWeb);
    if (valores == null || !_parametrosOAuthError.any(valores.containsKey)) {
      return null;
    }
    return (
      codigo: valores['error_code'] ?? valores['error'],
      descripcion: valores['error_description'] ?? valores['error'],
    );
  }

  static EnlaceAutenticacion? desdeUri(Uri uri) {
    final esAcceso = esEnlaceAccesoPropio(uri);
    if (!esUrlWebPropia(uri) && !esAcceso) return null;

    try {
      final clavesFragmento = <String>{};
      for (final parte in uri.fragment.split('&')) {
        if (parte.isEmpty) continue;
        final clave = Uri.decodeQueryComponent(parte.split('=').first);
        if (!clavesFragmento.add(clave)) {
          return const EnlaceAutenticacion._(TipoEnlaceAutenticacion.invalido);
        }
      }
      final fragmento = Uri.splitQueryString(uri.fragment);
      final consulta = uri.queryParametersAll;
      // Evita parametros duplicados o credenciales ambiguas entre query y hash.
      for (final clave in ['tipo', 'token_hash']) {
        if ((consulta[clave]?.length ?? 0) > 1 ||
            (consulta.containsKey(clave) && fragmento.containsKey(clave))) {
          return const EnlaceAutenticacion._(TipoEnlaceAutenticacion.invalido);
        }
      }
      final valores = <String, String>{...uri.queryParameters, ...fragmento};
      if (esAcceso && valores.isEmpty) {
        return const EnlaceAutenticacion._(TipoEnlaceAutenticacion.abrirAcceso);
      }
      // Los callbacks OAuth (exito o error/cancelacion) son procesados por el SDK
      // de Supabase y nunca deben abrir la pantalla de verificacion de correo.
      if (esAcceso &&
          !valores.containsKey('token_hash') &&
          (_parametrosOAuthExito.any(valores.containsKey) ||
              _parametrosOAuthError.any(valores.containsKey))) {
        return null;
      }
      if (valores.keys.any(
        (clave) => !['tipo', 'token_hash'].contains(clave),
      )) {
        return const EnlaceAutenticacion._(TipoEnlaceAutenticacion.invalido);
      }
      final token = valores['token_hash'];
      if (token == null ||
          token.isEmpty ||
          token.length > 2048 ||
          !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(token)) {
        return const EnlaceAutenticacion._(TipoEnlaceAutenticacion.invalido);
      }
      final tipo = switch (valores['tipo']) {
        'signup' => TipoEnlaceAutenticacion.confirmacion,
        'recovery' => TipoEnlaceAutenticacion.recuperacion,
        _ => TipoEnlaceAutenticacion.invalido,
      };
      return EnlaceAutenticacion._(tipo, token);
    } on FormatException {
      return const EnlaceAutenticacion._(TipoEnlaceAutenticacion.invalido);
    }
  }

  @override
  String toString() => 'EnlaceAutenticacion(${tipo.name}, token oculto)';
}
