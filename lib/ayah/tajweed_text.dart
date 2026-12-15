import 'package:flutter/material.dart';

import '../content/tajweed.dart';

/// Paints a whole ayah once and clips coloured overlays to the rects of each
/// tajweed span. Shaping the whole ayah as one run keeps cursive letter joins
/// intact across coloured boundaries.
class TajweedText extends StatelessWidget {
  const TajweedText({
    super.key,
    required this.ayah,
    required this.style,
    required this.colorOfRule,
    this.textAlign = TextAlign.center,
  });

  final TajweedAyah ayah;
  final TextStyle style;
  final Color Function(String rule) colorOfRule;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final baseColor = style.color ??
        DefaultTextStyle.of(context).style.color ??
        Theme.of(context).colorScheme.onSurface;
    final baseStyle = style.copyWith(color: baseColor);
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth =
            constraints.hasBoundedWidth ? constraints.maxWidth : double.infinity;
        final base = _layout(ayah.text, baseStyle, scaler, maxWidth);
        final rectsByColor = <Color, List<Rect>>{};
        for (final span in ayah.spans) {
          final color = colorOfRule(span.rule);
          if (color == baseColor) continue;
          final boxes = base.getBoxesForSelection(
            TextSelection(baseOffset: span.start, extentOffset: span.end),
          );
          if (boxes.isEmpty) continue;
          rectsByColor.putIfAbsent(color, () => []).addAll(
                [for (final box in boxes) box.toRect().inflate(0.5)],
              );
        }
        final layers = <Color, TextPainter>{
          for (final color in rectsByColor.keys)
            color: _layout(
              ayah.text,
              baseStyle.copyWith(color: color),
              scaler,
              maxWidth,
            ),
        };
        return Align(
          alignment: Alignment.center,
          child: CustomPaint(
            size: base.size,
            painter: _TajweedPainter(
              base: base,
              layers: layers,
              rects: rectsByColor,
            ),
          ),
        );
      },
    );
  }

  TextPainter _layout(
    String text,
    TextStyle style,
    TextScaler scaler,
    double maxWidth,
  ) {
    return TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.rtl,
      textAlign: textAlign,
      textScaler: scaler,
      maxLines: null,
    )..layout(maxWidth: maxWidth);
  }
}

class _TajweedPainter extends CustomPainter {
  const _TajweedPainter({
    required this.base,
    required this.layers,
    required this.rects,
  });

  final TextPainter base;
  final Map<Color, TextPainter> layers;
  final Map<Color, List<Rect>> rects;

  @override
  void paint(Canvas canvas, Size size) {
    base.paint(canvas, Offset.zero);
    for (final entry in layers.entries) {
      final boxes = rects[entry.key];
      if (boxes == null || boxes.isEmpty) continue;
      final path = Path();
      for (final rect in boxes) {
        path.addRect(rect);
      }
      canvas.save();
      canvas.clipPath(path);
      entry.value.paint(canvas, Offset.zero);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_TajweedPainter oldDelegate) =>
      !identical(oldDelegate.base, base) ||
      oldDelegate.layers.length != layers.length ||
      oldDelegate.rects.length != rects.length;
}
