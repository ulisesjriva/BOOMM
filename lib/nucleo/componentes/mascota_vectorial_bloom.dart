import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Poses expresivas de la mascota oficial de PsicoBloom.
/// Sus colores permanecen siempre fieles a la identidad de marca original
/// independientemente del tema de apariencia seleccionado por el usuario.
enum PoseMascotaBloom {
  /// Sentada y relajada (Pendientes vacio del profesional).
  sentadaRelajada,

  /// Sentada en el sillon disfrutando una taza de cafe (Confirmadas vacio).
  sentadaCafe,

  /// Sosteniendo un cuaderno con calma (Rechazadas vacio).
  sosteniendoCuaderno,

  /// Comiendo un bocadillo feliz con ojos sonrientes (Canceladas vacio).
  comiendoFeliz,

  /// Variante blanca con lentes y portapapeles (Banner de Buscar).
  terapeutaConLentes,

  /// Mano en la frente explorando y senalando (Banner de Mapa).
  explorandoMapa,

  /// Saludando alegremente junto al calendario (Proximas vacio del paciente).
  saludandoCalendario,

  /// Sentada sosteniendo un sobre sellado con corazon verde (Pendientes paciente).
  sosteniendoSobre,
}

/// Dibuja la mascota oficial de PsicoBloom de forma vectorial y escalable,
/// conservando intactos sus colores de marca originales (morado/lavanda,
/// hojas verdes y corazon menta; o blanca con lentes en el banner de Buscar).
class MascotaVectorialBloom {
  const MascotaVectorialBloom._();

  // Paleta fija e inmutable de la mascota oficial de PsicoBloom
  static const Color _moradoBase = Color(0xFF8E63D6);
  static const Color _moradoClaro = Color(0xFFB58AF5);
  static const Color _moradoSombra = Color(0xFF7249B8);
  static const Color _moradoContorno = Color(0xFF5A3796);
  static const Color _lavandaEmblema = Color(0xFFF3EBFF);

  static const Color _blancoPetalo = Color(0xFFFFFFFF);
  static const Color _blancoSombra = Color(0xFFE9E2F4);
  static const Color _blancoContorno = Color(0xFFB9AECB);
  static const Color _lentesOscuro = Color(0xFF4F315E);

  static const Color _pielBase = Color(0xFFFFE3D2);
  static const Color _pielSombra = Color(0xFFF6CBB7);
  static const Color _mejilla = Color(0xFFF69EB1);
  static const Color _ojoOscuro = Color(0xFF3A2256);

  static const Color _hojaClara = Color(0xFF5BC38B);
  static const Color _hojaMedia = Color(0xFF3DA06C);
  static const Color _hojaContorno = Color(0xFF28734C);
  static const Color _corazonMenta = Color(0xFF56C996);

  /// Dibuja la mascota centrada en [centro] con una altura aproximada de [escala] * 100 px.
  static void dibujar(
    Canvas canvas, {
    required Offset centro,
    required double escala,
    required PoseMascotaBloom pose,
    bool mostrarHojasTraseras = true,
  }) {
    canvas.save();
    canvas.translate(centro.dx, centro.dy);
    canvas.scale(escala, escala);

    final esBlanca = pose == PoseMascotaBloom.terapeutaConLentes;

    // 1. Hojas verdes traseras (identidad organica de la flor)
    if (mostrarHojasTraseras && !esBlanca) {
      _dibujarHojasTraseras(canvas);
    }

    // 2. Cuerpo y patitas segun pose
    _dibujarCuerpo(canvas, pose: pose, esBlanca: esBlanca);

    // 3. Petalos de la cabeza (flor oficial de PsicoBloom)
    _dibujarPetalosCabeza(canvas, esBlanca: esBlanca);

    // 4. Rostro expresivo
    _dibujarRostro(canvas, pose: pose, esBlanca: esBlanca);

    // 5. Brazos y accesorios propios de cada pose
    _dibujarBrazosYAccesorio(canvas, pose: pose, esBlanca: esBlanca);

    canvas.restore();
  }

  static void _dibujarHojasTraseras(Canvas canvas) {
    void hoja(double signo) {
      canvas.save();
      canvas.scale(signo, 1);
      final camino = Path()
        ..moveTo(8, 22)
        ..quadraticBezierTo(30, 10, 42, 2)
        ..quadraticBezierTo(38, 26, 16, 36)
        ..quadraticBezierTo(8, 34, 8, 22)
        ..close();
      final rect = const Rect.fromLTWH(8, 2, 34, 34);
      canvas.drawPath(
        camino,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[_hojaClara, _hojaMedia],
          ).createShader(rect),
      );
      canvas.drawPath(
        camino,
        Paint()
          ..color = _hojaContorno
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawLine(
        const Offset(13, 27),
        const Offset(33, 12),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.45)
          ..strokeWidth = 1.2
          ..strokeCap = StrokeCap.round,
      );
      canvas.restore();
    }

    hoja(-1);
    hoja(1);
  }

  static void _dibujarCuerpo(
    Canvas canvas, {
    required PoseMascotaBloom pose,
    required bool esBlanca,
  }) {
    final colorRelleno = esBlanca ? _blancoPetalo : _moradoBase;
    final colorSombra = esBlanca ? _blancoSombra : _moradoSombra;
    final colorBorde = esBlanca ? _blancoContorno : _moradoContorno;

    // Cojin o base si es terapeuta blanca
    if (esBlanca) {
      canvas.drawOval(
        const Rect.fromLTWH(-22, 30, 44, 15),
        Paint()..color = _moradoBase,
      );
      canvas.drawOval(
        const Rect.fromLTWH(-22, 30, 44, 15),
        Paint()
          ..color = _moradoContorno
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    // Torso redondeado
    final rectTorso = const Rect.fromLTWH(-17, 10, 34, 27);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rectTorso, const Radius.circular(15)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            esBlanca ? _blancoPetalo : _moradoClaro,
            colorRelleno,
            colorSombra,
          ],
        ).createShader(rectTorso),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rectTorso, const Radius.circular(15)),
      Paint()
        ..color = colorBorde
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // Corazon menta oficial en el pecho (en variante morada)
    if (!esBlanca) {
      _dibujarCorazon(
        canvas,
        centro: const Offset(0, 23),
        tamano: 7.2,
        color: _corazonMenta,
        contorno: _hojaContorno,
      );
    }

    // Patitas segun si esta sentada o de pie
    final estaSentada =
        pose == PoseMascotaBloom.sentadaRelajada ||
        pose == PoseMascotaBloom.sentadaCafe ||
        pose == PoseMascotaBloom.sosteniendoSobre ||
        pose == PoseMascotaBloom.comiendoFeliz ||
        pose == PoseMascotaBloom.terapeutaConLentes;

    if (estaSentada) {
      // Patitas hacia adelante (posicion sentada tierna)
      for (final signo in const <double>[-1, 1]) {
        final ovaloPie = Rect.fromCenter(
          center: Offset(signo * 11, 35.5),
          width: 13.5,
          height: 9.5,
        );
        canvas.drawOval(ovaloPie, Paint()..color = colorRelleno);
        canvas.drawOval(
          ovaloPie,
          Paint()
            ..color = colorBorde
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    } else {
      // Patitas de pie
      for (final signo in const <double>[-1, 1]) {
        final rectPie = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(signo * 8.5, 36.5),
            width: 11,
            height: 11,
          ),
          const Radius.circular(5.5),
        );
        canvas.drawRRect(rectPie, Paint()..color = colorRelleno);
        canvas.drawRRect(
          rectPie,
          Paint()
            ..color = colorBorde
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }
  }

  static void _dibujarPetalosCabeza(Canvas canvas, {required bool esBlanca}) {
    final cClaro = esBlanca ? _blancoPetalo : _moradoClaro;
    final cMedio = esBlanca ? const Color(0xFFF6F2FC) : _moradoBase;
    final cSombra = esBlanca ? _blancoSombra : _moradoSombra;
    final cBorde = esBlanca ? _blancoContorno : _moradoContorno;

    // Petalos laterales traseros (izq y der)
    for (final signo in const <double>[-1, 1]) {
      canvas.save();
      canvas.scale(signo, 1);

      // Petalo lateral principal curvado
      final petaloLat = Path()
        ..moveTo(5, -18)
        ..cubicTo(24, -36, 40, -18, 32, -2)
        ..cubicTo(39, 5, 30, 18, 12, 14)
        ..close();

      final rectLat = const Rect.fromLTWH(5, -36, 36, 52);
      canvas.drawPath(
        petaloLat,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[cClaro, cMedio, cSombra],
          ).createShader(rectLat),
      );
      // Pliegue interior suave
      canvas.drawPath(
        Path()
          ..moveTo(15, -15)
          ..quadraticBezierTo(28, -22, 28, -6)
          ..quadraticBezierTo(24, 4, 15, 6),
        Paint()
          ..color = cSombra.withValues(alpha: esBlanca ? 0.6 : 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawPath(
        petaloLat,
        Paint()
          ..color = cBorde
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeJoin = StrokeJoin.round,
      );

      canvas.restore();
    }

    // Petalo superior central con punta suave
    final petaloSup = Path()
      ..moveTo(0, -48)
      ..cubicTo(17, -36, 22, -16, 12, -4)
      ..lineTo(-12, -4)
      ..cubicTo(-22, -16, -17, -36, 0, -48)
      ..close();
    const rectSup = Rect.fromLTWH(-20, -48, 40, 44);
    canvas.drawPath(
      petaloSup,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[cClaro, cMedio],
        ).createShader(rectSup),
    );
    canvas.drawPath(
      petaloSup,
      Paint()
        ..color = cBorde
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round,
    );

    // Emblema corazon-cerebro en el petalo superior
    _dibujarEmblemaPetaloSuperior(
      canvas,
      colorTrazo: esBlanca
          ? const Color(0xFFD5CCE4)
          : _lavandaEmblema.withValues(alpha: 0.92),
    );
  }

  static void _dibujarEmblemaPetaloSuperior(
    Canvas canvas, {
    required Color colorTrazo,
  }) {
    final pincel = Paint()
      ..color = colorTrazo
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Nube simetrica estilo cerebro
    final nube = Path()
      ..moveTo(0, -33.5)
      ..cubicTo(-4.5, -36.5, -10, -33, -9, -28)
      ..cubicTo(-11, -24.5, -7.5, -20.5, -3.5, -21.5)
      ..lineTo(0, -19.5)
      ..lineTo(3.5, -21.5)
      ..cubicTo(7.5, -20.5, 11, -24.5, 9, -28)
      ..cubicTo(10, -33, 4.5, -36.5, 0, -33.5)
      ..close();
    canvas.drawPath(nube, pincel);

    // Corazoncito central
    _dibujarCorazon(
      canvas,
      centro: const Offset(0, -27.2),
      tamano: 3.4,
      color: Colors.transparent,
      contorno: colorTrazo,
      grosorContorno: 1.5,
    );
  }

  static void _dibujarRostro(
    Canvas canvas, {
    required PoseMascotaBloom pose,
    required bool esBlanca,
  }) {
    // Contorno facial ovalado con ligero corte de corazon en la frente
    final cara = Path()
      ..moveTo(0, -11.5)
      ..cubicTo(8, -17, 20.5, -11, 20.5, 0)
      ..cubicTo(20.5, 11.5, 11, 16.5, 0, 16.5)
      ..cubicTo(-11, 16.5, -20.5, 11.5, -20.5, 0)
      ..cubicTo(-20.5, -11, -8, -17, 0, -11.5)
      ..close();

    const rectCara = Rect.fromLTWH(-21, -16, 42, 33);
    canvas.drawPath(
      cara,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.15),
          radius: 0.9,
          colors: <Color>[Color(0xFFFFEFE4), _pielBase, _pielSombra],
          stops: <double>[0.0, 0.72, 1.0],
        ).createShader(rectCara),
    );
    canvas.drawPath(
      cara,
      Paint()
        ..color = esBlanca ? _blancoContorno : _moradoContorno
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Mejillas sonrosadas
    final pincelMejilla = Paint()..color = _mejilla.withValues(alpha: 0.52);
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(-12.5, 5.8),
        width: 7.2,
        height: 4.0,
      ),
      pincelMejilla,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(12.5, 5.8), width: 7.2, height: 4.0),
      pincelMejilla,
    );

    // Cejitas sutiles
    final pincelCeja = Paint()
      ..color = _ojoOscuro.withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      const Rect.fromLTWH(-12.5, -9.5, 6.5, 4),
      math.pi * 1.12,
      math.pi * 0.72,
      false,
      pincelCeja,
    );
    canvas.drawArc(
      const Rect.fromLTWH(6, -9.5, 6.5, 4),
      math.pi * 1.16,
      math.pi * 0.72,
      false,
      pincelCeja,
    );

    // Ojos segun la emocion de la pose
    if (pose == PoseMascotaBloom.sentadaRelajada) {
      // Ojos cerrados relajados (paz y descanso)
      final pincelParpado = Paint()
        ..color = _ojoOscuro
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        const Rect.fromLTWH(-12.5, -2.5, 7.5, 6),
        0.15,
        math.pi - 0.3,
        false,
        pincelParpado,
      );
      canvas.drawArc(
        const Rect.fromLTWH(5, -2.5, 7.5, 6),
        0.15,
        math.pi - 0.3,
        false,
        pincelParpado,
      );
    } else if (pose == PoseMascotaBloom.comiendoFeliz) {
      // Ojos sonrientes felices (^ ^)
      final pincelFeliz = Paint()
        ..color = _ojoOscuro
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        const Rect.fromLTWH(-12.5, -3.5, 7.8, 7),
        math.pi + 0.2,
        math.pi - 0.4,
        false,
        pincelFeliz,
      );
      canvas.drawArc(
        const Rect.fromLTWH(4.7, -3.5, 7.8, 7),
        math.pi + 0.2,
        math.pi - 0.4,
        false,
        pincelFeliz,
      );
    } else if (pose == PoseMascotaBloom.terapeutaConLentes) {
      // Ojos suaves + lentes redondos caracteristicos
      for (final x in const <double>[-8.2, 8.2]) {
        canvas.drawCircle(Offset(x, 0.2), 3.1, Paint()..color = _ojoOscuro);
        canvas.drawCircle(
          Offset(x - 1.0, -0.9),
          1.1,
          Paint()..color = Colors.white,
        );
        // Aro del lente
        canvas.drawCircle(
          Offset(x, 0.2),
          7.0,
          Paint()..color = Colors.white.withValues(alpha: 0.28),
        );
        canvas.drawCircle(
          Offset(x, 0.2),
          7.0,
          Paint()
            ..color = _lentesOscuro
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.1,
        );
      }
      // Puente central de lentes
      canvas.drawLine(
        const Offset(-1.2, 0.2),
        const Offset(1.2, 0.2),
        Paint()
          ..color = _lentesOscuro
          ..strokeWidth = 2.0,
      );
    } else {
      // Ojos brillantes grandes clasicos de PsicoBloom
      for (final x in const <double>[-8.4, 8.4]) {
        canvas.drawOval(
          Rect.fromCenter(center: Offset(x, 0.0), width: 7.4, height: 8.6),
          Paint()..color = _ojoOscuro,
        );
        // Brillo principal y secundario
        canvas.drawCircle(
          Offset(x - 1.6, -2.0),
          1.8,
          Paint()..color = Colors.white,
        );
        canvas.drawCircle(
          Offset(x + 1.6, 1.9),
          0.95,
          Paint()..color = Colors.white.withValues(alpha: 0.85),
        );
      }
    }

    // Boca
    if (pose == PoseMascotaBloom.explorandoMapa ||
        pose == PoseMascotaBloom.saludandoCalendario) {
      // Sonrisa abierta alegre
      final boca = Path()
        ..moveTo(-4.0, 6.2)
        ..quadraticBezierTo(0, 12.2, 4.0, 6.2)
        ..close();
      canvas.drawPath(boca, Paint()..color = const Color(0xFFD9657B));
      canvas.drawPath(
        boca,
        Paint()
          ..color = _ojoOscuro
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    } else {
      // Sonrisa calida sutil
      canvas.drawArc(
        const Rect.fromLTWH(-4.2, 4.4, 8.4, 5.2),
        0.2,
        math.pi - 0.4,
        false,
        Paint()
          ..color = _ojoOscuro
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  static void _dibujarBrazosYAccesorio(
    Canvas canvas, {
    required PoseMascotaBloom pose,
    required bool esBlanca,
  }) {
    final cBrazo = esBlanca ? _blancoPetalo : _moradoClaro;
    final cBorde = esBlanca ? _blancoContorno : _moradoContorno;

    void bracito(Offset inicio, Offset fin, {double grosor = 6.2}) {
      canvas.drawLine(
        inicio,
        fin,
        Paint()
          ..color = cBorde
          ..strokeWidth = grosor + 2.6
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        inicio,
        fin,
        Paint()
          ..color = cBrazo
          ..strokeWidth = grosor
          ..strokeCap = StrokeCap.round,
      );
    }

    switch (pose) {
      case PoseMascotaBloom.sentadaRelajada:
        bracito(const Offset(-15, 20), const Offset(-10, 29));
        bracito(const Offset(15, 20), const Offset(10, 29));

      case PoseMascotaBloom.sentadaCafe:
        // Brazos abrazando una taza calida de cafe con vapor
        bracito(const Offset(-15, 20), const Offset(-7, 25));
        bracito(const Offset(15, 20), const Offset(7, 25));
        final taza = RRect.fromRectAndCorners(
          const Rect.fromLTWH(-7.5, 19, 15, 13.5),
          topLeft: const Radius.circular(2.5),
          topRight: const Radius.circular(2.5),
          bottomLeft: const Radius.circular(5.5),
          bottomRight: const Radius.circular(5.5),
        );
        canvas.drawRRect(taza, Paint()..color = const Color(0xFFFFF7EE));
        canvas.drawRRect(
          taza,
          Paint()
            ..color = const Color(0xFF9E6B47)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
        // Asa de la taza
        canvas.drawArc(
          const Rect.fromLTWH(6.5, 21.5, 5.5, 7),
          -math.pi / 2,
          math.pi,
          false,
          Paint()
            ..color = const Color(0xFF9E6B47)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
        // Cafe y franja decorativa
        canvas.drawRect(
          const Rect.fromLTWH(-6, 23.5, 12, 3.2),
          Paint()..color = const Color(0xFFC98B5E),
        );
        // Vapor suave
        final vapor = Paint()
          ..color = const Color(0xFF9E6B47).withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          const Offset(-2.5, 15),
          const Offset(-1.5, 11.5),
          vapor,
        );
        canvas.drawLine(const Offset(2.5, 16), const Offset(3.5, 12.2), vapor);

      case PoseMascotaBloom.sosteniendoCuaderno:
        // Cuaderno minimalista sostenido al frente
        final cuaderno = RRect.fromRectAndRadius(
          const Rect.fromLTWH(-12.5, 16, 25, 19),
          const Radius.circular(3.5),
        );
        canvas.drawRRect(cuaderno, Paint()..color = const Color(0xFFE7F6EE));
        canvas.drawRRect(
          cuaderno,
          Paint()
            ..color = _hojaContorno
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
        // Lomo del cuaderno y lineas sutiles
        canvas.drawRRect(
          RRect.fromLTRBAndCorners(
            -12.5,
            16,
            -8.2,
            35,
            topLeft: const Radius.circular(3.5),
            bottomLeft: const Radius.circular(3.5),
          ),
          Paint()..color = _hojaMedia,
        );
        canvas.drawLine(
          const Offset(-4, 22),
          const Offset(8, 22),
          Paint()
            ..color = _hojaContorno.withValues(alpha: 0.45)
            ..strokeWidth = 1.4
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawLine(
          const Offset(-4, 27),
          const Offset(6, 27),
          Paint()
            ..color = _hojaContorno.withValues(alpha: 0.45)
            ..strokeWidth = 1.4
            ..strokeCap = StrokeCap.round,
        );
        bracito(const Offset(-16, 20), const Offset(-12, 25.5), grosor: 5.5);
        bracito(const Offset(16, 20), const Offset(12, 25.5), grosor: 5.5);

      case PoseMascotaBloom.comiendoFeliz:
        // Galleta/cupcake artesanal dorada con chispas y una mordida feliz
        bracito(const Offset(-15, 20), const Offset(-8.5, 22.5));
        bracito(const Offset(15, 20), const Offset(8.5, 22.5));
        const centroGalleta = Offset(0, 21.5);
        final galleta = Path()
          ..addOval(Rect.fromCircle(center: centroGalleta, radius: 9.2));
        // Mordida divertida en la esquina superior derecha
        final mordida = Path()
          ..addOval(
            Rect.fromCircle(center: const Offset(7.2, 15.2), radius: 4.0),
          );
        final formaFinal = Path.combine(
          PathOperation.difference,
          galleta,
          mordida,
        );
        canvas.drawPath(formaFinal, Paint()..color = const Color(0xFFE9AE66));
        canvas.drawPath(
          formaFinal,
          Paint()
            ..color = const Color(0xFF9F642B)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3,
        );
        // Chispas de chocolate
        for (final p in const <Offset>[
          Offset(-3.5, 19.5),
          Offset(1.8, 23.0),
          Offset(-1.5, 25.2),
          Offset(3.5, 19.8),
        ]) {
          canvas.drawCircle(p, 1.35, Paint()..color = const Color(0xFF6B3E1D));
        }
        // Chispitas de felicidad alrededor
        canvas.drawCircle(
          const Offset(13.5, 12.5),
          1.4,
          Paint()..color = const Color(0xFFF3B75E),
        );
        canvas.drawCircle(
          const Offset(16.5, 16.0),
          1.0,
          Paint()..color = const Color(0xFFF3B75E),
        );

      case PoseMascotaBloom.terapeutaConLentes:
        // Portapapeles calido + lapiz lila/menta (fiel al banner de Buscar)
        final tablero = RRect.fromRectAndRadius(
          const Rect.fromLTWH(2, 14, 17, 21),
          const Radius.circular(3.2),
        );
        canvas.save();
        canvas.translate(10, 24);
        canvas.rotate(0.14);
        canvas.translate(-10, -24);
        canvas.drawRRect(tablero, Paint()..color = const Color(0xFFB36355));
        canvas.drawRRect(
          tablero,
          Paint()
            ..color = const Color(0xFF7B3E34)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(6.5, 12, 8, 4),
            const Radius.circular(1.8),
          ),
          Paint()..color = const Color(0xFFD6CEC8),
        );
        canvas.restore();
        // Lapiz en la mano izquierda
        bracito(const Offset(-15, 21), const Offset(-4, 24.5), grosor: 5.5);
        canvas.drawLine(
          const Offset(-7, 17),
          const Offset(3, 25),
          Paint()
            ..color = _moradoBase
            ..strokeWidth = 3.0
            ..strokeCap = StrokeCap.round,
        );
        bracito(const Offset(16, 22), const Offset(14, 27), grosor: 5.5);

      case PoseMascotaBloom.explorandoMapa:
        // Mano izquierda alzada a la frente mirando al horizonte + derecha senalando
        bracito(const Offset(-16, 17), const Offset(-13, -6), grosor: 6.0);
        bracito(const Offset(16, 18), const Offset(28, 12), grosor: 6.0);

      case PoseMascotaBloom.saludandoCalendario:
        // Brazo izquierdo levantado saludando + derecho senalando al calendario
        bracito(const Offset(-16, 18), const Offset(-26, 7), grosor: 5.8);
        bracito(const Offset(16, 20), const Offset(27, 20), grosor: 5.8);

      case PoseMascotaBloom.sosteniendoSobre:
        // Sobre blanco sellado con corazon verde (fiel a Pendientes del paciente)
        final sobre = RRect.fromRectAndRadius(
          const Rect.fromLTWH(-14, 17.5, 28, 17.5),
          const Radius.circular(3.0),
        );
        canvas.drawRRect(sobre, Paint()..color = const Color(0xFFFDFCFF));
        canvas.drawRRect(
          sobre,
          Paint()
            ..color = _moradoContorno.withValues(alpha: 0.65)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3,
        );
        // Solapa triangular del sobre
        canvas.drawPath(
          Path()
            ..moveTo(-13.2, 18.2)
            ..lineTo(0, 27.5)
            ..lineTo(13.2, 18.2),
          Paint()
            ..color = _moradoContorno.withValues(alpha: 0.45)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
        _dibujarCorazon(
          canvas,
          centro: const Offset(0, 27.2),
          tamano: 4.5,
          color: _hojaMedia,
          contorno: _hojaContorno,
          grosorContorno: 1.0,
        );
        bracito(const Offset(-16, 21), const Offset(-12.5, 26), grosor: 5.4);
        bracito(const Offset(16, 21), const Offset(12.5, 26), grosor: 5.4);
    }
  }

  static void _dibujarCorazon(
    Canvas canvas, {
    required Offset centro,
    required double tamano,
    required Color color,
    Color? contorno,
    double grosorContorno = 1.2,
  }) {
    final p = Path()
      ..moveTo(centro.dx, centro.dy + tamano * 0.68)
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
        centro.dy + tamano * 0.68,
      )
      ..close();

    if (color.a > 0) {
      canvas.drawPath(p, Paint()..color = color);
    }
    if (contorno != null) {
      canvas.drawPath(
        p,
        Paint()
          ..color = contorno
          ..style = PaintingStyle.stroke
          ..strokeWidth = grosorContorno
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }
}
