import 'package:flutter/material.dart';

import '../data/settings.dart';

/// Below this width, the four theme choices use a 2×2 grid so labels stay
/// readable; wider layouts keep the single 1×4 segmented row.
const double kThemeGridBreakpoint = 460;

/// A 2×2 theme picker with full-size labels. Shared by Settings and the
/// welcome/replay guide so both adapt the same way on narrow phones.
class ThemeGrid extends StatelessWidget {
  const ThemeGrid({
    super.key,
    required this.children,
    required this.value,
    required this.onChanged,
  });

  final Map<PaperTheme, Widget> children;
  final PaperTheme value;
  final ValueChanged<PaperTheme> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final entries = children.entries.toList(growable: false);

    Widget cell(MapEntry<PaperTheme, Widget> entry) {
      final selected = entry.key == value;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Semantics(
            button: true,
            selected: selected,
            child: Material(
              color: selected
                  ? scheme.secondaryContainer
                  : scheme.surfaceContainerHighest.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(11),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onChanged(entry.key),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 6,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: entry.value,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Column(
          children: [
            for (var i = 0; i < entries.length; i += 2)
              Row(
                children: [
                  cell(entries[i]),
                  if (i + 1 < entries.length) cell(entries[i + 1]),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
