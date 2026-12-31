import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:forui/forui.dart';

import '../data/settings.dart';
import 'theme.dart';

/// The four Waraq paper themes expressed as a Forui theme. Forui owns the
/// component shapes, spacing, typography and interactions; the colours still
/// follow the selected mushaf paper.
FThemeData buildForuiTheme({
  required Brightness brightness,
  PaperTheme? paper,
  bool arabicUi = false,
  Color? accent,
}) {
  final scheme = waraqColorScheme(paper, brightness, accent: accent);
  final dark = brightness == Brightness.dark;
  final canvas = paperCanvas(paper, brightness);
  final label = scheme.onSurface;
  // Pure white selected buttons/switches glare in dark paper themes. Use a
  // raised foreground/background blend with light ink instead; light themes
  // use the ink label. System accent themes keep their blue primary.
  final primary = accent != null
      ? scheme.primary
      : (dark
          ? Color.alphaBlend(
              label.withValues(alpha: 0.16),
              scheme.surfaceContainerHighest,
            )
          : label);
  final onPrimary = accent != null
      ? scheme.onPrimary
      : (dark ? label : Colors.white);
  final border = Color.alphaBlend(
    label.withValues(alpha: dark ? 0.22 : 0.14),
    canvas,
  );
  final colors = FColors(
    brightness: brightness,
    systemOverlayStyle:
        dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
    barrier: dark ? const Color(0x99000000) : const Color(0x66000000),
    background: canvas,
    foreground: label,
    primary: primary,
    primaryForeground: onPrimary,
    secondary: scheme.surfaceContainerHighest,
    secondaryForeground: label,
    muted: scheme.surfaceContainerHighest,
    mutedForeground: scheme.onSurfaceVariant,
    destructive: scheme.error,
    destructiveForeground: scheme.onError,
    error: scheme.error,
    errorForeground: scheme.onError,
    card: scheme.surface,
    border: border,
  );
  final baseTypography = arabicUi
      ? FTypography(
          display: FTypeface(fontFamily: kArabicFontFamily),
          body: FTypeface(fontFamily: kArabicFontFamily),
        )
      : FTypography.inherit(colors: colors, touch: true);
  // Forui touch typography runs large on phones; scale it down a touch so
  // list tiles, headers and buttons stay compact and readable.
  final typography = baseTypography.scale(
    sizeScalar: arabicUi ? 0.94 : 0.9,
  );
  return FThemeData(
    colors: colors,
    touch: true,
    typography: typography,
    debugLabel: 'Waraq ${paper?.name ?? 'paper'} ${dark ? 'dark' : 'light'}',
  );
}
