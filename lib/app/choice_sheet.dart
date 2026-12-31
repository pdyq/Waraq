import 'package:flutter/material.dart';
import 'package:forui/forui.dart';


const Object kChoiceNone = Object();
const Object kChoiceCancelled = Object();

Future<T?> showChoice<T>(
  BuildContext context, {
  required String title,
  required List<T> values,
  required String Function(T) labelOf,
  required int initialIndex,
}) async {
  if (values.isEmpty) return null;
  final index = initialIndex.clamp(0, values.length - 1);
  return showFSheet<T>(
    context: context,
    side: FLayout.btt,
    useSafeArea: true,
    mainAxisMaxRatio: 0.72,
    builder: (ctx) => _sheetSurface(
      ctx,
      _ChoiceSheet<T>(
        title: title,
        values: values,
        labelOf: labelOf,
        initialIndex: index,
      ),
    ),
  );
}

Future<Object?> showChoiceAllowingNone<T>(
  BuildContext context, {
  required String title,
  required List<T> values,
  required String Function(T) labelOf,
  required int initialIndex,
  required String noneLabel,
}) async {
  final index = values.isEmpty ? -1 : initialIndex.clamp(0, values.length - 1);
  return showFSheet<Object?>(
    context: context,
    side: FLayout.btt,
    useSafeArea: true,
    mainAxisMaxRatio: 0.78,
    builder: (ctx) => _sheetSurface(
      ctx,
      _ChoiceSheet<T>(
        title: title,
        values: values,
        labelOf: labelOf,
        initialIndex: index,
        noneLabel: noneLabel,
        cancelResult: kChoiceCancelled,
      ),
    ),
  );
}

Widget _sheetSurface(BuildContext context, Widget child) {
  final theme = FTheme.of(context);
  return Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: theme.colors.background,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
    ),
    child: child,
  );
}

class _ChoiceSheet<T> extends StatelessWidget {
  const _ChoiceSheet({
    required this.title,
    required this.values,
    required this.labelOf,
    required this.initialIndex,
    this.noneLabel,
    this.cancelResult,
  });

  final String title;
  final List<T> values;
  final String Function(T value) labelOf;
  final int initialIndex;
  final String? noneLabel;
  final Object? cancelResult;

  @override
  Widget build(BuildContext context) {
    final theme = FTheme.of(context);
    final cancelLabel = MaterialLocalizations.of(context).cancelButtonLabel;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: theme.typography.display.sm.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colors.foreground,
                    ),
                  ),
                ),
                FButton(
                  variant: FButtonVariant.ghost,
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  onPress: () => Navigator.of(context).pop(cancelResult),
                  child: Text(cancelLabel),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Flexible(
              child: SingleChildScrollView(
                child: FTileGroup(
                  divider: FItemDivider.indented,
                  children: [
                    for (var i = 0; i < values.length; i++)
                      FTile(
                        title: Text(labelOf(values[i])),
                        selected: i == initialIndex,
                        suffix: i == initialIndex
                            ? Icon(FLucideIcons.check, size: 18)
                            : null,
                        onPress: () => Navigator.of(context).pop(values[i]),
                      ),
                    if (noneLabel != null)
                      FTile(
                        title: Text(noneLabel!),
                        selected: initialIndex < 0,
                        suffix: initialIndex < 0
                            ? Icon(FLucideIcons.check, size: 18)
                            : null,
                        onPress: () => Navigator.of(context).pop(kChoiceNone),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
