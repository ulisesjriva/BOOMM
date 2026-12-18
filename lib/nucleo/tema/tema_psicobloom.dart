import 'package:flutter/material.dart';

/// Paleta reactiva de PsicoBloom que se resuelve segun el tema activo
/// (Modo claro o Noche PsicoBloom).
@immutable
class PaletaPsicobloom extends ThemeExtension<PaletaPsicobloom> {
  final Color colorPrincipal;
  final Color colorPrincipalOscuro;
  final Color colorLavanda;
  final Color colorFondo;
  final Color colorSuperficie;
  final Color colorSuperficieElevada;
  final Color colorSecundario;
  final Color colorMenta;
  final Color colorTexto;
  final Color colorTextoSecundario;
  final Color colorBorde;
  final Color colorSobrePrincipal;
  final Color colorExito;
  final Color colorFondoExito;
  final Color colorAdvertencia;
  final Color colorFondoAdvertencia;
  final Color colorError;
  final Color colorFondoError;
  final Color colorInformacion;
  final Color colorFondoInformacion;
  final bool esOscuro;

  const PaletaPsicobloom({
    required this.colorPrincipal,
    required this.colorPrincipalOscuro,
    required this.colorLavanda,
    required this.colorFondo,
    required this.colorSuperficie,
    required this.colorSuperficieElevada,
    required this.colorSecundario,
    required this.colorMenta,
    required this.colorTexto,
    required this.colorTextoSecundario,
    required this.colorBorde,
    required this.colorSobrePrincipal,
    required this.colorExito,
    required this.colorFondoExito,
    required this.colorAdvertencia,
    required this.colorFondoAdvertencia,
    required this.colorError,
    required this.colorFondoError,
    required this.colorInformacion,
    required this.colorFondoInformacion,
    required this.esOscuro,
  });

  /// Paleta luminosa original de PsicoBloom.
  static const PaletaPsicobloom clara = PaletaPsicobloom(
    colorPrincipal: TemaPsicobloom.colorPrincipal,
    colorPrincipalOscuro: TemaPsicobloom.colorPrincipalOscuro,
    colorLavanda: TemaPsicobloom.colorLavanda,
    colorFondo: TemaPsicobloom.colorFondo,
    colorSuperficie: TemaPsicobloom.colorSuperficie,
    colorSuperficieElevada: Color(0xFFF3EEF9),
    colorSecundario: TemaPsicobloom.colorSecundario,
    colorMenta: TemaPsicobloom.colorMenta,
    colorTexto: TemaPsicobloom.colorTexto,
    colorTextoSecundario: TemaPsicobloom.colorTextoSecundario,
    colorBorde: TemaPsicobloom.colorBorde,
    colorSobrePrincipal: TemaPsicobloom.colorSobrePrincipal,
    colorExito: TemaPsicobloom.colorExito,
    colorFondoExito: TemaPsicobloom.colorFondoExito,
    colorAdvertencia: TemaPsicobloom.colorAdvertencia,
    colorFondoAdvertencia: TemaPsicobloom.colorFondoAdvertencia,
    colorError: TemaPsicobloom.colorError,
    colorFondoError: TemaPsicobloom.colorFondoError,
    colorInformacion: TemaPsicobloom.colorInformacion,
    colorFondoInformacion: TemaPsicobloom.colorFondoInformacion,
    esOscuro: false,
  );

  /// Paleta nocturna "Noche PsicoBloom": pizarra lavanda suave con acentos
  /// lavanda y menta desaturados para descansar la vista en sesiones nocturnas.
  static const PaletaPsicobloom oscura = PaletaPsicobloom(
    colorPrincipal: Color(0xFFA68DF0),
    colorPrincipalOscuro: Color(0xFFD4C4FF),
    colorLavanda: Color(0xFF2F254C),
    colorFondo: Color(0xFF14111D),
    colorSuperficie: Color(0xFF1E192C),
    colorSuperficieElevada: Color(0xFF28223A),
    colorSecundario: Color(0xFF66CCA6),
    colorMenta: Color(0xFF18322B),
    colorTexto: Color(0xFFF3EFFA),
    colorTextoSecundario: Color(0xFFB5ADC8),
    colorBorde: Color(0xFF37304D),
    colorSobrePrincipal: Color(0xFF181129),
    colorExito: Color(0xFF6BD4A2),
    colorFondoExito: Color(0xFF163126),
    colorAdvertencia: Color(0xFFF2C166),
    colorFondoAdvertencia: Color(0xFF362A14),
    colorError: Color(0xFFF48C87),
    colorFondoError: Color(0xFF3A1B1E),
    colorInformacion: Color(0xFF7EB4F5),
    colorFondoInformacion: Color(0xFF172A40),
    esOscuro: true,
  );

  @override
  PaletaPsicobloom copyWith({
    Color? colorPrincipal,
    Color? colorPrincipalOscuro,
    Color? colorLavanda,
    Color? colorFondo,
    Color? colorSuperficie,
    Color? colorSuperficieElevada,
    Color? colorSecundario,
    Color? colorMenta,
    Color? colorTexto,
    Color? colorTextoSecundario,
    Color? colorBorde,
    Color? colorSobrePrincipal,
    Color? colorExito,
    Color? colorFondoExito,
    Color? colorAdvertencia,
    Color? colorFondoAdvertencia,
    Color? colorError,
    Color? colorFondoError,
    Color? colorInformacion,
    Color? colorFondoInformacion,
    bool? esOscuro,
  }) {
    return PaletaPsicobloom(
      colorPrincipal: colorPrincipal ?? this.colorPrincipal,
      colorPrincipalOscuro: colorPrincipalOscuro ?? this.colorPrincipalOscuro,
      colorLavanda: colorLavanda ?? this.colorLavanda,
      colorFondo: colorFondo ?? this.colorFondo,
      colorSuperficie: colorSuperficie ?? this.colorSuperficie,
      colorSuperficieElevada:
          colorSuperficieElevada ?? this.colorSuperficieElevada,
      colorSecundario: colorSecundario ?? this.colorSecundario,
      colorMenta: colorMenta ?? this.colorMenta,
      colorTexto: colorTexto ?? this.colorTexto,
      colorTextoSecundario: colorTextoSecundario ?? this.colorTextoSecundario,
      colorBorde: colorBorde ?? this.colorBorde,
      colorSobrePrincipal: colorSobrePrincipal ?? this.colorSobrePrincipal,
      colorExito: colorExito ?? this.colorExito,
      colorFondoExito: colorFondoExito ?? this.colorFondoExito,
      colorAdvertencia: colorAdvertencia ?? this.colorAdvertencia,
      colorFondoAdvertencia:
          colorFondoAdvertencia ?? this.colorFondoAdvertencia,
      colorError: colorError ?? this.colorError,
      colorFondoError: colorFondoError ?? this.colorFondoError,
      colorInformacion: colorInformacion ?? this.colorInformacion,
      colorFondoInformacion:
          colorFondoInformacion ?? this.colorFondoInformacion,
      esOscuro: esOscuro ?? this.esOscuro,
    );
  }

  @override
  PaletaPsicobloom lerp(ThemeExtension<PaletaPsicobloom>? other, double t) {
    if (other is! PaletaPsicobloom) return this;
    return PaletaPsicobloom(
      colorPrincipal: Color.lerp(colorPrincipal, other.colorPrincipal, t)!,
      colorPrincipalOscuro: Color.lerp(
        colorPrincipalOscuro,
        other.colorPrincipalOscuro,
        t,
      )!,
      colorLavanda: Color.lerp(colorLavanda, other.colorLavanda, t)!,
      colorFondo: Color.lerp(colorFondo, other.colorFondo, t)!,
      colorSuperficie: Color.lerp(colorSuperficie, other.colorSuperficie, t)!,
      colorSuperficieElevada: Color.lerp(
        colorSuperficieElevada,
        other.colorSuperficieElevada,
        t,
      )!,
      colorSecundario: Color.lerp(colorSecundario, other.colorSecundario, t)!,
      colorMenta: Color.lerp(colorMenta, other.colorMenta, t)!,
      colorTexto: Color.lerp(colorTexto, other.colorTexto, t)!,
      colorTextoSecundario: Color.lerp(
        colorTextoSecundario,
        other.colorTextoSecundario,
        t,
      )!,
      colorBorde: Color.lerp(colorBorde, other.colorBorde, t)!,
      colorSobrePrincipal: Color.lerp(
        colorSobrePrincipal,
        other.colorSobrePrincipal,
        t,
      )!,
      colorExito: Color.lerp(colorExito, other.colorExito, t)!,
      colorFondoExito: Color.lerp(colorFondoExito, other.colorFondoExito, t)!,
      colorAdvertencia: Color.lerp(
        colorAdvertencia,
        other.colorAdvertencia,
        t,
      )!,
      colorFondoAdvertencia: Color.lerp(
        colorFondoAdvertencia,
        other.colorFondoAdvertencia,
        t,
      )!,
      colorError: Color.lerp(colorError, other.colorError, t)!,
      colorFondoError: Color.lerp(colorFondoError, other.colorFondoError, t)!,
      colorInformacion: Color.lerp(
        colorInformacion,
        other.colorInformacion,
        t,
      )!,
      colorFondoInformacion: Color.lerp(
        colorFondoInformacion,
        other.colorFondoInformacion,
        t,
      )!,
      esOscuro: t < 0.5 ? esOscuro : other.esOscuro,
    );
  }
}

/// Define el tema visual y la paleta de colores normalizada para PsicoBloom,
/// incluyendo el tema claro original y el tema nocturno "Noche PsicoBloom".
class TemaPsicobloom {
  // Paleta de colores base (modo claro)
  static const Color colorPrincipal = Color(0xFF6D4BC3);
  static const Color colorPrincipalOscuro = Color(0xFF4C328F);
  static const Color colorLavanda = Color(0xFFEDE6FA);
  static const Color colorFondo = Color(0xFFFAF8FD);
  static const Color colorSuperficie = Color(0xFFFFFFFF);
  static const Color colorSecundario = Color(0xFF2F7D62);
  static const Color colorMenta = Color(0xFFE4F3EC);
  static const Color colorTexto = Color(0xFF2D253A);
  static const Color colorTextoSecundario = Color(0xFF655D70);
  static const Color colorBorde = Color(0xFFD8D0E5);
  static const Color colorSobrePrincipal = Color(0xFFFFFFFF);

  // Colores semanticos (modo claro)
  static const Color colorExito = Color(0xFF246B45);
  static const Color colorFondoExito = Color(0xFFE7F4EB);
  static const Color colorAdvertencia = Color(0xFF805600);
  static const Color colorFondoAdvertencia = Color(0xFFFFF3D6);
  static const Color colorError = Color(0xFFB3261E);
  static const Color colorFondoError = Color(0xFFFCE8E6);
  static const Color colorInformacion = Color(0xFF305F9E);
  static const Color colorFondoInformacion = Color(0xFFEAF1FB);

  /// Obtiene la paleta activa según el ThemeData del contexto.
  static PaletaPsicobloom paleta(BuildContext context) {
    final tema = Theme.of(context);
    final extension = tema.extension<PaletaPsicobloom>();
    if (extension != null) {
      return extension;
    }
    return tema.brightness == Brightness.dark
        ? PaletaPsicobloom.oscura
        : PaletaPsicobloom.clara;
  }

  /// Indica si el contexto actual esta usando el tema nocturno Noche PsicoBloom.
  static bool esModoOscuro(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark;
  }

  /// Construye y retorna la configuracion global de ThemeData (modo claro).
  static ThemeData obtenerTema() {
    return _construirTema(
      paleta: PaletaPsicobloom.clara,
      brillo: Brightness.light,
    );
  }

  /// Construye y retorna el tema nocturno "Noche PsicoBloom".
  static ThemeData obtenerTemaOscuro() {
    return _construirTema(
      paleta: PaletaPsicobloom.oscura,
      brillo: Brightness.dark,
    );
  }

  static ThemeData _construirTema({
    required PaletaPsicobloom paleta,
    required Brightness brillo,
  }) {
    final esquemaColores = ColorScheme.fromSeed(
      seedColor: paleta.colorPrincipal,
      brightness: brillo,
      primary: paleta.colorPrincipal,
      onPrimary: paleta.colorSobrePrincipal,
      secondary: paleta.colorSecundario,
      surface: paleta.colorSuperficie,
      onSurface: paleta.colorTexto,
      error: paleta.colorError,
      onError: paleta.colorSobrePrincipal,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brillo,
      colorScheme: esquemaColores,
      scaffoldBackgroundColor: paleta.colorFondo,
      dividerColor: paleta.colorBorde,
      extensions: <ThemeExtension<dynamic>>[paleta],
      fontFamily: null,
      appBarTheme: AppBarTheme(
        backgroundColor: paleta.colorFondo,
        foregroundColor: paleta.colorTexto,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: paleta.colorTexto),
        titleTextStyle: TextStyle(
          color: paleta.colorTexto,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: paleta.colorSuperficie,
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: paleta.colorSuperficie,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: paleta.colorTexto,
          fontSize: 19,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: TextStyle(
          color: paleta.colorTextoSecundario,
          fontSize: 14.5,
          height: 1.4,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: paleta.colorSuperficie,
        surfaceTintColor: Colors.transparent,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: paleta.colorPrincipal,
          foregroundColor: paleta.colorSobrePrincipal,
          disabledBackgroundColor: paleta.colorBorde,
          disabledForegroundColor: paleta.colorTextoSecundario,
          elevation: 0,
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: paleta.colorPrincipal,
          backgroundColor: paleta.colorSuperficie,
          side: BorderSide(color: paleta.colorBorde, width: 1.5),
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: paleta.colorPrincipal,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: paleta.colorSuperficie,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        hintStyle: TextStyle(color: paleta.colorTextoSecundario, fontSize: 15),
        labelStyle: TextStyle(color: paleta.colorTextoSecundario, fontSize: 15),
        prefixIconColor: paleta.colorTextoSecundario,
        suffixIconColor: paleta.colorTextoSecundario,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: paleta.colorBorde, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: paleta.colorPrincipal, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: paleta.colorError, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: paleta.colorError, width: 2),
        ),
      ),
      cardTheme: CardThemeData(
        color: paleta.colorSuperficie,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: paleta.colorBorde, width: 1),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: paleta.colorPrincipal,
        refreshBackgroundColor: paleta.colorSuperficie,
      ),
    );
  }
}
