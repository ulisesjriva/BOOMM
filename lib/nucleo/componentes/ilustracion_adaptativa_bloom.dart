import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tema/tema_psicobloom.dart';

/// Tipos de ilustraciones adaptativas de PsicoBloom.
/// El escenario vectorial minimalista cambia sutilmente segun `PaletaPsicobloom`,
/// mientras la mascota oficial se muestra con su arte real fiel a la marca.
enum TipoIlustracionAdaptativa {
  pendientesVacio,
  confirmadasVacio,
  rechazadasVacio,
  canceladasVacio,
  sinResultadosFiltros,
  agendaHorarios,
  pacienteProximasVacio,
  pacientePendientesVacio,
}

/// Ilustracion hibrida minimalista: escenario vectorial adaptable al tema
/// combinado con la mascota real de PsicoBloom (PNG transparente fiel a la marca).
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

  static const double _baseW = 230.0;
  static const double _baseH = 165.0;

  ({String ruta, double left, double top, double width, double height})?
  _configMascotaReal() {
    switch (tipo) {
      case TipoIlustracionAdaptativa.pendientesVacio:
        return (
          ruta: 'assets/imagenes/mascota_sentada_relajada.png',
          left: 120,
          top: 63,
          width: 78,
          height: 86,
        );
      case TipoIlustracionAdaptativa.confirmadasVacio:
        return (
          ruta: 'assets/imagenes/mascota_tomando_cafe.png',
          left: 99,
          top: 43,
          width: 72,
          height: 82,
        );
      case TipoIlustracionAdaptativa.rechazadasVacio:
        return (
          ruta: 'assets/imagenes/mascota_con_cuaderno.png',
          left: 126,
          top: 59,
          width: 76,
          height: 88,
        );
      case TipoIlustracionAdaptativa.canceladasVacio:
        return (
          ruta: 'assets/imagenes/mascota_comiendo_feliz.png',
          left: 118,
          top: 63,
          width: 78,
          height: 86,
        );
      case TipoIlustracionAdaptativa.pacienteProximasVacio:
        return (
          ruta: 'assets/imagenes/mascota_saludando_citas.png',
          left: 42,
          top: 48,
          width: 82,
          height: 100,
        );
      case TipoIlustracionAdaptativa.pacientePendientesVacio:
        return (
          ruta: 'assets/imagenes/mascota_con_sobre.png',
          left: 48,
          top: 54,
          width: 92,
          height: 94,
        );
      case TipoIlustracionAdaptativa.sinResultadosFiltros:
      case TipoIlustracionAdaptativa.agendaHorarios:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final anchoEfectivo = ancho ?? (alto * 1.38);
    final mascota = _configMascotaReal();
    final esCompacto = alto < 64;

    final escena = SizedBox(
      width: anchoEfectivo,
      height: alto,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: _baseW,
          height: _baseH,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned.fill(
                child: CustomPaint(
                  painter: _PintorEscenarioAdaptativo(
                    tipo: tipo,
                    paleta: paleta,
                    compacto: esCompacto,
                  ),
                ),
              ),
              if (mascota != null)
                Positioned(
                  left: mascota.left,
                  top: mascota.top,
                  width: mascota.width,
                  height: mascota.height,
                  child: Image.asset(
                    mascota.ruta,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              if (tipo == TipoIlustracionAdaptativa.confirmadasVacio)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _PintorReposabrazosSofa(paleta: paleta),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    if (etiquetaSemantica == null || etiquetaSemantica!.trim().isEmpty) {
      return ExcludeSemantics(child: escena);
    }

    return Semantics(
      image: true,
      label: etiquetaSemantica,
      excludeSemantics: true,
      child: escena,
    );
  }
}

/// Dibuja el escenario vectorial minimalista que se adapta a `PaletaPsicobloom`
/// detras de la mascota real de PsicoBloom.
class _PintorEscenarioAdaptativo extends CustomPainter {
  final TipoIlustracionAdaptativa tipo;
  final PaletaPsicobloom paleta;
  final bool compacto;

  const _PintorEscenarioAdaptativo({
    required this.tipo,
    required this.paleta,
    required this.compacto,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    switch (tipo) {
      case TipoIlustracionAdaptativa.pendientesVacio:
        _dibujarPendientesVacio(canvas, w, h);
      case TipoIlustracionAdaptativa.confirmadasVacio:
        _dibujarConfirmadasVacio(canvas, w, h);
      case TipoIlustracionAdaptativa.rechazadasVacio:
        _dibujarRechazadasVacio(canvas, w, h);
      case TipoIlustracionAdaptativa.canceladasVacio:
        _dibujarCanceladasVacio(canvas, w, h);
      case TipoIlustracionAdaptativa.sinResultadosFiltros:
        _dibujarSinResultadosFiltros(canvas, w, h);
      case TipoIlustracionAdaptativa.agendaHorarios:
        _dibujarAgendaHorarios(canvas, w, h, compacto: compacto);
      case TipoIlustracionAdaptativa.pacienteProximasVacio:
        _dibujarPacienteProximasVacio(canvas, w, h);
      case TipoIlustracionAdaptativa.pacientePendientesVacio:
        _dibujarPacientePendientesVacio(canvas, w, h);
    }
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
          paleta.colorMenta.withValues(alpha: 0.50),
        ],
      ).createShader(rectHalo);

    canvas.drawOval(rectHalo, pinturaHalo);

    final lineaBase = Paint()
      ..color = paleta.colorBorde.withValues(alpha: 0.85)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(24, h - 18), Offset(w - 24, h - 18), lineaBase);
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

  void _dibujarMacetaMinimalista(Canvas canvas, Offset baseCentro) {
    final maceta = Path()
      ..moveTo(baseCentro.dx - 10, baseCentro.dy - 22)
      ..lineTo(baseCentro.dx + 10, baseCentro.dy - 22)
      ..lineTo(baseCentro.dx + 6.5, baseCentro.dy)
      ..lineTo(baseCentro.dx - 6.5, baseCentro.dy)
      ..close();
    canvas.drawPath(
      maceta,
      Paint()..color = Color.lerp(paleta.colorPrincipal, Colors.brown, 0.38)!,
    );
    _dibujarHojaSimple(
      canvas,
      Offset(baseCentro.dx, baseCentro.dy - 22),
      -0.44,
      20,
      6.5,
      paleta.colorSecundario,
    );
    _dibujarHojaSimple(
      canvas,
      Offset(baseCentro.dx, baseCentro.dy - 22),
      0.04,
      24,
      7.0,
      _secundarioSuave,
    );
    _dibujarHojaSimple(
      canvas,
      Offset(baseCentro.dx, baseCentro.dy - 22),
      0.48,
      19,
      6.0,
      paleta.colorSecundario,
    );
  }

  /// 1. Pendientes vacio (Profesional): portapapeles con vistos + cojin para la mascota relajada.
  void _dibujarPendientesVacio(Canvas canvas, double w, double h) {
    _dibujarHaloYBase(canvas, w, h);

    _dibujarHojaSimple(
      canvas,
      Offset(40, h - 18),
      -0.36,
      30,
      9,
      _secundarioSuave,
    );
    _dibujarHojaSimple(
      canvas,
      Offset(192, h - 18),
      0.28,
      28,
      8.5,
      _acentoSuave.withValues(alpha: 0.65),
    );

    final rectTablero = RRect.fromRectAndRadius(
      const Rect.fromLTWH(50, 28, 82, 114),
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

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(74, 20, 34, 14),
        const Radius.circular(7),
      ),
      Paint()..color = paleta.colorPrincipal,
    );

    for (var i = 0; i < 3; i++) {
      final y = 51.0 + i * 26.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(60, y, 62, 18),
          const Radius.circular(6),
        ),
        Paint()..color = paleta.colorSuperficieElevada,
      );
      final centroCheck = Offset(70, y + 9);
      canvas.drawCircle(centroCheck, 5.0, Paint()..color = paleta.colorMenta);
      final check = Path()
        ..moveTo(centroCheck.dx - 2.3, centroCheck.dy)
        ..lineTo(centroCheck.dx - 0.5, centroCheck.dy + 2.0)
        ..lineTo(centroCheck.dx + 2.6, centroCheck.dy - 2.0);
      canvas.drawPath(
        check,
        Paint()
          ..color = paleta.colorExito
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(80, y + 7, i == 1 ? 28 : 34, 4.2),
          const Radius.circular(3),
        ),
        Paint()..color = paleta.colorBorde,
      );
    }

    const centroBadge = Offset(128, 35);
    canvas.drawCircle(centroBadge, 14, Paint()..color = paleta.colorSuperficie);
    canvas.drawCircle(centroBadge, 11.4, Paint()..color = paleta.colorExito);
    final paloma = Path()
      ..moveTo(centroBadge.dx - 4.6, centroBadge.dy + 0.4)
      ..lineTo(centroBadge.dx - 1.0, centroBadge.dy + 4.0)
      ..lineTo(centroBadge.dx + 5.0, centroBadge.dy - 3.4);
    canvas.drawPath(
      paloma,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Sombra/cojin suave bajo la mascota sentada
    canvas.drawOval(
      Rect.fromCenter(center: Offset(159, h - 20), width: 52, height: 9),
      Paint()..color = paleta.colorLavanda,
    );

    _dibujarDestello(canvas, const Offset(42, 54), 4.5, _acentoSuave);
    _dibujarDestello(canvas, const Offset(182, 52), 4.2, _secundarioSuave);
  }

  /// 2. Confirmadas vacio (Profesional): calendario + plantita + sofa terapeutico
  /// donde se sienta la mascota real tomando cafe.
  void _dibujarConfirmadasVacio(Canvas canvas, double w, double h) {
    _dibujarHaloYBase(canvas, w, h);

    final rectCal = RRect.fromRectAndRadius(
      const Rect.fromLTWH(52, 22, 86, 74),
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
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTWH(52, 22, 86, 21),
        topLeft: const Radius.circular(13),
        topRight: const Radius.circular(13),
      ),
      Paint()..color = paleta.colorPrincipal,
    );
    for (final x in const <double>[72, 118]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 3, 16, 6, 13),
          const Radius.circular(3),
        ),
        Paint()..color = paleta.colorPrincipalOscuro,
      );
    }
    for (var fila = 0; fila < 3; fila++) {
      for (var col = 0; col < 4; col++) {
        final destacado = fila == 1 && col == 2;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(64.0 + col * 16.5, 51.0 + fila * 12.5, 11, 8.2),
            const Radius.circular(3),
          ),
          Paint()
            ..color = destacado
                ? paleta.colorExito.withValues(alpha: 0.78)
                : paleta.colorSuperficieElevada,
        );
      }
    }

    _dibujarMacetaMinimalista(canvas, Offset(58, h - 18));

    // Patas y respaldo del sofa (detras de la mascota)
    final patas = Paint()
      ..color = paleta.colorPrincipalOscuro.withValues(alpha: 0.78)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(102, h - 29), Offset(98, h - 18), patas);
    canvas.drawLine(Offset(168, h - 29), Offset(172, h - 18), patas);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(96, h - 86, 78, 50),
        const Radius.circular(16),
      ),
      Paint()..color = paleta.colorPrincipal,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(106, h - 77, 58, 28),
        const Radius.circular(10),
      ),
      Paint()..color = paleta.colorLavanda.withValues(alpha: 0.65),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(92, h - 46, 86, 20),
        const Radius.circular(10),
      ),
      Paint()..color = _acentoSuave,
    );

    _dibujarHojaSimple(
      canvas,
      Offset(192, h - 18),
      0.24,
      26,
      7.5,
      _acentoSuave.withValues(alpha: 0.65),
    );
    _dibujarDestello(canvas, const Offset(168, 34), 5, _secundarioSuave);
    _dibujarDestello(canvas, const Offset(40, 58), 4, _acentoSuave);
  }

  /// 3. Rechazadas vacio (Profesional): carpeta de archivo limpia + base para mascota con cuaderno.
  void _dibujarRechazadasVacio(Canvas canvas, double w, double h) {
    _dibujarHaloYBase(canvas, w, h);

    _dibujarHojaSimple(
      canvas,
      Offset(40, h - 18),
      -0.34,
      30,
      8.5,
      _secundarioSuave,
    );
    _dibujarHojaSimple(
      canvas,
      Offset(194, h - 18),
      0.26,
      28,
      8.0,
      _acentoSuave.withValues(alpha: 0.68),
    );

    final carpetaAtras = Path()
      ..moveTo(50, 54)
      ..quadraticBezierTo(50, 46, 58, 46)
      ..lineTo(82, 46)
      ..lineTo(90, 55)
      ..lineTo(124, 55)
      ..quadraticBezierTo(132, 55, 132, 63)
      ..lineTo(132, h - 19)
      ..lineTo(50, h - 19)
      ..close();
    canvas.drawPath(carpetaAtras, Paint()..color = paleta.colorPrincipal);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(59, 61, 64, 52),
        const Radius.circular(6),
      ),
      Paint()..color = paleta.colorSuperficie,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(68, 71, 34, 4.5),
        const Radius.circular(2.5),
      ),
      Paint()..color = paleta.colorBorde,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(68, 81, 46, 4.5),
        const Radius.circular(2.5),
      ),
      Paint()..color = paleta.colorSuperficieElevada,
    );

    final carpetaFrente = Path()
      ..moveTo(50, h - 19)
      ..lineTo(60, 86)
      ..quadraticBezierTo(62, 80, 68, 80)
      ..lineTo(98, 80)
      ..lineTo(105, 73)
      ..lineTo(133, 73)
      ..quadraticBezierTo(139, 73, 137, 79)
      ..lineTo(127, h - 19)
      ..close();
    canvas.drawPath(carpetaFrente, Paint()..color = _acentoSuave);

    const centroCheck = Offset(122, 129);
    canvas.drawCircle(
      centroCheck,
      13.5,
      Paint()..color = paleta.colorSuperficie,
    );
    canvas.drawCircle(centroCheck, 10.8, Paint()..color = paleta.colorExito);
    canvas.drawPath(
      Path()
        ..moveTo(centroCheck.dx - 4.4, centroCheck.dy + 0.3)
        ..lineTo(centroCheck.dx - 1.0, centroCheck.dy + 3.8)
        ..lineTo(centroCheck.dx + 4.8, centroCheck.dy - 3.2),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    _dibujarDestello(canvas, const Offset(60, 34), 4.5, _acentoSuave);
    _dibujarDestello(canvas, const Offset(154, 34), 5.0, _secundarioSuave);
  }

  /// 4. Canceladas vacio (Profesional): calendario + reloj + plantita + espacio para mascota comiendo feliz.
  void _dibujarCanceladasVacio(Canvas canvas, double w, double h) {
    _dibujarHaloYBase(canvas, w, h);

    const centroReloj = Offset(146, 44);
    canvas.drawCircle(centroReloj, 21, Paint()..color = _acentoSuave);
    canvas.drawCircle(centroReloj, 16, Paint()..color = paleta.colorSuperficie);
    final manecillas = Paint()
      ..color = paleta.colorPrincipalOscuro
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      centroReloj,
      Offset(centroReloj.dx, centroReloj.dy - 8.5),
      manecillas,
    );
    canvas.drawLine(
      centroReloj,
      Offset(centroReloj.dx + 7.5, centroReloj.dy - 3),
      manecillas,
    );
    canvas.drawCircle(centroReloj, 2.2, Paint()..color = paleta.colorPrincipal);

    final rectCal = RRect.fromRectAndRadius(
      const Rect.fromLTWH(62, 50, 86, 96),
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
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTWH(62, 50, 86, 20),
        topLeft: const Radius.circular(13),
        topRight: const Radius.circular(13),
      ),
      Paint()..color = paleta.colorPrincipal,
    );
    for (final x in const <double>[80, 130]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 3, 44, 6, 13),
          const Radius.circular(3),
        ),
        Paint()..color = paleta.colorPrincipalOscuro,
      );
    }
    for (var fila = 0; fila < 3; fila++) {
      for (var col = 0; col < 4; col++) {
        final destacado = fila == 1 && col == 2;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(73.0 + col * 16.5, 80.0 + fila * 14.0, 11, 9.5),
            const Radius.circular(3),
          ),
          Paint()
            ..color = destacado
                ? paleta.colorExito.withValues(alpha: 0.72)
                : paleta.colorSuperficieElevada,
        );
      }
    }

    _dibujarMacetaMinimalista(canvas, Offset(54, h - 18));

    _dibujarHojaSimple(
      canvas,
      Offset(194, h - 18),
      0.26,
      26,
      8.0,
      _acentoSuave.withValues(alpha: 0.65),
    );

    _dibujarDestello(canvas, const Offset(54, 38), 4.5, _secundarioSuave);
    _dibujarDestello(canvas, const Offset(182, 64), 4.5, _acentoSuave);
  }

  /// 5. Sin resultados para filtros: tarjetas limpias + lupa minimalista.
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
      Offset(184, h - 18),
      0.28,
      28,
      8.5,
      _secundarioSuave,
    );

    final rectTarjeta = RRect.fromRectAndRadius(
      const Rect.fromLTWH(60, 34, 98, 96),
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

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(72, 48, 34, 12),
        const Radius.circular(6),
      ),
      Paint()..color = paleta.colorLavanda,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(112, 48, 32, 12),
        const Radius.circular(6),
      ),
      Paint()..color = paleta.colorMenta,
    );

    for (var i = 0; i < 3; i++) {
      final y = 74.0 + i * 16.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(72, y, i == 2 ? 42 : 66, 6),
          const Radius.circular(3),
        ),
        Paint()..color = paleta.colorSuperficieElevada,
      );
    }

    const centroLupa = Offset(142, 86);
    const radioLupa = 28.0;
    canvas.drawLine(
      Offset(centroLupa.dx + 20, centroLupa.dy + 20),
      Offset(centroLupa.dx + 40, centroLupa.dy + 40),
      Paint()
        ..color = paleta.colorPrincipalOscuro
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round,
    );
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

    _dibujarDestello(canvas, const Offset(170, 44), 5, _acentoSuave);
    _dibujarDestello(canvas, const Offset(50, 54), 4, _secundarioSuave);
  }

  /// 6. Agenda de horarios: ventana de turnos + reloj con insignia "+".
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
        Offset(190, h - 18),
        0.28,
        28,
        8,
        _secundarioSuave,
      );
    }

    final rectVentana = RRect.fromRectAndRadius(
      const Rect.fromLTWH(50, 26, 114, 108),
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

    canvas.drawRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTWH(50, 26, 114, 22),
        topLeft: const Radius.circular(14),
        topRight: const Radius.circular(14),
      ),
      Paint()..color = paleta.colorPrincipal,
    );

    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(
        Offset(62.0 + i * 9.0, 37),
        2.6,
        Paint()..color = Colors.white.withValues(alpha: 0.85 - i * 0.2),
      );
    }

    for (var col = 0; col < 3; col++) {
      final colX = 60.0 + col * 33.0;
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

    const centroReloj = Offset(158, 110);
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

    const centroMas = Offset(177, 88);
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
      _dibujarDestello(canvas, const Offset(174, 42), 5, _acentoMuySuave);
      _dibujarDestello(canvas, const Offset(38, 62), 4, _secundarioSuave);
    }
  }

  /// 7. Proximas vacio (Paciente): escenario minimalista con calendario adaptativo
  /// para acompanar a la mascota real saludando.
  void _dibujarPacienteProximasVacio(Canvas canvas, double w, double h) {
    _dibujarHaloYBase(canvas, w, h);

    _dibujarHojaSimple(
      canvas,
      Offset(40, h - 18),
      -0.35,
      26,
      7.5,
      _secundarioSuave,
    );
    _dibujarHojaSimple(
      canvas,
      Offset(192, h - 18),
      0.28,
      26,
      7.5,
      _acentoSuave.withValues(alpha: 0.65),
    );

    final rectCal = RRect.fromRectAndRadius(
      const Rect.fromLTWH(116, 54, 68, 74),
      const Radius.circular(11),
    );
    canvas.drawRRect(
      rectCal.shift(const Offset(0, 3)),
      Paint()..color = paleta.colorPrincipal.withValues(alpha: 0.08),
    );
    canvas.drawRRect(rectCal, Paint()..color = paleta.colorSuperficie);
    canvas.drawRRect(
      rectCal,
      Paint()
        ..color = paleta.colorBorde
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTWH(116, 54, 68, 17),
        topLeft: const Radius.circular(11),
        topRight: const Radius.circular(11),
      ),
      Paint()..color = paleta.colorPrincipal,
    );
    for (final x in const <double>[129, 150, 171]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 2.2, 48, 4.4, 11),
          const Radius.circular(2.2),
        ),
        Paint()..color = paleta.colorPrincipalOscuro,
      );
    }
    for (var fila = 0; fila < 3; fila++) {
      for (var col = 0; col < 4; col++) {
        final destacado = fila == 1 && col == 2;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(125.0 + col * 13.0, 80.0 + fila * 13.0, 9.2, 8.2),
            const Radius.circular(2.5),
          ),
          Paint()
            ..color = destacado
                ? paleta.colorExito
                : paleta.colorSuperficieElevada,
        );
      }
    }

    _dibujarDestello(canvas, const Offset(50, 38), 4.5, _acentoSuave);
    _dibujarDestello(canvas, const Offset(176, 36), 5.0, _secundarioSuave);
  }

  /// 8. Pendientes vacio (Paciente): escenario minimalista con reloj de arena adaptativo
  /// junto a la mascota real sosteniendo su sobre sellado.
  void _dibujarPacientePendientesVacio(Canvas canvas, double w, double h) {
    _dibujarHaloYBase(canvas, w, h);

    _dibujarHojaSimple(
      canvas,
      Offset(42, h - 18),
      -0.34,
      28,
      8.0,
      _acentoSuave.withValues(alpha: 0.65),
    );
    _dibujarHojaSimple(
      canvas,
      Offset(190, h - 18),
      0.30,
      26,
      7.5,
      _secundarioSuave,
    );

    const relojX = 162.0;
    const relojTop = 82.0;
    const relojBot = 144.0;
    final vidrio = Path()
      ..moveTo(relojX - 13, relojTop + 5)
      ..lineTo(relojX + 13, relojTop + 5)
      ..quadraticBezierTo(relojX + 12, relojTop + 26, relojX + 2, relojTop + 31)
      ..quadraticBezierTo(relojX + 12, relojTop + 36, relojX + 13, relojBot - 5)
      ..lineTo(relojX - 13, relojBot - 5)
      ..quadraticBezierTo(relojX - 12, relojTop + 36, relojX - 2, relojTop + 31)
      ..quadraticBezierTo(relojX - 12, relojTop + 26, relojX - 13, relojTop + 5)
      ..close();
    canvas.drawPath(vidrio, Paint()..color = paleta.colorSuperficie);
    canvas.drawPath(
      vidrio,
      Paint()
        ..color = paleta.colorBorde
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    final arenaInf = Path()
      ..moveTo(relojX - 10, relojBot - 6)
      ..quadraticBezierTo(relojX, relojBot - 22, relojX + 10, relojBot - 6)
      ..close();
    canvas.drawPath(
      arenaInf,
      Paint()..color = paleta.colorSecundario.withValues(alpha: 0.68),
    );
    canvas.drawLine(
      const Offset(relojX, relojTop + 30),
      const Offset(relojX, relojBot - 14),
      Paint()
        ..color = paleta.colorSecundario.withValues(alpha: 0.55)
        ..strokeWidth = 1.3,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(relojX - 16, relojTop, 32, 6.5),
        const Radius.circular(3.2),
      ),
      Paint()..color = paleta.colorPrincipal,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(relojX - 16, relojBot - 6.5, 32, 6.5),
        const Radius.circular(3.2),
      ),
      Paint()..color = paleta.colorPrincipal,
    );

    _dibujarDestello(canvas, const Offset(50, 42), 4.5, _secundarioSuave);
    _dibujarDestello(canvas, const Offset(166, 44), 5.0, _acentoSuave);
  }

  @override
  bool shouldRepaint(covariant _PintorEscenarioAdaptativo oldDelegate) {
    return oldDelegate.tipo != tipo ||
        oldDelegate.paleta != paleta ||
        oldDelegate.compacto != compacto;
  }
}

/// Dibuja los reposabrazos frontales del sofa sobre los bordes inferiores
/// para que la mascota real luzca comodamente sentada dentro del sillon.
class _PintorReposabrazosSofa extends CustomPainter {
  final PaletaPsicobloom paleta;

  const _PintorReposabrazosSofa({required this.paleta});

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final pintura = Paint()..color = paleta.colorPrincipalOscuro;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(88, h - 57, 14, 29),
        const Radius.circular(7),
      ),
      pintura,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(168, h - 57, 14, 29),
        const Radius.circular(7),
      ),
      pintura,
    );
  }

  @override
  bool shouldRepaint(covariant _PintorReposabrazosSofa oldDelegate) =>
      oldDelegate.paleta != paleta;
}
