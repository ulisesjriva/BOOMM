import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tema/tema_psicobloom.dart';
import 'mascota_vectorial_bloom.dart';

/// Tipos de ilustraciones vectoriales adaptativas de PsicoBloom.
/// El escenario minimalista cambia sutilmente segun `PaletaPsicobloom`,
/// mientras la mascota conserva siempre sus colores de marca originales.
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

/// Ilustracion vectorial limpia y minimalista cuyos colores de escenario
/// responden en tiempo real a `PaletaPsicobloom` y mantienen fiel la mascota.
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
    final anchoEfectivo = ancho ?? (alto * 1.38);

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
    const baseW = 230.0;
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
      case TipoIlustracionAdaptativa.rechazadasVacio:
        _dibujarRechazadasVacio(canvas, baseW, baseH);
      case TipoIlustracionAdaptativa.canceladasVacio:
        _dibujarCanceladasVacio(canvas, baseW, baseH);
      case TipoIlustracionAdaptativa.sinResultadosFiltros:
        _dibujarSinResultadosFiltros(canvas, baseW, baseH);
      case TipoIlustracionAdaptativa.agendaHorarios:
        _dibujarAgendaHorarios(
          canvas,
          baseW,
          baseH,
          compacto: size.height < 64,
        );
      case TipoIlustracionAdaptativa.pacienteProximasVacio:
        _dibujarPacienteProximasVacio(canvas, baseW, baseH);
      case TipoIlustracionAdaptativa.pacientePendientesVacio:
        _dibujarPacientePendientesVacio(canvas, baseW, baseH);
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

  /// 1. Pendientes vacio (Profesional): portapapeles con vistos + mascota sentada y relajada.
  void _dibujarPendientesVacio(Canvas canvas, double w, double h) {
    _dibujarHaloYBase(canvas, w, h);

    _dibujarHojaSimple(
      canvas,
      Offset(42, h - 18),
      -0.36,
      30,
      9,
      _secundarioSuave,
    );
    _dibujarHojaSimple(
      canvas,
      Offset(188, h - 18),
      0.28,
      28,
      8.5,
      _acentoSuave.withValues(alpha: 0.65),
    );

    // Portapapeles minimalista a la izquierda
    final rectTablero = RRect.fromRectAndRadius(
      const Rect.fromLTWH(52, 28, 82, 114),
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
        const Rect.fromLTWH(76, 20, 34, 14),
        const Radius.circular(7),
      ),
      Paint()..color = paleta.colorPrincipal,
    );

    for (var i = 0; i < 3; i++) {
      final y = 51.0 + i * 26.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(62, y, 62, 18),
          const Radius.circular(6),
        ),
        Paint()..color = paleta.colorSuperficieElevada,
      );
      final centroCheck = Offset(72, y + 9);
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
          Rect.fromLTWH(82, y + 7, i == 1 ? 28 : 34, 4.2),
          const Radius.circular(3),
        ),
        Paint()..color = paleta.colorBorde,
      );
    }

    // Insignia check
    const centroBadge = Offset(130, 35);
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

    // Cojin suave bajo la mascota
    canvas.drawOval(
      Rect.fromCenter(center: Offset(154, h - 22), width: 46, height: 10),
      Paint()..color = paleta.colorLavanda,
    );

    // Mascota PsicoBloom sentada y relajada (colores fieles originales)
    MascotaVectorialBloom.dibujar(
      canvas,
      centro: Offset(154, h - 46),
      escala: 0.72,
      pose: PoseMascotaBloom.sentadaRelajada,
    );

    _dibujarDestello(canvas, const Offset(44, 54), 4.5, _acentoSuave);
    _dibujarDestello(canvas, const Offset(178, 56), 4, _secundarioSuave);
  }

  /// 2. Confirmadas vacio (Profesional): calendario + sillon + mascota sentada tomando cafe.
  void _dibujarConfirmadasVacio(Canvas canvas, double w, double h) {
    _dibujarHaloYBase(canvas, w, h);

    // Calendario en segundo plano
    final rectCal = RRect.fromRectAndRadius(
      const Rect.fromLTWH(54, 24, 86, 74),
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
        const Rect.fromLTWH(54, 24, 86, 21),
        topLeft: const Radius.circular(13),
        topRight: const Radius.circular(13),
      ),
      Paint()..color = paleta.colorPrincipal,
    );
    for (final x in const <double>[74, 120]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 3, 18, 6, 13),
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
            Rect.fromLTWH(66.0 + col * 16.5, 53.0 + fila * 12.5, 11, 8.2),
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
    _dibujarMacetaMinimalista(canvas, Offset(60, h - 18));

    // Sillon terapeutico (patas + respaldo detras de la mascota)
    final patas = Paint()
      ..color = paleta.colorPrincipalOscuro.withValues(alpha: 0.78)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(102, h - 29), Offset(98, h - 18), patas);
    canvas.drawLine(Offset(166, h - 29), Offset(170, h - 18), patas);

    // Respaldo amplio del sofa
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(96, h - 84, 76, 48),
        const Radius.circular(16),
      ),
      Paint()..color = paleta.colorPrincipal,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(106, h - 75, 56, 26),
        const Radius.circular(10),
      ),
      Paint()..color = paleta.colorLavanda.withValues(alpha: 0.65),
    );
    // Asiento base del sofa
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(92, h - 46, 84, 20),
        const Radius.circular(10),
      ),
      Paint()..color = _acentoSuave,
    );

    // Mascota PsicoBloom sentada en el sofa disfrutando su cafe
    MascotaVectorialBloom.dibujar(
      canvas,
      centro: Offset(134, h - 63),
      escala: 0.66,
      pose: PoseMascotaBloom.sentadaCafe,
      mostrarHojasTraseras: false,
    );

    // Reposabrazos frontales para integrar a la mascota dentro del sofa
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(88, h - 57, 14, 29),
        const Radius.circular(7),
      ),
      Paint()..color = paleta.colorPrincipalOscuro,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(166, h - 57, 14, 29),
        const Radius.circular(7),
      ),
      Paint()..color = paleta.colorPrincipalOscuro,
    );

    _dibujarHojaSimple(
      canvas,
      Offset(188, h - 18),
      0.24,
      26,
      7.5,
      _acentoSuave.withValues(alpha: 0.65),
    );
    _dibujarDestello(canvas, const Offset(164, 36), 5, _secundarioSuave);
    _dibujarDestello(canvas, const Offset(42, 60), 4, _acentoSuave);
  }

  /// 3. Rechazadas vacio (Profesional): carpeta de archivo limpia + mascota sosteniendo un cuaderno.
  void _dibujarRechazadasVacio(Canvas canvas, double w, double h) {
    _dibujarHaloYBase(canvas, w, h);

    _dibujarHojaSimple(
      canvas,
      Offset(42, h - 18),
      -0.34,
      30,
      8.5,
      _secundarioSuave,
    );
    _dibujarHojaSimple(
      canvas,
      Offset(190, h - 18),
      0.26,
      28,
      8.0,
      _acentoSuave.withValues(alpha: 0.68),
    );

    // Carpeta de archivo trasera (adaptada al tema)
    final carpetaAtras = Path()
      ..moveTo(52, 54)
      ..quadraticBezierTo(52, 46, 60, 46)
      ..lineTo(84, 46)
      ..lineTo(92, 55)
      ..lineTo(126, 55)
      ..quadraticBezierTo(134, 55, 134, 63)
      ..lineTo(134, h - 19)
      ..lineTo(52, h - 19)
      ..close();
    canvas.drawPath(carpetaAtras, Paint()..color = paleta.colorPrincipal);

    // Hoja asomando dentro de la carpeta
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(61, 61, 64, 52),
        const Radius.circular(6),
      ),
      Paint()..color = paleta.colorSuperficie,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(70, 71, 34, 4.5),
        const Radius.circular(2.5),
      ),
      Paint()..color = paleta.colorBorde,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(70, 81, 46, 4.5),
        const Radius.circular(2.5),
      ),
      Paint()..color = paleta.colorSuperficieElevada,
    );

    // Solapa frontal ligeramente inclinada
    final carpetaFrente = Path()
      ..moveTo(52, h - 19)
      ..lineTo(62, 86)
      ..quadraticBezierTo(64, 80, 70, 80)
      ..lineTo(100, 80)
      ..lineTo(107, 73)
      ..lineTo(135, 73)
      ..quadraticBezierTo(141, 73, 139, 79)
      ..lineTo(129, h - 19)
      ..close();
    canvas.drawPath(carpetaFrente, Paint()..color = _acentoSuave);

    // Insignia check verde
    const centroCheck = Offset(124, 129);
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

    // Mascota PsicoBloom sosteniendo un cuaderno (colores originales fieles)
    MascotaVectorialBloom.dibujar(
      canvas,
      centro: Offset(160, h - 49),
      escala: 0.74,
      pose: PoseMascotaBloom.sosteniendoCuaderno,
    );

    _dibujarDestello(canvas, const Offset(62, 34), 4.5, _acentoSuave);
    _dibujarDestello(canvas, const Offset(154, 34), 5.0, _secundarioSuave);
  }

  /// 4. Canceladas vacio (Profesional): calendario + reloj + mascota comiendo feliz.
  void _dibujarCanceladasVacio(Canvas canvas, double w, double h) {
    _dibujarHaloYBase(canvas, w, h);

    // Reloj minimalista superior derecho
    const centroReloj = Offset(146, 46);
    canvas.drawCircle(centroReloj, 22, Paint()..color = _acentoSuave);
    canvas.drawCircle(centroReloj, 17, Paint()..color = paleta.colorSuperficie);
    final manecillas = Paint()
      ..color = paleta.colorPrincipalOscuro
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      centroReloj,
      Offset(centroReloj.dx, centroReloj.dy - 9),
      manecillas,
    );
    canvas.drawLine(
      centroReloj,
      Offset(centroReloj.dx + 8, centroReloj.dy - 3),
      manecillas,
    );
    canvas.drawCircle(centroReloj, 2.2, Paint()..color = paleta.colorPrincipal);

    // Calendario limpio detras
    final rectCal = RRect.fromRectAndRadius(
      const Rect.fromLTWH(64, 52, 86, 94),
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
        const Rect.fromLTWH(64, 52, 86, 20),
        topLeft: const Radius.circular(13),
        topRight: const Radius.circular(13),
      ),
      Paint()..color = paleta.colorPrincipal,
    );
    for (final x in const <double>[82, 132]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 3, 46, 6, 13),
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
            Rect.fromLTWH(75.0 + col * 16.5, 82.0 + fila * 14.0, 11, 9.5),
            const Radius.circular(3),
          ),
          Paint()
            ..color = destacado
                ? paleta.colorExito.withValues(alpha: 0.72)
                : paleta.colorSuperficieElevada,
        );
      }
    }

    // Plantita minimalista a la izquierda
    _dibujarMacetaMinimalista(canvas, Offset(56, h - 18));

    // Hojitas derechas
    _dibujarHojaSimple(
      canvas,
      Offset(190, h - 18),
      0.26,
      26,
      8.0,
      _acentoSuave.withValues(alpha: 0.65),
    );

    // Mascota PsicoBloom comiendo feliz su galleta/bocadillo (creativa y tierna)
    MascotaVectorialBloom.dibujar(
      canvas,
      centro: Offset(154, h - 46),
      escala: 0.73,
      pose: PoseMascotaBloom.comiendoFeliz,
    );

    _dibujarDestello(canvas, const Offset(56, 40), 4.5, _secundarioSuave);
    _dibujarDestello(canvas, const Offset(180, 68), 4.5, _acentoSuave);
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
  /// + mascota PsicoBloom fiel saludando junto al calendario.
  void _dibujarPacienteProximasVacio(Canvas canvas, double w, double h) {
    _dibujarHaloYBase(canvas, w, h);

    _dibujarHojaSimple(
      canvas,
      Offset(44, h - 18),
      -0.35,
      26,
      7.5,
      _secundarioSuave,
    );
    _dibujarHojaSimple(
      canvas,
      Offset(188, h - 18),
      0.28,
      26,
      7.5,
      _acentoSuave.withValues(alpha: 0.65),
    );

    // Calendario minimalista adaptativo a la derecha
    final rectCal = RRect.fromRectAndRadius(
      const Rect.fromLTWH(112, 54, 68, 72),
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
        const Rect.fromLTWH(112, 54, 68, 17),
        topLeft: const Radius.circular(11),
        topRight: const Radius.circular(11),
      ),
      Paint()..color = paleta.colorPrincipal,
    );
    for (final x in const <double>[125, 146, 167]) {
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
            Rect.fromLTWH(121.0 + col * 13.0, 79.0 + fila * 13.0, 9.2, 8.2),
            const Radius.circular(2.5),
          ),
          Paint()
            ..color = destacado
                ? paleta.colorExito
                : paleta.colorSuperficieElevada,
        );
      }
    }

    // Mascota PsicoBloom fiel saludando junto al calendario
    MascotaVectorialBloom.dibujar(
      canvas,
      centro: Offset(86, h - 55),
      escala: 0.86,
      pose: PoseMascotaBloom.saludandoCalendario,
    );

    _dibujarDestello(canvas, const Offset(56, 40), 4.5, _acentoSuave);
    _dibujarDestello(canvas, const Offset(174, 38), 5.0, _secundarioSuave);
  }

  /// 8. Pendientes vacio (Paciente): escenario minimalista con reloj de arena adaptativo
  /// + mascota PsicoBloom fiel sentada sosteniendo su sobre con corazon verde.
  void _dibujarPacientePendientesVacio(Canvas canvas, double w, double h) {
    _dibujarHaloYBase(canvas, w, h);

    _dibujarHojaSimple(
      canvas,
      Offset(44, h - 18),
      -0.34,
      28,
      8.0,
      _acentoSuave.withValues(alpha: 0.65),
    );
    _dibujarHojaSimple(
      canvas,
      Offset(186, h - 18),
      0.30,
      26,
      7.5,
      _secundarioSuave,
    );

    // Reloj de arena minimalista a la derecha (tapa adaptada al tema)
    const relojX = 160.0;
    const relojTop = 84.0;
    const relojBot = 144.0;
    // Vidrio superior e inferior
    final vidrio = Path()
      ..moveTo(relojX - 13, relojTop + 5)
      ..lineTo(relojX + 13, relojTop + 5)
      ..quadraticBezierTo(relojX + 12, relojTop + 26, relojX + 2, relojTop + 30)
      ..quadraticBezierTo(relojX + 12, relojTop + 34, relojX + 13, relojBot - 5)
      ..lineTo(relojX - 13, relojBot - 5)
      ..quadraticBezierTo(relojX - 12, relojTop + 34, relojX - 2, relojTop + 30)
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
    // Arena menta suave
    final arenaInf = Path()
      ..moveTo(relojX - 10, relojBot - 6)
      ..quadraticBezierTo(relojX, relojBot - 22, relojX + 10, relojBot - 6)
      ..close();
    canvas.drawPath(
      arenaInf,
      Paint()..color = paleta.colorSecundario.withValues(alpha: 0.68),
    );
    canvas.drawLine(
      const Offset(relojX, relojTop + 29),
      const Offset(relojX, relojBot - 14),
      Paint()
        ..color = paleta.colorSecundario.withValues(alpha: 0.55)
        ..strokeWidth = 1.3,
    );
    // Tapas superior e inferior adaptadas al tema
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

    // Mascota PsicoBloom fiel sosteniendo el sobre con corazon verde
    MascotaVectorialBloom.dibujar(
      canvas,
      centro: Offset(98, h - 55),
      escala: 0.88,
      pose: PoseMascotaBloom.sosteniendoSobre,
    );

    _dibujarDestello(canvas, const Offset(56, 44), 4.5, _secundarioSuave);
    _dibujarDestello(canvas, const Offset(166, 46), 5.0, _acentoSuave);
  }

  @override
  bool shouldRepaint(covariant _PintorIlustracionAdaptativa oldDelegate) {
    return oldDelegate.tipo != tipo || oldDelegate.paleta != paleta;
  }
}
