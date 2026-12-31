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
  final gruvbox =
      paper == PaperTheme.sepia || paper == PaperTheme.evening;
  final useSchemePrimary = accent != null || gruvbox;
  // Pure white selected buttons/switches glare in dark paper themes. Use a
  // raised warm-neutral surface with light ink instead; Gruvbox and system
  // accent themes keep their warm orange/blue primary instead.
  final primary = useSchemePrimary
      ? scheme.primary
      : (dark
          ? Color.alphaBlend(
              label.withValues(alpha: 0.16),
              scheme.surfaceContainerHighest,
            )
          : label);
  final onPrimary = useSchemePrimary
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
  final typography = arabicUi
      ? FTypography(
          display: FTypeface(fontFamily: kArabicFontFamily),
          body: FTypeface(fontFamily: kArabicFontFamily),
        )
      : null;
  return FThemeData(
    colors: colors,
    touch: true,
    typography: typography,
    debugLabel: 'Waraq ${paper?.name ?? 'paper'} ${dark ? 'dark' : 'light'}',
  );
}
