/// How much to magnify a page whose printed script is smaller than the rest of
/// the mushaf.
///
/// The KFGQPC pages for the first two surah openings are typeset on a coarser
/// line step at the same page scale, so their glyphs come out ~20% smaller than
/// every other page. We bring that step up to [targetLineStep], then clamp so the
/// page's widest ink still fits the viewport.
double normalizeZoomFactor({
  required double lineSpacing,
  required double inkWidth,
  required double viewportWidth,
  double targetLineStep = 35.8,
  double minFactor = 1.04,
  double maxFactor = 1.3,
}) {
  if (lineSpacing <= 0 || targetLineStep <= 0) return 1;
  var factor = targetLineStep / lineSpacing;
  if (inkWidth > 0 && viewportWidth > 0) {
    final allowed = (viewportWidth - 10) / inkWidth;
    if (allowed < factor) factor = allowed;
  }
  if (factor < minFactor) return 1;
  return factor > maxFactor ? maxFactor : factor;
}

/// A rectangle in the layout's viewport coordinates (the units `QvpLayout`
/// offsets and scales page units into, before the controller's fit/zoom).
class InkBounds {
  const InkBounds({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final double left, top, right, bottom;

  double get width => right - left;
  double get height => bottom - top;
  double get centerX => (left + right) / 2;
  double get centerY => (top + bottom) / 2;

  InkBounds union(InkBounds other) => InkBounds(
        left: left < other.left ? left : other.left,
        top: top < other.top ? top : other.top,
        right: right > other.right ? right : other.right,
        bottom: bottom > other.bottom ? bottom : other.bottom,
      );
}

/// The controller view that maps [bounds] (layout px) onto the centre of the
/// viewport at [scale].
///
/// The final widget position is `offset + scale * layout`, so putting the ink
/// centre at the viewport centre means `offset = viewportCentre - scale * centre`.
/// This centres the whole visible block — surah name and ayahs together — rather
/// than only the ayah lines.
({double scale, double offsetX, double offsetY}) centeredView({
  required double scale,
  required InkBounds bounds,
  required double viewportWidth,
  required double viewportHeight,
}) =>
    (
      scale: scale,
      offsetX: viewportWidth / 2 - scale * bounds.centerX,
      offsetY: viewportHeight / 2 - scale * bounds.centerY,
    );
