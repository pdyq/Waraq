import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/adaptive.dart';
import '../../app/numerals.dart';
import '../../l10n/app_localizations.dart';

/// A zoomed ruler-style page scrubber: ticks scroll under a fixed centre needle,
/// only the pages in view are drawn, and a fling glides to a stop before the
/// jump is committed. Always reads right-to-left like the mushaf itself.
class PageScrubber extends StatefulWidget {
  const PageScrubber({
    super.key,
    required this.page,
    required this.onCommit,
    required this.color,
    this.min = 1,
    this.max = 604,
    this.step = 1,
  });

  final int page;
  final ValueChanged<int> onCommit;
  final Color color;
  final int min;
  final int max;

  /// Pages covered by one notch. Two-page spreads scrub [step] pages at a time.
  final int step;

  @override
  State<PageScrubber> createState() => _PageScrubberState();
}

class _PageScrubberState extends State<PageScrubber>
    with SingleTickerProviderStateMixin {
  static const _pxPerPage = 16.0;

  late double _value = widget.page.clamp(widget.min, widget.max).toDouble();
  late final AnimationController _fling = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );
  Tween<double>? _flingTween;
  bool _dragging = false;
  int? _lastTick;

  @override
  void initState() {
    super.initState();
    _fling.addListener(_onFlingTick);
    _fling.addStatusListener(_onFlingStatus);
  }

  @override
  void didUpdateWidget(covariant PageScrubber oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Deliberately no re-sync from `widget.page` while the rail is open: after a
    // committed jump the page changes, and re-centring the rail then repaints it
    // under the finger, which read as choppy. The rail is remounted fresh the
    // next time the scrubber opens.
  }

  @override
  void dispose() {
    _fling.dispose();
    super.dispose();
  }

  void _onFlingTick() {
    final tween = _flingTween;
    if (tween == null) return;
    setState(() => _value = _clamp(tween.transform(_fling.value)));
  }

  void _onFlingStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _commit();
  }

  double _clamp(double value) =>
      value.clamp(widget.min.toDouble(), widget.max.toDouble());

  void _beginDrag() {
    _dragging = true;
    _lastTick = _tickOf(_value);
    if (_fling.isAnimating) _fling.stop();
  }

  void _dragBy(double dx) {
    // The ruler is a strip read right-to-left (page 1 at the right edge), so it
    // moves with the finger: dragging right reveals larger pages.
    final delta = dx / _pxPerPage * widget.step;
    if (delta == 0) return;
    final next = _clamp(_value + delta);
    final tick = _tickOf(next);
    if (tick != _lastTick) {
      _lastTick = tick;
      HapticFeedback.selectionClick();
    }
    setState(() => _value = next);
  }

  void _endDrag(double? velocity) {
    _dragging = false;
    final glide = ((velocity ?? 0) / _pxPerPage * widget.step) * 0.16;
    final target = _clamp(_value + glide);
    if (reduceMotionOf(context) || (target - _value).abs() < 0.6) {
      _commit();
      return;
    }
    _flingTween = Tween<double>(begin: _value, end: target);
    _fling.forward(from: 0);
  }

  int get _step => widget.step.clamp(1, 2);

  int _tickOf(double value) => ((value - widget.min) / _step).round();

  int _snap(int page) {
    final step = _step;
    final clamped = page.clamp(widget.min, widget.max);
    return widget.min + ((clamped - widget.min) ~/ step) * step;
  }

  void _commit() {
    _lastTick = null;
    HapticFeedback.mediumImpact();
    widget.onCommit(_snap(_value.round()));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      label: l10n.page,
      value: localizeNumerals(context, '${_snap(_value.round())}'),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final halfSpan = (width / 2) / _pxPerPage;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (_) => setState(_beginDrag),
            onHorizontalDragUpdate: (details) => _dragBy(details.delta.dx),
            onHorizontalDragEnd: (details) =>
                _endDrag(details.primaryVelocity),
            onHorizontalDragCancel: () => _endDrag(null),
            child: CustomPaint(
              painter: _RulerPainter(
                value: _value,
                min: widget.min,
                max: widget.max,
                halfSpan: halfSpan,
                step: _step,
                color: widget.color,
                active: _dragging || _fling.isAnimating,
                style: NumeralScope.of(context),
              ),
              child: const SizedBox.expand(),
            ),
          );
        },
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  _RulerPainter({
    required this.value,
    required this.min,
    required this.max,
    required this.halfSpan,
    required this.step,
    required this.color,
    required this.active,
    required this.style,
  });

  final double value;
  final int min;
  final int max;
  final double halfSpan;
  final int step;
  final Color color;
  final bool active;
  final NumeralStyle style;

  static const _valueHeight = 26.0;
  static const _rulerBaseline = 64.0;
  static const _labelsTop = 72.0;
  static const _pxPerPage = 16.0;

  int _snap(double page) {
    final clamped = page.round().clamp(min, max);
    return min + ((clamped - min) ~/ step) * step;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final center = w / 2;
    if (w <= 0) return;

    // x decreases as the page number grows (right-to-left reading order).
    double xFor(double page) => center - (page - value) * _pxPerPage;

    final tick = Paint()..strokeCap = StrokeCap.round;
    final firstPage = min +
        (((value - halfSpan - min) / step).floor() * step);
    final lastPage =
        min + (((value + halfSpan - min) / step).ceil() * step);
    for (var page = firstPage; page <= lastPage; page += step) {
      if (page < min || page > max) continue;
      final x = xFor(page.toDouble());
      if (x < -2 || x > w + 2) continue;
      // Anchor the heavy marks to absolute page numbers (every 5 pages, or
      // every 5 spreads), so they stay put while the rail scrolls.
      final major = ((page - min) ~/ step) % 5 == 0;
      tick
        ..color = color.withValues(alpha: major ? 0.7 : 0.26)
        ..strokeWidth = major ? 1.5 : 1;
      final tickHeight = major ? 18.0 : 8.0;
      canvas.drawLine(
        Offset(x, _rulerBaseline - tickHeight),
        Offset(x, _rulerBaseline),
        tick,
      );
    }

    // Fixed centre needle with a value readout above it.
    final needle = Paint()
      ..color = color.withValues(alpha: active ? 1 : 0.9)
      ..strokeWidth = active ? 2.4 : 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(center, _valueHeight),
      Offset(center, _rulerBaseline + 4),
      needle,
    );

    _text(
      canvas,
      convertNumerals('${_snap(value)}', style),
      center,
      w,
      16,
      color.withValues(alpha: 0.95),
      fontSize: 16,
      align: _TextAlignX.center,
      top: 0,
    );

    final labelColor = color.withValues(alpha: 0.55);
    _text(canvas, convertNumerals('${_snap(value + halfSpan)}', style), 10, w, 12, labelColor,
        align: _TextAlignX.left, top: _labelsTop);
    _text(canvas, convertNumerals('${_snap(value)}', style), center, w, 12, labelColor,
        align: _TextAlignX.center, top: _labelsTop);
    _text(canvas, convertNumerals('${_snap(value - halfSpan)}', style), w - 10, w, 12, labelColor,
        align: _TextAlignX.right, top: _labelsTop);
  }

  void _text(
    Canvas canvas,
    String text,
    double x,
    double width,
    double fallbackSize,
    Color textColor, {
    required _TextAlignX align,
    required double top,
    double? fontSize,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: textColor,
          fontSize: fontSize ?? fallbackSize,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = (switch (align) {
      _TextAlignX.left => x,
      _TextAlignX.center =>
        (x - painter.width / 2).clamp(0.0, math.max(0.0, width - painter.width)),
      _TextAlignX.right => (x - painter.width).clamp(0.0, math.max(0.0, width - painter.width)),
    }).toDouble();
    painter.paint(canvas, Offset(dx, top));
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.value != value ||
      old.min != min ||
      old.max != max ||
      old.halfSpan != halfSpan ||
      old.step != step ||
      old.color != color ||
      old.active != active ||
      old.style != style;
}

enum _TextAlignX { left, center, right }
