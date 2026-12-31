import 'package:flutter/material.dart';
import 'package:forui/forui.dart';

import '../data/settings.dart';
import '../l10n/app_localizations.dart';
import 'theme_glyph.dart';

const double kThemeGridBreakpoint = 460;

/// Forui button grid used by Settings and the welcome guide. It uses a 2×2
/// grid on narrow phones and a single row on wider layouts.
class WaraqThemePicker extends StatelessWidget {
  const WaraqThemePicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final PaperTheme value;
  final ValueChanged<PaperTheme> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final entries = <(PaperTheme, String, ThemeGlyph)>[
      (PaperTheme.paper, l10n.paper, ThemeGlyph.sun),
      (PaperTheme.sepia, l10n.sepia, ThemeGlyph.sunset),
      (PaperTheme.evening, l10n.evening, ThemeGlyph.moonHorizon),
      (PaperTheme.night, l10n.night, ThemeGlyph.moon),
    ];

    Widget button((PaperTheme, String, ThemeGlyph) entry) => FButton(
          variant: entry.$1 == value
              ? FButtonVariant.primary
              : FButtonVariant.outline,
          size: FButtonSizeVariant.sm,
          onPress: () => onChanged(entry.$1),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ThemeGlyphIcon(glyph: entry.$3, size: 16),
                const SizedBox(width: 6),
                Text(entry.$2),
              ],
            ),
          ),
        );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < kThemeGridBreakpoint) {
          return Column(
            children: [
              for (var i = 0; i < entries.length; i += 2) ...[
                Row(
                  children: [
                    Expanded(child: button(entries[i])),
                    const SizedBox(width: 8),
                    if (i + 1 < entries.length)
                      Expanded(child: button(entries[i + 1])),
                  ],
                ),
                if (i + 2 < entries.length) const SizedBox(height: 8),
              ],
            ],
          );
        }
        return Row(
          children: [
            for (var i = 0; i < entries.length; i++) ...[
              Expanded(child: button(entries[i])),
              if (i < entries.length - 1) const SizedBox(width: 8),
            ],
          ],
        );
      },
    );
  }
}
