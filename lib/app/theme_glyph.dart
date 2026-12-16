import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Small abstract glyphs for the four reading themes.
enum ThemeGlyph { sun, sunset, moonHorizon, moon }

class ThemeGlyphIcon extends StatelessWidget {
  const ThemeGlyphIcon({
    super.key,
    required this.glyph,
    this.size = 18,
    this.color,
  });

  final ThemeGlyph glyph;
  final double size;
  final Color? color;

  static Color defaultColor(ThemeGlyph glyph) => switch (glyph) {
        ThemeGlyph.sun => const Color(0xFFE0A020),
        ThemeGlyph.sunset => const Color(0xFFD97745),
        ThemeGlyph.moonHorizon => const Color(0xFFD6B46A),
        ThemeGlyph.moon => const Color(0xFF9FB4FF),
      };

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _ThemeGlyphPainter(
        glyph: glyph,
        color: color ?? defaultColor(glyph),
      ),
    );
  }
}

class _ThemeGlyphPainter extends CustomPainter {
  const _ThemeGlyphPainter({required this.glyph, required this.color});

  final ThemeGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 18.0;
    canvas.save();
    canvas.scale(scale);
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    switch (glyph) {
      case ThemeGlyph.sun:
        _paintSun(canvas, fill, stroke);
      case ThemeGlyph.sunset:
        _paintSunset(canvas, fill, stroke);
      case ThemeGlyph.moonHorizon:
        _paintMoonHorizon(canvas, fill, stroke);
      case ThemeGlyph.moon:
        _paintMoon(canvas, fill, stroke);
    }
    canvas.restore();
  }

  void _paintSun(Canvas canvas, Paint fill, Paint stroke) {
    const center = Offset(9, 9);
    canvas.drawCircle(center, 2.9, fill);
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + direction * 4.9,
        center + direction * 7.0,
        stroke,
      );
    }
  }

  void _paintSunset(Canvas canvas, Paint fill, Paint stroke) {
    const center = Offset(9, 12.4);
    const radius = 3.5;
    canvas.drawLine(const Offset(2, 13), const Offset(16, 13), stroke);
    final half = Path()
      ..moveTo(center.dx - radius, center.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: radius),
        math.pi,
        math.pi,
        false,
      )
      ..close();
    canvas.drawPath(half, fill);
    for (final angle in [-math.pi / 2, -math.pi * 0.74, -math.pi * 0.26]) {
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + direction * (radius + 1.5),
        center + direction * (radius + 3.2),
        stroke,
      );
    }
  }

  void _paintMoonHorizon(Canvas canvas, Paint fill, Paint stroke) {
    canvas.drawLine(const Offset(2, 13), const Offset(16, 13), stroke);
    final outer = Path()
      ..addOval(Rect.fromCircle(center: const Offset(9.2, 8), radius: 4.5));
    final cut = Path()
      ..addOval(Rect.fromCircle(center: const Offset(11.5, 6.7), radius: 3.8));
    final crescent = Path.combine(PathOperation.difference, outer, cut);
    canvas.drawPath(crescent, fill);
  }

  void _paintMoon(Canvas canvas, Paint fill, Paint stroke) {
    canvas.drawCircle(const Offset(8.1, 9.7), 4.2, fill);
    const sparkle = Offset(13.7, 4.4);
    final spark = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      sparkle.translate(0, -2.1),
      sparkle.translate(0, 2.1),
      spark,
    );
    canvas.drawLine(
      sparkle.translate(-2.1, 0),
      sparkle.translate(2.1, 0),
      spark,
    );
    canvas.drawCircle(const Offset(4.7, 4.7), 0.8, fill);
    canvas.drawCircle(const Offset(15.1, 11.9), 0.65, fill);
  }

  @override
  bool shouldRepaint(_ThemeGlyphPainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
}
