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
