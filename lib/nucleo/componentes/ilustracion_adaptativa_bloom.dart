import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tema/tema_psicobloom.dart';

/// Tipos de ilustraciones minimalistas sin mascota que se adaptan
/// dinamicamente a la paleta activa de PsicoBloom.
enum TipoIlustracionAdaptativa {
  pendientesVacio,
  confirmadasVacio,
  sinResultadosFiltros,
  agendaHorarios,
}

/// Ilustracion vectorial limpia y minimalista cuyos colores responden en tiempo
/// real a `PaletaPsicobloom` (Clasico, Verde pastel, Azul y blanco, Blanco y naranja).
class IlustracionAdaptativaBloom extends StatelessWidget {
  final TipoIlustracionAdaptativa tipo;
  final double alto;
  final double? ancho;
  final String? etiquetaSemantica;

  const IlustracionAdaptativaBloom({
    super.key,
    required this.tipo,
    this.alto = 160,
    this.ancho,
    this.etiquetaSemantica,
  });

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final anchoEfectivo = ancho ?? (alto * 1.32);

    final lienzo = SizedBox(
      width: anchoEfectivo,
      height: alto,
      child: CustomPaint(
        painter: _PintorIlustracionAdaptativa(tipo: tipo, paleta: paleta),
      ),
    );

    if (etiquetaSemantica == null || etiquetaSemantica!.trim().isEmpty) {
      return ExcludeSemantics(child: lienzo);
    }

    return Semantics(
      image: true,
      label: etiquetaSemantica,
      excludeSemantics: true,
      child: lienzo,
    );
  }
}

class _PintorIlustracionAdaptativa extends CustomPainter {
  final TipoIlustracionAdaptativa tipo;
  final PaletaPsicobloom paleta;

  const _PintorIlustracionAdaptativa({
    required this.tipo,
    required this.paleta,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Sistema de coordenadas normalizado 220 x 165 para escalar nitidamente
    // tanto en iconos compactos (38 px) como en estados vacios (168 px).
    const baseW = 220.0;
    const baseH = 165.0;
    final escala = math.min(size.width / baseW, size.height / baseH);
    final dx = (size.width - baseW * escala) / 2;
    final dy = (size.height - baseH * escala) / 2;

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(escala, escala);

    switch (tipo) {
      case TipoIlustracionAdaptativa.pendientesVacio:
        _dibujarPendientesVacio(canvas, baseW, baseH);
      case TipoIlustracionAdaptativa.confirmadasVacio:
        _dibujarConfirmadasVacio(canvas, baseW, baseH);
      case TipoIlustracionAdaptativa.sinResultadosFiltros:
        _dibujarSinResultadosFiltros(canvas, baseW, baseH);
      case TipoIlustracionAdaptativa.agendaHorarios:
        _dibujarAgendaHorarios(
          canvas,
          baseW,
          baseH,
          compacto: size.height < 64,
        );
    }

    canvas.restore();
  }

  Color get _acentoSuave =>
      Color.lerp(paleta.colorPrincipal, Colors.white, 0.34)!;
  Color get _acentoMuySuave =>
      Color.lerp(paleta.colorPrincipal, Colors.white, 0.72)!;
  Color get _secundarioSuave =>
      Color.lerp(paleta.colorSecundario, Colors.white, 0.45)!;

  void _dibujarHaloYBase(Canvas canvas, double w, double h) {
    final rectHalo = Rect.fromLTWH(24, 16, w - 48, h - 30);
    final pinturaHalo = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          paleta.colorLavanda.withValues(alpha: 0.78),
          paleta.colorMenta.withValues(alpha: 0.52),
        ],
      ).createShader(rectHalo);

    canvas.drawOval(rectHalo, pinturaHalo);

    final lineaBase = Paint()
      ..color = paleta.colorBorde.withValues(alpha: 0.85)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(26, h - 18), Offset(w - 26, h - 18), lineaBase);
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

  void _dibujarHojaSimple(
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
      Offset(0, -largo * 0.72),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  /// 1. Pendientes vacio: portapapeles minimalista con vistos + taza serena.
  void _dibujarPendientesVacio(Canvas canvas, double w, double h) {
    _dibujarHaloYBase(canvas, w, h);

    // Hojas minimalistas laterales
    _dibujarHojaSimple(
      canvas,
      Offset(46, h - 18),
      -0.38,
      34,
      10,
      _secundarioSuave,
    );
    _dibujarHojaSimple(
      canvas,
      Offset(56, h - 18),
      -0.12,
      24,
      7.5,
      _acentoSuave.withValues(alpha: 0.72),
    );
    _dibujarHojaSimple(
      canvas,
      Offset(172, h - 18),
      0.26,
      30,
      9,
      _acentoSuave.withValues(alpha: 0.65),
    );

    // Portapapeles principal
    final rectTablero = RRect.fromRectAndRadius(
      const Rect.fromLTWH(64, 28, 86, 114),
      const Radius.circular(14),
    );
    canvas.drawRRect(
      rectTablero.shift(const Offset(0, 4)),
      Paint()..color = paleta.colorPrincipal.withValues(alpha: 0.08),
    );
    canvas.drawRRect(rectTablero, Paint()..color = paleta.colorSuperficie);
    canvas.drawRRect(
      rectTablero,
      Paint()
        ..color = paleta.colorBorde
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // Clip superior del portapapeles
    final rectClip = RRect.fromRectAndRadius(
      const Rect.fromLTWH(90, 20, 34, 15),
      const Radius.circular(7),
    );
    canvas.drawRRect(rectClip, Paint()..color = paleta.colorPrincipal);

    // Filas del checklist
    for (var i = 0; i < 3; i++) {
      final y = 52.0 + i * 26.0;
      final rectFila = RRect.fromRectAndRadius(
        Rect.fromLTWH(75, y, 64, 18),
        const Radius.circular(6),
      );
      canvas.drawRRect(
        rectFila,
        Paint()..color = paleta.colorSuperficieElevada,
      );

      // Circulo check
      final centroCheck = Offset(85, y + 9);
      canvas.drawCircle(centroCheck, 5.2, Paint()..color = paleta.colorMenta);
      final check = Path()
        ..moveTo(centroCheck.dx - 2.4, centroCheck.dy)
        ..lineTo(centroCheck.dx - 0.6, centroCheck.dy + 2.0)
        ..lineTo(centroCheck.dx + 2.8, centroCheck.dy - 2.0);
      canvas.drawPath(
        check,
        Paint()
          ..color = paleta.colorExito
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

      // Linea de texto
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(96, y + 7, i == 1 ? 30 : 36, 4.2),
          const Radius.circular(3),
        ),
        Paint()..color = paleta.colorBorde,
      );
    }

    // Insignia de check completado
    const centroBadge = Offset(146, 36);
    canvas.drawCircle(centroBadge, 15, Paint()..color = paleta.colorSuperficie);
    canvas.drawCircle(centroBadge, 12.2, Paint()..color = paleta.colorExito);
    final paloma = Path()
      ..moveTo(centroBadge.dx - 5, centroBadge.dy + 0.5)
      ..lineTo(centroBadge.dx - 1.2, centroBadge.dy + 4.3)
      ..lineTo(centroBadge.dx + 5.5, centroBadge.dy - 3.6);
    canvas.drawPath(
      paloma,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Taza minimalista de descanso en el extremo derecho
    final rectTaza = RRect.fromRectAndCorners(
      Rect.fromLTWH(132, h - 46, 26, 28),
      bottomLeft: const Radius.circular(10),
      bottomRight: const Radius.circular(10),
      topLeft: const Radius.circular(4),
      topRight: const Radius.circular(4),
    );
    canvas.drawRRect(rectTaza, Paint()..color = _acentoSuave);
    canvas.drawArc(
      Rect.fromLTWH(153, h - 41, 11, 14),
      -math.pi / 2,
      math.pi,
      false,
      Paint()
        ..color = _acentoSuave
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );
    // Vapor suave sobre la taza
    final vapor = Paint()
      ..color = paleta.colorBorde
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(141, h - 52), Offset(141, h - 60), vapor);
    canvas.drawLine(Offset(149, h - 50), Offset(149, h - 57), vapor);

    _dibujarDestello(canvas, const Offset(48, 52), 5, _acentoSuave);
    _dibujarDestello(canvas, const Offset(174, 62), 4, _secundarioSuave);
  }

  /// 2. Confirmadas vacio: calendario limpio + sillon terapeutico minimalista + planta.
  void _dibujarConfirmadasVacio(Canvas canvas, double w, double h) {
    _dibujarHaloYBase(canvas, w, h);

    // Calendario en segundo plano
    final rectCal = RRect.fromRectAndRadius(
      const Rect.fromLTWH(56, 26, 86, 76),
      const Radius.circular(13),
    );
    canvas.drawRRect(rectCal, Paint()..color = paleta.colorSuperficie);
    canvas.drawRRect(
      rectCal,
      Paint()
        ..color = paleta.colorBorde
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Cabecera calendario
    final cabCal = RRect.fromRectAndCorners(
      const Rect.fromLTWH(56, 26, 86, 22),
      topLeft: const Radius.circular(13),
      topRight: const Radius.circular(13),
    );
    canvas.drawRRect(cabCal, Paint()..color = paleta.colorPrincipal);

    // Anillas del calendario
    for (final x in const <double>[76, 122]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 3, 20, 6, 14),
          const Radius.circular(3),
        ),
        Paint()..color = paleta.colorPrincipalOscuro,
      );
    }

    // Grilla minimalista de dias
    for (var fila = 0; fila < 3; fila++) {
      for (var col = 0; col < 4; col++) {
        final destacado = fila == 1 && col == 2;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(68.0 + col * 16.5, 56.0 + fila * 13.0, 11, 8.5),
            const Radius.circular(3),
          ),
          Paint()
            ..color = destacado
                ? paleta.colorExito.withValues(alpha: 0.78)
                : paleta.colorSuperficieElevada,
        );
      }
    }

    // Plantita minimalista a la izquierda
    final maceta = Path()
      ..moveTo(54, h - 42)
      ..lineTo(74, h - 42)
      ..lineTo(70, h - 18)
      ..lineTo(58, h - 18)
      ..close();
    canvas.drawPath(
      maceta,
      Paint()..color = Color.lerp(paleta.colorPrincipal, Colors.brown, 0.35)!,
    );
    _dibujarHojaSimple(
      canvas,
      Offset(64, h - 42),
      -0.45,
      22,
      7,
      paleta.colorSecundario,
    );
    _dibujarHojaSimple(
      canvas,
      Offset(64, h - 42),
      0.05,
      26,
      7.5,
      _secundarioSuave,
    );
    _dibujarHojaSimple(
      canvas,
      Offset(64, h - 42),
      0.52,
      20,
      6.5,
      paleta.colorSecundario,
    );

    // Sillon terapeutico minimalista en primer plano
    final patas = Paint()
      ..color = paleta.colorPrincipalOscuro.withValues(alpha: 0.75)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(102, h - 29), Offset(98, h - 18), patas);
    canvas.drawLine(Offset(152, h - 29), Offset(156, h - 18), patas);

    // Respaldo
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(96, h - 76, 62, 40),
        const Radius.circular(14),
      ),
      Paint()..color = paleta.colorPrincipal,
    );
    // Cojin suave central
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(112, h - 66, 30, 18),
        const Radius.circular(8),
      ),
      Paint()..color = paleta.colorLavanda,
    );
    // Asiento
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(92, h - 46, 70, 19),
        const Radius.circular(9),
      ),
      Paint()..color = _acentoSuave,
    );
    // Reposabrazos
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(88, h - 56, 13, 28),
        const Radius.circular(6.5),
      ),
      Paint()..color = paleta.colorPrincipalOscuro,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(153, h - 56, 13, 28),
        const Radius.circular(6.5),
      ),
      Paint()..color = paleta.colorPrincipalOscuro,
    );

    _dibujarHojaSimple(
      canvas,
      Offset(172, h - 18),
      0.22,
      26,
      7.5,
      _acentoSuave.withValues(alpha: 0.65),
    );
    _dibujarDestello(canvas, const Offset(158, 38), 5, _secundarioSuave);
    _dibujarDestello(canvas, const Offset(44, 62), 4, _acentoSuave);
  }

  /// 3. Sin resultados para filtros: tarjetas limpias + lupa minimalista.
  void _dibujarSinResultadosFiltros(Canvas canvas, double w, double h) {
    _dibujarHaloYBase(canvas, w, h);

    _dibujarHojaSimple(
      canvas,
      Offset(46, h - 18),
      -0.30,
      30,
      8.5,
      _acentoSuave.withValues(alpha: 0.65),
    );
    _dibujarHojaSimple(
      canvas,
      Offset(174, h - 18),
      0.28,
      28,
      8.5,
      _secundarioSuave,
    );

    // Tarjeta de lista detras de la lupa
    final rectTarjeta = RRect.fromRectAndRadius(
      const Rect.fromLTWH(56, 34, 98, 96),
      const Radius.circular(14),
    );
    canvas.drawRRect(rectTarjeta, Paint()..color = paleta.colorSuperficie);
    canvas.drawRRect(
      rectTarjeta,
      Paint()
        ..color = paleta.colorBorde
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // Pildoras de filtro internas
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(68, 48, 34, 12),
        const Radius.circular(6),
      ),
      Paint()..color = paleta.colorLavanda,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(108, 48, 32, 12),
        const Radius.circular(6),
      ),
      Paint()..color = paleta.colorMenta,
    );

    // Lineas de resultados vacios
    for (var i = 0; i < 3; i++) {
      final y = 74.0 + i * 16.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(68, y, i == 2 ? 42 : 66, 6),
          const Radius.circular(3),
        ),
        Paint()..color = paleta.colorSuperficieElevada,
      );
    }

    // Lupa minimalista superpuesta
    const centroLupa = Offset(138, 86);
    const radioLupa = 28.0;

    // Mango
    final pincelMango = Paint()
      ..color = paleta.colorPrincipalOscuro
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(centroLupa.dx + 20, centroLupa.dy + 20),
      Offset(centroLupa.dx + 40, centroLupa.dy + 40),
      pincelMango,
    );

    // Cristal y aro
    canvas.drawCircle(
      centroLupa,
      radioLupa,
      Paint()..color = paleta.colorSuperficie,
    );
    canvas.drawCircle(
      centroLupa,
      radioLupa - 4,
      Paint()..color = paleta.colorLavanda.withValues(alpha: 0.65),
    );
    canvas.drawCircle(
      centroLupa,
      radioLupa,
      Paint()
        ..color = paleta.colorPrincipal
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5,
    );

    // Reflejo limpio del cristal
    canvas.drawArc(
      Rect.fromCircle(center: centroLupa, radius: radioLupa - 10),
      -math.pi * 0.82,
      math.pi * 0.45,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );

    _dibujarDestello(canvas, const Offset(166, 44), 5, _acentoSuave);
    _dibujarDestello(canvas, const Offset(48, 54), 4, _secundarioSuave);
  }

  /// 4. Agenda de horarios: ventana de turnos + reloj con insignia "+".
  void _dibujarAgendaHorarios(
    Canvas canvas,
    double w,
    double h, {
    required bool compacto,
  }) {
    if (!compacto) {
      _dibujarHaloYBase(canvas, w, h);
      _dibujarHojaSimple(
        canvas,
        Offset(40, h - 18),
        -0.32,
        28,
        8,
        _acentoSuave.withValues(alpha: 0.72),
      );
      _dibujarHojaSimple(
        canvas,
        Offset(182, h - 18),
        0.28,
        28,
        8,
        _secundarioSuave,
      );
    }

    // Ventana de calendario semanal
    final rectVentana = RRect.fromRectAndRadius(
      const Rect.fromLTWH(46, 26, 114, 108),
      const Radius.circular(14),
    );
    canvas.drawRRect(
      rectVentana.shift(const Offset(0, 4)),
      Paint()..color = paleta.colorPrincipal.withValues(alpha: 0.09),
    );
    canvas.drawRRect(rectVentana, Paint()..color = paleta.colorSuperficie);
    canvas.drawRRect(
      rectVentana,
      Paint()
        ..color = paleta.colorBorde
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // Barra superior de ventana
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTWH(46, 26, 114, 22),
        topLeft: const Radius.circular(14),
        topRight: const Radius.circular(14),
      ),
      Paint()..color = paleta.colorPrincipal,
    );

    // Tres puntos decorativos
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(
        Offset(58.0 + i * 9.0, 37),
        2.6,
        Paint()..color = Colors.white.withValues(alpha: 0.85 - i * 0.2),
      );
    }

    // Tres columnas de bloques de horarios
    for (var col = 0; col < 3; col++) {
      final colX = 56.0 + col * 33.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(colX, 56, 26, 68),
          const Radius.circular(7),
        ),
        Paint()..color = paleta.colorSuperficieElevada,
      );

      for (var fila = 0; fila < 3; fila++) {
        if (col == 1 && fila == 2) continue;
        final esMenta = (col + fila).isEven;
        final y = 64.0 + fila * 19.0;
        final rectSlot = RRect.fromRectAndRadius(
          Rect.fromLTWH(colX + 3, y, 20, 13),
          const Radius.circular(4.5),
        );
        canvas.drawRRect(
          rectSlot,
          Paint()..color = esMenta ? paleta.colorMenta : paleta.colorLavanda,
        );
        canvas.drawRRect(
          rectSlot,
          Paint()
            ..color = esMenta
                ? paleta.colorSecundario.withValues(alpha: 0.55)
                : _acentoSuave.withValues(alpha: 0.65)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.1,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(colX + 7, y + 5, 12, 3),
            const Radius.circular(2),
          ),
          Paint()
            ..color = esMenta ? paleta.colorSecundario : paleta.colorPrincipal,
        );
      }
    }

    // Reloj minimalista en esquina inferior derecha
    const centroReloj = Offset(154, 110);
    const radioReloj = 25.0;
    canvas.drawCircle(
      centroReloj,
      radioReloj + 3.5,
      Paint()..color = paleta.colorSuperficie,
    );
    canvas.drawCircle(
      centroReloj,
      radioReloj,
      Paint()..color = paleta.colorSuperficie,
    );
    canvas.drawCircle(
      centroReloj,
      radioReloj,
      Paint()
        ..color = paleta.colorPrincipal
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5,
    );

    // Manecillas del reloj
    final manecillas = Paint()
      ..color = paleta.colorPrincipalOscuro
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      centroReloj,
      Offset(centroReloj.dx - 8, centroReloj.dy - 9),
      manecillas,
    );
    canvas.drawLine(
      centroReloj,
      Offset(centroReloj.dx + 11, centroReloj.dy - 5),
      manecillas,
    );
    canvas.drawCircle(centroReloj, 3.2, Paint()..color = paleta.colorPrincipal);

    // Insignia "+" en esquina superior derecha del reloj
    const centroMas = Offset(173, 88);
    canvas.drawCircle(centroMas, 12, Paint()..color = paleta.colorSuperficie);
    canvas.drawCircle(centroMas, 9.8, Paint()..color = paleta.colorSecundario);
    final signoMas = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(centroMas.dx - 4.5, centroMas.dy),
      Offset(centroMas.dx + 4.5, centroMas.dy),
      signoMas,
    );
    canvas.drawLine(
      Offset(centroMas.dx, centroMas.dy - 4.5),
      Offset(centroMas.dx, centroMas.dy + 4.5),
      signoMas,
    );

    if (!compacto) {
      _dibujarDestello(canvas, const Offset(170, 42), 5, _acentoMuySuave);
      _dibujarDestello(canvas, const Offset(36, 62), 4, _secundarioSuave);
    }
  }

  @override
  bool shouldRepaint(covariant _PintorIlustracionAdaptativa oldDelegate) {
    return oldDelegate.tipo != tipo || oldDelegate.paleta != paleta;
  }
}
