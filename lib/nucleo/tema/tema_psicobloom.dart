import 'package:flutter/material.dart';

import 'controlador_tema_psicobloom.dart';

/// Paleta reactiva de PsicoBloom que se resuelve segun la apariencia clara
/// seleccionada (Clasico, Verde pastel, Azul y blanco o Blanco y naranja).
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
  final Color colorOndaSecundaria;
  final TemaAparienciaPsicobloom apariencia;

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
    required this.colorOndaSecundaria,
    required this.apariencia,
  });

  /// 1. Clasico: paleta lavanda y menta original de PsicoBloom.
  static const PaletaPsicobloom clasica = PaletaPsicobloom(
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
    colorOndaSecundaria: Color(0xFFE5DCF7),
    apariencia: TemaAparienciaPsicobloom.clasico,
  );

  /// 2. Verde pastel (mint / sage / matcha): fondos crema suaves con verdes
  /// menta, salvia y oliva de contraste WCAG AA.
  static const PaletaPsicobloom verdePastel = PaletaPsicobloom(
    colorPrincipal: Color(0xFF2B7A5B),
    colorPrincipalOscuro: Color(0xFF1D5942),
    colorLavanda: Color(0xFFE2F2EA),
    colorFondo: Color(0xFFF6FBF8),
    colorSuperficie: Color(0xFFFFFFFF),
    colorSuperficieElevada: Color(0xFFEDF6F1),
    colorSecundario: Color(0xFF5A7848),
    colorMenta: Color(0xFFEDF5E6),
    colorTexto: Color(0xFF1E2E26),
    colorTextoSecundario: Color(0xFF4F6258),
    colorBorde: Color(0xFFCBE0D5),
    colorSobrePrincipal: Color(0xFFFFFFFF),
    colorExito: Color(0xFF1F6A44),
    colorFondoExito: Color(0xFFE3F3EA),
    colorAdvertencia: Color(0xFF805600),
    colorFondoAdvertencia: Color(0xFFFFF3D6),
    colorError: Color(0xFFB3261E),
    colorFondoError: Color(0xFFFCE8E6),
    colorInformacion: Color(0xFF2B628F),
    colorFondoInformacion: Color(0xFFE7F1FA),
    colorOndaSecundaria: Color(0xFFD5ECDF),
    apariencia: TemaAparienciaPsicobloom.verdePastel,
  );

  /// 3. Azul y blanco: estetica serena, limpia y de alta legibilidad.
  static const PaletaPsicobloom azulBlanco = PaletaPsicobloom(
    colorPrincipal: Color(0xFF2362A3),
    colorPrincipalOscuro: Color(0xFF174575),
    colorLavanda: Color(0xFFE4F0FC),
    colorFondo: Color(0xFFF7FAFE),
    colorSuperficie: Color(0xFFFFFFFF),
    colorSuperficieElevada: Color(0xFFEDF4FC),
    colorSecundario: Color(0xFF257A78),
    colorMenta: Color(0xFFE5F4F3),
    colorTexto: Color(0xFF1B2A3A),
    colorTextoSecundario: Color(0xFF506276),
    colorBorde: Color(0xFFCCDCED),
    colorSobrePrincipal: Color(0xFFFFFFFF),
    colorExito: Color(0xFF246B45),
    colorFondoExito: Color(0xFFE7F4EB),
    colorAdvertencia: Color(0xFF805600),
    colorFondoAdvertencia: Color(0xFFFFF3D6),
    colorError: Color(0xFFB3261E),
    colorFondoError: Color(0xFFFCE8E6),
    colorInformacion: Color(0xFF1F5A96),
    colorFondoInformacion: Color(0xFFE6F0FB),
    colorOndaSecundaria: Color(0xFFD7E8FA),
    apariencia: TemaAparienciaPsicobloom.azulBlanco,
  );

  /// 4. Blanco y naranja: calido, acogedor y accesible (terracota WCAG AA 5.28:1).
  static const PaletaPsicobloom blancoNaranja = PaletaPsicobloom(
    colorPrincipal: Color(0xFFB54B0E),
    colorPrincipalOscuro: Color(0xFF8A3709),
    colorLavanda: Color(0xFFFCECE0),
    colorFondo: Color(0xFFFFFBF7),
    colorSuperficie: Color(0xFFFFFFFF),
    colorSuperficieElevada: Color(0xFFFBF1E9),
    colorSecundario: Color(0xFF2F7D62),
    colorMenta: Color(0xFFE9F4EE),
    colorTexto: Color(0xFF33231A),
    colorTextoSecundario: Color(0xFF6B5548),
    colorBorde: Color(0xFFEDD8C7),
    colorSobrePrincipal: Color(0xFFFFFFFF),
    colorExito: Color(0xFF246B45),
    colorFondoExito: Color(0xFFE7F4EB),
    colorAdvertencia: Color(0xFF8A5400),
    colorFondoAdvertencia: Color(0xFFFFF2D6),
    colorError: Color(0xFFB3261E),
    colorFondoError: Color(0xFFFCE8E6),
    colorInformacion: Color(0xFF305F9E),
    colorFondoInformacion: Color(0xFFEAF1FB),
    colorOndaSecundaria: Color(0xFFF8DFCB),
    apariencia: TemaAparienciaPsicobloom.blancoNaranja,
  );

  /// Alias semantico de `colorLavanda` para superficies tintadas con el acento activo.
  Color get colorContenedorAcento => colorLavanda;

  static PaletaPsicobloom porApariencia(TemaAparienciaPsicobloom apariencia) {
    switch (apariencia) {
      case TemaAparienciaPsicobloom.verdePastel:
        return verdePastel;
      case TemaAparienciaPsicobloom.azulBlanco:
        return azulBlanco;
      case TemaAparienciaPsicobloom.blancoNaranja:
        return blancoNaranja;
      case TemaAparienciaPsicobloom.clasico:
        return clasica;
    }
  }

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
    Color? colorOndaSecundaria,
    TemaAparienciaPsicobloom? apariencia,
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
      colorOndaSecundaria: colorOndaSecundaria ?? this.colorOndaSecundaria,
      apariencia: apariencia ?? this.apariencia,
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
      colorOndaSecundaria: Color.lerp(
        colorOndaSecundaria,
        other.colorOndaSecundaria,
        t,
      )!,
      apariencia: t < 0.5 ? apariencia : other.apariencia,
    );
  }
}

/// Define el tema visual y las cuatro paletas claras normalizadas de PsicoBloom.
class TemaPsicobloom {
  // Paleta base Clasica (mantenida para compatibilidad de constantes estaticas)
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

  // Colores semanticos
  static const Color colorExito = Color(0xFF246B45);
  static const Color colorFondoExito = Color(0xFFE7F4EB);
  static const Color colorAdvertencia = Color(0xFF805600);
  static const Color colorFondoAdvertencia = Color(0xFFFFF3D6);
  static const Color colorError = Color(0xFFB3261E);
  static const Color colorFondoError = Color(0xFFFCE8E6);
  static const Color colorInformacion = Color(0xFF305F9E);
  static const Color colorFondoInformacion = Color(0xFFEAF1FB);

  /// Obtiene la paleta activa segun el ThemeData del contexto.
  static PaletaPsicobloom paleta(BuildContext context) {
    return Theme.of(context).extension<PaletaPsicobloom>() ??
        PaletaPsicobloom.clasica;
  }

  /// Construye el ThemeData clasico por defecto.
  static ThemeData obtenerTema() {
    return obtenerTemaPorApariencia(TemaAparienciaPsicobloom.clasico);
  }

  /// Construye el ThemeData correspondiente a la apariencia clara elegida.
  static ThemeData obtenerTemaPorApariencia(
    TemaAparienciaPsicobloom apariencia,
  ) {
    final paleta = PaletaPsicobloom.porApariencia(apariencia);
    final esquemaColores = ColorScheme.fromSeed(
      seedColor: paleta.colorPrincipal,
      brightness: Brightness.light,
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
      brightness: Brightness.light,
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
      tabBarTheme: TabBarThemeData(
        labelColor: paleta.colorPrincipal,
        unselectedLabelColor: paleta.colorTextoSecundario,
        indicatorColor: paleta.colorPrincipal,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: paleta.colorPrincipal,
        foregroundColor: paleta.colorSobrePrincipal,
      ),
    );
  }
}

/// Acceso conciso a la paleta reactiva desde cualquier contexto de widget.
extension ContextoTemaPsicobloom on BuildContext {
  PaletaPsicobloom get paleta => TemaPsicobloom.paleta(this);
}
