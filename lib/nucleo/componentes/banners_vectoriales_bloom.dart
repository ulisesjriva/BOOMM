import 'package:flutter/material.dart';

import '../tema/tema_psicobloom.dart';
import 'mascota_vectorial_bloom.dart';

/// Banners vectoriales ilustrados para las pantallas de Buscar y Mapa del paciente.
enum TipoBannerVectorial { buscarProfesional, mapaProfesionales }

/// Banner vectorial responsivo fiel a las ilustraciones originales de PsicoBloom:
/// la mascota conserva siempre sus colores de marca originales mientras el
/// escenario de fondo armoniza suavemente con la paleta activa del usuario.
class BannerVectorialBloom extends StatelessWidget {
  final TipoBannerVectorial tipo;
  final String etiquetaSemantica;

  const BannerVectorialBloom({
    super.key,
    required this.tipo,
    required this.etiquetaSemantica,
  });

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return Semantics(
      image: true,
      label: etiquetaSemantica,
      excludeSemantics: true,
      child: CustomPaint(
        painter: _PintorBannerVectorial(tipo: tipo, paleta: paleta),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _PintorBannerVectorial extends CustomPainter {
  final TipoBannerVectorial tipo;
  final PaletaPsicobloom paleta;

  const _PintorBannerVectorial({required this.tipo, required this.paleta});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    switch (tipo) {
      case TipoBannerVectorial.buscarProfesional:
        _dibujarBannerBuscar(canvas, size);
      case TipoBannerVectorial.mapaProfesionales:
        _dibujarBannerMapa(canvas, size);
    }

    canvas.restore();
  }

  Color get _acentoSuave =>
      Color.lerp(paleta.colorPrincipal, Colors.white, 0.34)!;
  Color get _acentoPastel =>
      Color.lerp(paleta.colorPrincipal, Colors.white, 0.78)!;
  Color get _secundarioSuave =>
      Color.lerp(paleta.colorSecundario, Colors.white, 0.42)!;

  /// Banner Buscar: consultorio sereno con libreros, sofa terapeutico, cuadro y
  /// mascota blanca con lentes y portapapeles (fiel a la ilustracion original).
  void _dibujarBannerBuscar(Canvas canvas, Size size) {
    const baseW = 500.0;
    const baseH = 200.0;
    final sx = size.width / baseW;
    final sy = size.height / baseH;
    final escalaUniforme = sx < sy ? sx : sy;

    // 1. Fondo pastel armonizado al tema activo
    final rectFondo = Offset.zero & size;
    canvas.drawRect(
      rectFondo,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            paleta.colorLavanda,
            Color.lerp(paleta.colorSuperficie, paleta.colorLavanda, 0.45)!,
            paleta.colorMenta.withValues(alpha: 0.65),
          ],
        ).createShader(rectFondo),
    );

    canvas.save();
    final dx = (size.width - baseW * escalaUniforme) / 2;
    final dy = (size.height - baseH * escalaUniforme) / 2;
    canvas.translate(dx, dy);
    canvas.scale(escalaUniforme, escalaUniforme);

    // Nubes suaves de consultorio
    _dibujarNube(
      canvas,
      const Offset(360, 42),
      1.0,
      paleta.colorOndaSecundaria.withValues(alpha: 0.72),
    );
    _dibujarNube(
      canvas,
      const Offset(138, 34),
      0.72,
      paleta.colorOndaSecundaria.withValues(alpha: 0.52),
    );

    // Resplandor suave detras de la mascota central
    canvas.drawCircle(
      const Offset(244, 106),
      92,
      Paint()
        ..shader =
            RadialGradient(
              colors: <Color>[
                Colors.white.withValues(alpha: 0.92),
                paleta.colorLavanda.withValues(alpha: 0.25),
                Colors.transparent,
              ],
            ).createShader(
              Rect.fromCircle(center: const Offset(244, 106), radius: 92),
            ),
    );

    // Hojas decorativas suaves en esquinas
    _dibujarHojaDecorativa(
      canvas,
      const Offset(24, 210),
      -0.45,
      58,
      20,
      _secundarioSuave.withValues(alpha: 0.65),
    );
    _dibujarHojaDecorativa(
      canvas,
      const Offset(448, 210),
      0.38,
      56,
      19,
      _secundarioSuave.withValues(alpha: 0.65),
    );
    _dibujarHojaDecorativa(
      canvas,
      const Offset(22, 16),
      2.35,
      42,
      14,
      _acentoPastel,
    );

    // Librero izquierdo de madera calida con libros y plantita
    _dibujarLibreroConsultorio(
      canvas,
      const Offset(82, 114),
      ancho: 78,
      alto: 88,
    );

    // Librero derecho pequeno detras del sofa
    _dibujarLibreroConsultorio(
      canvas,
      const Offset(292, 120),
      ancho: 62,
      alto: 82,
    );

    // Cuadro con corazon en la pared derecha
    final rectCuadro = RRect.fromRectAndRadius(
      const Rect.fromLTWH(446, 18, 52, 66),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      rectCuadro,
      Paint()..color = Color.lerp(paleta.colorPrincipal, Colors.white, 0.68)!,
    );
    canvas.drawRRect(
      rectCuadro,
      Paint()
        ..color = _acentoSuave
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(454, 26, 36, 50),
        const Radius.circular(4),
      ),
      Paint()..color = paleta.colorSuperficie,
    );
    _dibujarCorazonSimple(
      canvas,
      const Offset(472, 51),
      10,
      paleta.colorPrincipal,
    );

    // Sofa terapeutico acogedor a la derecha (adaptado al tema)
    _dibujarSofaTerapia(canvas, const Offset(312, 114), escala: 1.0);

    // Destellos minimalistas
    _dibujarDestello(
      canvas,
      const Offset(56, 78),
      8,
      _acentoSuave.withValues(alpha: 0.65),
    );
    _dibujarDestello(
      canvas,
      const Offset(418, 72),
      9,
      _acentoSuave.withValues(alpha: 0.72),
    );
    _dibujarDestello(canvas, const Offset(150, 74), 5, _secundarioSuave);

    // Mascota terapeuta blanca con lentes y portapapeles (colores 100% fieles)
    MascotaVectorialBloom.dibujar(
      canvas,
      centro: const Offset(238, 122),
      escala: 1.66,
      pose: PoseMascotaBloom.terapeutaConLentes,
    );

    canvas.restore();
  }

  /// Banner Mapa: paisaje sereno inspirado en Riobamba con montanas, ciudad,
  /// senalizador, librero, arboles y mascota morada explorando (colores fieles).
  void _dibujarBannerMapa(Canvas canvas, Size size) {
    const baseW = 500.0;
    const baseH = 185.0;
    final sx = size.width / baseW;
    final sy = size.height / baseH;
    final escalaUniforme = sx < sy ? sx : sy;

    // 1. Cielo sereno armonizado ligeramente con el tema activo
    final rectFondo = Offset.zero & size;
    canvas.drawRect(
      rectFondo,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color.lerp(paleta.colorPrincipal, Colors.white, 0.72)!,
            Color.lerp(paleta.colorLavanda, Colors.white, 0.35)!,
            paleta.colorMenta.withValues(alpha: 0.7),
          ],
        ).createShader(rectFondo),
    );

    canvas.save();
    final dx = (size.width - baseW * escalaUniforme) / 2;
    final dy = (size.height - baseH * escalaUniforme) / 2;
    canvas.translate(dx, dy);
    canvas.scale(escalaUniforme, escalaUniforme);

    // Montanas andinas suaves (perfil inspirado en Riobamba / Chimborazo)
    final montanasLejanas = Path()
      ..moveTo(-20, 120)
      ..lineTo(50, 32)
      ..lineTo(126, 62)
      ..lineTo(220, 20)
      ..lineTo(318, 56)
      ..lineTo(418, 18)
      ..lineTo(520, 72)
      ..lineTo(520, 185)
      ..lineTo(-20, 185)
      ..close();
    canvas.drawPath(
      montanasLejanas,
      Paint()..color = Color.lerp(paleta.colorPrincipal, Colors.white, 0.76)!,
    );

    // Cumbres suaves iluminadas
    final cumbre = Path()
      ..moveTo(418, 18)
      ..lineTo(392, 42)
      ..lineTo(414, 36)
      ..lineTo(436, 46)
      ..close();
    canvas.drawPath(
      cumbre,
      Paint()..color = Colors.white.withValues(alpha: 0.72),
    );

    _dibujarNube(
      canvas,
      const Offset(138, 36),
      0.85,
      Colors.white.withValues(alpha: 0.65),
    );
    _dibujarNube(
      canvas,
      const Offset(365, 32),
      0.78,
      Colors.white.withValues(alpha: 0.62),
    );

    // Edificios suaves de ciudad a izquierda y derecha
    _dibujarEdificioSimple(
      canvas,
      const Rect.fromLTWH(4, 42, 46, 86),
      Color.lerp(paleta.colorSuperficie, paleta.colorLavanda, 0.3)!,
      paleta.colorBorde,
    );
    _dibujarEdificioSimple(
      canvas,
      const Rect.fromLTWH(388, 44, 54, 78),
      Color.lerp(paleta.colorSuperficie, paleta.colorLavanda, 0.25)!,
      paleta.colorBorde,
    );

    // Colinas verdes suaves del parque
    final colinaIzq = Path()
      ..moveTo(-20, 185)
      ..lineTo(-20, 128)
      ..quadraticBezierTo(90, 96, 200, 138)
      ..lineTo(200, 185)
      ..close();
    canvas.drawPath(
      colinaIzq,
      Paint()..color = Color.lerp(paleta.colorSecundario, Colors.white, 0.42)!,
    );

    final colinaDer = Path()
      ..moveTo(270, 185)
      ..lineTo(270, 132)
      ..quadraticBezierTo(366, 72, 460, 130)
      ..lineTo(520, 122)
      ..lineTo(520, 185)
      ..close();
    canvas.drawPath(
      colinaDer,
      Paint()..color = Color.lerp(paleta.colorSecundario, Colors.white, 0.26)!,
    );

    // Arbolitos minimalistas a izquierda y derecha
    _dibujarArbolito(canvas, const Offset(62, 122), 20, paleta.colorSecundario);
    _dibujarArbolito(canvas, const Offset(104, 130), 15, _secundarioSuave);
    _dibujarArbolito(
      canvas,
      const Offset(352, 138),
      22,
      paleta.colorSecundario,
    );
    _dibujarArbolito(canvas, const Offset(396, 142), 18, _secundarioSuave);
    _dibujarArbolito(
      canvas,
      const Offset(432, 118),
      20,
      paleta.colorSecundario,
    );

    // Suelo de sendero luminoso
    canvas.drawRect(
      const Rect.fromLTWH(-20, 154, 540, 35),
      Paint()..color = paleta.colorSuperficieElevada.withValues(alpha: 0.92),
    );

    // Letrero direccional de madera a la izquierda
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(56, 116, 7, 56),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFFA97555),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(38, 122, 34, 11),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFFC38C69),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(46, 138, 34, 11),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFFB67F5C),
    );

    // Librero pequeno con libros y plantita (izquierda-centro, igual al original)
    _dibujarLibreroConsultorio(
      canvas,
      const Offset(92, 112),
      ancho: 66,
      alto: 74,
    );

    // Detalle interior acogedor a la derecha: cuadro + borde de sofa terapeutico
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(452, 26, 52, 76),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0xFFD1A486),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(462, 36, 36, 56),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xFFF3E2D5),
    );
    _dibujarCorazonSimple(
      canvas,
      const Offset(480, 63),
      10,
      const Color(0xFFC79582),
    );
    _dibujarSofaTerapia(canvas, const Offset(432, 116), escala: 0.85);

    // Resplandor sutil detras de la mascota
    canvas.drawCircle(
      const Offset(246, 112),
      78,
      Paint()
        ..shader =
            RadialGradient(
              colors: <Color>[
                Colors.white.withValues(alpha: 0.72),
                Colors.transparent,
              ],
            ).createShader(
              Rect.fromCircle(center: const Offset(246, 112), radius: 78),
            ),
    );

    // Mascota oficial PsicoBloom explorando el mapa (colores morado/verde fieles)
    MascotaVectorialBloom.dibujar(
      canvas,
      centro: const Offset(246, 118),
      escala: 1.72,
      pose: PoseMascotaBloom.explorandoMapa,
    );

    canvas.restore();
  }

  void _dibujarNube(Canvas canvas, Offset centro, double escala, Color color) {
    canvas.save();
    canvas.translate(centro.dx, centro.dy);
    canvas.scale(escala, escala);
    final p = Paint()..color = color;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-36, -4, 72, 20),
        const Radius.circular(10),
      ),
      p,
    );
    canvas.drawCircle(const Offset(-14, -4), 15, p);
    canvas.drawCircle(const Offset(8, -8), 18, p);
    canvas.drawCircle(const Offset(24, -1), 12, p);
    canvas.restore();
  }

  void _dibujarHojaDecorativa(
    Canvas canvas,
    Offset base,
    double angulo,
    double largo,
    double ancho,
    Color color,
  ) {
    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.rotate(angulo);
    final hoja = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(ancho, -largo * 0.48, 0, -largo)
      ..quadraticBezierTo(-ancho, -largo * 0.48, 0, 0)
      ..close();
    canvas.drawPath(hoja, Paint()..color = color);
    canvas.drawLine(
      Offset.zero,
      Offset(0, -largo * 0.75),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.65)
        ..strokeWidth = 1.6,
    );
    canvas.restore();
  }

  void _dibujarLibreroConsultorio(
    Canvas canvas,
    Offset origen, {
    required double ancho,
    required double alto,
  }) {
    final x = origen.dx;
    final y = origen.dy;

    // Plantita sobre el librero
    final macetaX = x + ancho * 0.74;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(macetaX - 9, y - 15, 18, 15),
        const Radius.circular(3.5),
      ),
      Paint()..color = _acentoSuave,
    );
    _dibujarHojaDecorativa(
      canvas,
      Offset(macetaX, y - 15),
      -0.35,
      16,
      5.5,
      paleta.colorSecundario,
    );
    _dibujarHojaDecorativa(
      canvas,
      Offset(macetaX, y - 15),
      0.1,
      19,
      6.0,
      _secundarioSuave,
    );
    _dibujarHojaDecorativa(
      canvas,
      Offset(macetaX, y - 15),
      0.45,
      15,
      5.0,
      paleta.colorSecundario,
    );

    // Libros superiores apoyados
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 8, y - 34, 12, 34),
        const Radius.circular(2.5),
      ),
      Paint()..color = paleta.colorPrincipal,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 21, y - 28, 10, 28),
        const Radius.circular(2.5),
      ),
      Paint()..color = _acentoSuave,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 32, y - 24, 11, 24),
        const Radius.circular(2.5),
      ),
      Paint()..color = _secundarioSuave,
    );

    // Cuerpo del mueble en madera calida neutra
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, ancho, alto),
        const Radius.circular(9),
      ),
      Paint()..color = const Color(0xFFB17B6B),
    );
    // Hueco estante superior
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 8, y + 10, ancho - 16, alto * 0.42),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xFF835549),
    );
    // Libros internos
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 12, y + 14, 9, alto * 0.36),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFFE07F70),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 22, y + 17, 8, alto * 0.32),
        const Radius.circular(2),
      ),
      Paint()..color = _acentoSuave,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 34, y + alto * 0.36, ancho * 0.36, 7),
        const Radius.circular(2),
      ),
      Paint()..color = paleta.colorMenta,
    );

    // Cajon inferior tintado suavemente al tema
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 8, y + alto * 0.58, ancho - 16, alto * 0.30),
        const Radius.circular(6),
      ),
      Paint()
        ..color = Color.lerp(
          paleta.colorLavanda,
          const Color(0xFFD8B8C8),
          0.35,
        )!,
    );
    canvas.drawCircle(
      Offset(x + ancho / 2, y + alto * 0.73),
      3.4,
      Paint()..color = paleta.colorPrincipal,
    );
  }

  void _dibujarSofaTerapia(
    Canvas canvas,
    Offset origen, {
    required double escala,
  }) {
    canvas.save();
    canvas.translate(origen.dx, origen.dy);
    canvas.scale(escala, escala);

    // Respaldo curvo
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(4, 2, 116, 62),
        const Radius.circular(22),
      ),
      Paint()..color = paleta.colorPrincipal,
    );
    // Cojin claro
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(28, 12, 34, 28),
        const Radius.circular(8),
      ),
      Paint()..color = paleta.colorLavanda,
    );
    // Asiento acolchado
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(2, 36, 120, 44),
        const Radius.circular(18),
      ),
      Paint()..color = _acentoSuave,
    );
    // Reposabrazos izquierdo
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 24, 28, 56),
        const Radius.circular(14),
      ),
      Paint()..color = paleta.colorPrincipalOscuro,
    );

    canvas.restore();
  }

  void _dibujarEdificioSimple(
    Canvas canvas,
    Rect rect,
    Color colorBase,
    Color colorBorde,
  ) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4)),
      Paint()..color = colorBase,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4)),
      Paint()
        ..color = colorBorde.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    // Ventanas minimalistas
    for (var fila = 0; fila < 2; fila++) {
      for (var col = 0; col < 2; col++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              rect.left + 9 + col * 16,
              rect.top + 14 + fila * 22,
              10,
              13,
            ),
            const Radius.circular(2),
          ),
          Paint()..color = paleta.colorLavanda.withValues(alpha: 0.85),
        );
      }
    }
  }

  void _dibujarArbolito(
    Canvas canvas,
    Offset base,
    double radio,
    Color colorCopa,
  ) {
    canvas.drawLine(
      base,
      Offset(base.dx, base.dy + radio * 0.9),
      Paint()
        ..color = const Color(0xFF96694F)
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(base.dx, base.dy - radio * 0.2),
      radio,
      Paint()..color = colorCopa,
    );
    canvas.drawCircle(
      Offset(base.dx - radio * 0.35, base.dy - radio * 0.45),
      radio * 0.45,
      Paint()..color = Colors.white.withValues(alpha: 0.16),
    );
  }

  void _dibujarCorazonSimple(
    Canvas canvas,
    Offset centro,
    double tamano,
    Color color,
  ) {
    final p = Path()
      ..moveTo(centro.dx, centro.dy + tamano * 0.7)
      ..cubicTo(
        centro.dx - tamano * 1.15,
        centro.dy + tamano * 0.05,
        centro.dx - tamano * 0.95,
        centro.dy - tamano * 0.85,
        centro.dx,
        centro.dy - tamano * 0.22,
      )
      ..cubicTo(
        centro.dx + tamano * 0.95,
        centro.dy - tamano * 0.85,
        centro.dx + tamano * 1.15,
        centro.dy + tamano * 0.05,
        centro.dx,
        centro.dy + tamano * 0.7,
      )
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  void _dibujarDestello(
    Canvas canvas,
    Offset centro,
    double radio,
    Color color,
  ) {
    final p = Path()
      ..moveTo(centro.dx, centro.dy - radio)
      ..quadraticBezierTo(centro.dx, centro.dy, centro.dx + radio, centro.dy)
      ..quadraticBezierTo(centro.dx, centro.dy, centro.dx, centro.dy + radio)
      ..quadraticBezierTo(centro.dx, centro.dy, centro.dx - radio, centro.dy)
      ..quadraticBezierTo(centro.dx, centro.dy, centro.dx, centro.dy - radio)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _PintorBannerVectorial oldDelegate) {
    return oldDelegate.tipo != tipo || oldDelegate.paleta != paleta;
  }
}
