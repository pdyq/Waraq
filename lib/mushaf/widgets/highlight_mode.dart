import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/adaptive.dart';
import '../../app/app_icons.dart';
import '../../app/providers.dart';
import '../../data/highlights.dart';
import '../../l10n/app_localizations.dart';

/// Display colour of each fixed highlight swatch.
Color highlightSwatchColor(HighlightColor color) => switch (color) {
      HighlightColor.yellow => const Color(0xFFF2C94C),
      HighlightColor.red => const Color(0xFFEB6B66),
      HighlightColor.blue => const Color(0xFF5B9DF5),
    };

/// Active highlight colour from settings.
HighlightColor activeHighlightColor(WidgetRef ref) =>
    HighlightColorX.parse(ref.watch(settingsProvider).highlightColor);

/// Colour picker + "remove all highlights on the visible page(s)" sheet.
/// Opened by long-pressing the pen in chrome or the floating pen in highlight
/// mode. [pages] is the currently visible page or landscape spread.
Future<void> showHighlightOptions(
  BuildContext context,
  WidgetRef ref,
  List<int> pages,
) async {
  final l10n = AppLocalizations.of(context);
  await showAdaptiveSheet<void>(
    context,
    fitContent: true,
    builder: (sheetContext) {
      return Consumer(
        builder: (context, sheetRef, _) {
          final theme = Theme.of(context);
          final active = activeHighlightColor(sheetRef);
          final visibleHighlights = sheetRef
              .watch(highlightsProvider)
              .where((highlight) => pages.contains(highlight.page))
              .toList(growable: false);
          final spreadLabel = pages.length == 2
              ? '${pages.first}–${pages.last}'
              : pages.isEmpty
                  ? ''
                  : '${pages.first}';

          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.highlightColour,
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final color in HighlightColor.values) ...[
                        _ColorChoice(
                          color: color,
                          label: switch (color) {
                            HighlightColor.yellow => l10n.highlightYellow,
                            HighlightColor.red => l10n.highlightRed,
                            HighlightColor.blue => l10n.highlightBlue,
                          },
                          selected: color == active,
                          onTap: () {
                            sheetRef
                                .read(settingsProvider.notifier)
                                .setHighlightColor(color);
                            Navigator.of(sheetContext).pop();
                          },
                        ),
                        if (color != HighlightColor.values.last)
                          const SizedBox(width: 18),
                      ],
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Divider(height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    enabled: visibleHighlights.isNotEmpty,
                    leading: Icon(
                      AppIcons.delete,
                      color: visibleHighlights.isEmpty
                          ? theme.colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.4)
                          : theme.colorScheme.error,
                    ),
                    title: Text(
                      pages.length == 2
                          ? l10n.highlightRemovePages(spreadLabel)
                          : l10n.highlightRemovePage,
                      style: TextStyle(
                        color: visibleHighlights.isEmpty
                            ? theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.5)
                            : theme.colorScheme.error,
                      ),
                    ),
                    onTap: visibleHighlights.isEmpty
                        ? null
                        : () async {
                            final count = visibleHighlights.length;
                            final suffix = pages.length == 2
                                ? l10n.highlightSpreadSuffix
                                : l10n.highlightPageSuffix;
                            final confirmed = await showAdaptiveConfirm(
                              sheetContext,
                              title: l10n.highlightRemoveTitle,
                              message: count == 1
                                  ? l10n.highlightRemoveBodyOne(count, suffix)
                                  : l10n.highlightRemoveBodyMany(count, suffix),
                              confirmLabel: l10n.delete,
                            );
                            if (!confirmed || !sheetContext.mounted) return;
                            sheetRef
                                .read(highlightsProvider.notifier)
                                .removeForPages(pages);
                            HapticFeedback.mediumImpact();
                            Navigator.of(sheetContext).pop();
                          },
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

class _ColorChoice extends StatelessWidget {
  const _ColorChoice({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final HighlightColor color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: highlightSwatchColor(color),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected
                          ? theme.colorScheme.onSurface
                          : theme.colorScheme.onSurface.withValues(alpha: 0.12),
                      width: selected ? 3 : 1,
                    ),
                  ),
                  child: selected
                      ? const Icon(Icons.check_rounded, color: Colors.black87)
                      : null,
                ),
                const SizedBox(height: 6),
                Text(label, style: theme.textTheme.labelSmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
