import 'package:flutter/material.dart';

import '../content/grammar.dart';

/// Paints one Arabic word with its root letters and attached particles in
/// different colours.
///
/// Flutter shapes each [TextSpan] run separately, which breaks the joining of
/// Arabic letters. This widget instead shapes the whole word once and repaints
/// it clipped to the boxes of the runs that need another colour, so every
/// letter keeps its connected form.
class ColouredWord extends StatelessWidget {
  const ColouredWord({
    super.key,
    required this.text,
    this.pattern,
    this.surface,
    required this.style,
    required this.baseColor,
    required this.rootColor,
    required this.affixColor,
    this.particleColor,
    this.standaloneParticle = false,
  });

  final String text;
  final String? pattern;
  final String? surface;
  final TextStyle style;
  final Color baseColor;
  final Color rootColor;
  final Color affixColor;
  final Color? particleColor;
  final bool standaloneParticle;

  @override
  Widget build(BuildContext context) {
    final parts = splitWordParts(
      text,
      pattern,
      surface,
      standaloneParticle: standaloneParticle,
    );
    if (parts == null) {
      return Text(
        text,
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
        style: style,
      );
    }
    final scaler = MediaQuery.textScalerOf(context);
    final base = _layout(text, style.copyWith(color: baseColor), scaler);
    final root = _layout(text, style.copyWith(color: rootColor), scaler);
    final affix = _layout(text, style.copyWith(color: affixColor), scaler);
    final particle = _layout(
      text,
      style.copyWith(color: particleColor ?? affixColor),
      scaler,
    );
    final clips = <(WordPartKind, List<Rect>)>[];
    var offset = 0;
    for (final part in parts) {
      final end = offset + part.text.length;
      if (part.kind != WordPartKind.stem) {
        final boxes = base.getBoxesForSelection(
          TextSelection(baseOffset: offset, extentOffset: end),
        );
        if (boxes.isNotEmpty) {
          clips.add((part.kind, [for (final box in boxes) box.toRect()]));
        }
      }
      offset = end;
    }
    return Align(
      alignment: Alignment.center,
      widthFactor: 1,
      heightFactor: 1,
      child: CustomPaint(
        size: base.size,
        painter: _WordPainter(
          base: base,
          root: root,
          affix: affix,
          particle: particle,
          clips: clips,
        ),
      ),
    );
  }

  static TextPainter _layout(String text, TextStyle style, TextScaler scaler) {
    return TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.rtl,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
  }
}

class _WordPainter extends CustomPainter {
  const _WordPainter({
    required this.base,
    required this.root,
    required this.affix,
    required this.particle,
    required this.clips,
  });

  final TextPainter base;
  final TextPainter root;
  final TextPainter affix;
  final TextPainter particle;
  final List<(WordPartKind, List<Rect>)> clips;

  @override
  void paint(Canvas canvas, Size size) {
    base.paint(canvas, Offset.zero);
    for (final (kind, rects) in clips) {
      final path = Path();
      for (final rect in rects) {
        path.addRect(rect.inflate(0.5));
      }
      canvas.save();
      canvas.clipPath(path);
      final painter = switch (kind) {
        WordPartKind.root => root,
        WordPartKind.particle => particle,
        _ => affix,
      };
      painter.paint(canvas, Offset.zero);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_WordPainter oldDelegate) =>
      !identical(oldDelegate.base, base) ||
      oldDelegate.clips.length != clips.length ||
      oldDelegate.root.text?.style?.color != root.text?.style?.color ||
      oldDelegate.affix.text?.style?.color != affix.text?.style?.color ||
      oldDelegate.particle.text?.style?.color != particle.text?.style?.color;
}
