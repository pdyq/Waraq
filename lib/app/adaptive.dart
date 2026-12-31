import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:forui/forui.dart';

/// Whether the platform conventions we follow are Cupertino (iOS/iPadOS/macOS).
bool get useCupertino =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.macOS;

/// Whether the system asks apps to reduce motion (accessibility setting).
bool reduceMotionOf(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// A Forui screen shell shared by every page: [FScaffold] with an [FHeader]
/// and an automatic back action when the route can pop.
class AdaptiveScaffold extends StatelessWidget {
  const AdaptiveScaffold({
    super.key,
    this.title,
    this.middle,
    this.actions = const [],
    this.backgroundColor,
    required this.body,
  });

  final String? title;
  final Widget? middle;
  final List<Widget> actions;
  final Color? backgroundColor;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return FScaffold(
      childPad: false,
      header: FHeader.nested(
        title: middle ?? (title == null ? const SizedBox() : Text(title!)),
        prefixes: [
          if (canPop)
            FHeaderAction.back(onPress: () => Navigator.of(context).maybePop()),
        ],
        suffixes: actions,
      ),
      child: ColoredBox(
        color: backgroundColor ?? context.theme.colors.background,
        child: body,
      ),
    );
  }
}

/// Presents [builder] in a Forui modal sheet rising from the bottom.
Future<T?> showAdaptiveSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double heightFactor = 0.8,
  bool fitContent = false,
}) {
  final maxHeight = MediaQuery.sizeOf(context).height * heightFactor;
  return showFSheet<T>(
    context: context,
    side: FLayout.btt,
    useSafeArea: true,
    mainAxisMaxRatio: heightFactor,
    constraints: BoxConstraints(maxHeight: maxHeight),
    builder: (ctx) {
      final theme = FTheme.of(ctx);
      final content = fitContent
          ? ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: builder(ctx),
            )
          : SizedBox(height: maxHeight, child: builder(ctx));
      return Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: theme.colors.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: fitContent ? MainAxisSize.min : MainAxisSize.max,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colors.border,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            if (fitContent)
              Flexible(child: content)
            else
              Expanded(child: content),
          ],
        ),
      );
    },
  );
}

/// Presents [builder] in a Forui dialog.
Future<T?> showAdaptivePrompt<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double maxWidth = 400,
  double maxHeightFactor = 0.82,
  double blurSigma = 6,
}) {
  final maxHeight = MediaQuery.sizeOf(context).height * maxHeightFactor;
  return showFDialog<T>(
    context: context,
    builder: (ctx, style, animation) => FDialog(
      animation: animation,
      constraints: BoxConstraints(
        minWidth: 280,
        maxWidth: maxWidth,
        maxHeight: maxHeight,
      ),
      builder: (ctx, style) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: FTheme.of(ctx).colors.card,
          borderRadius: BorderRadius.circular(20),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: builder(ctx),
        ),
      ),
    ),
  );
}

/// A Forui switch.
class AdaptiveSwitch extends StatelessWidget {
  const AdaptiveSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) =>
      FSwitch(value: value, onChange: onChanged);
}

/// A row of Forui buttons acting as a segmented choice.
class AdaptiveSegmented<T extends Object> extends StatelessWidget {
  const AdaptiveSegmented({
    super.key,
    required this.children,
    required this.value,
    required this.onChanged,
    this.transparentBackground = false,
    this.childPadding = const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
  });

  final Map<T, Widget> children;
  final T value;
  final ValueChanged<T> onChanged;
  final bool transparentBackground;
  final EdgeInsets childPadding;

  @override
  Widget build(BuildContext context) {
    final entries = children.entries.toList(growable: false);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final entry in entries)
          FButton(
            variant: entry.key == value
                ? FButtonVariant.primary
                : FButtonVariant.outline,
            size: FButtonSizeVariant.sm,
            mainAxisSize: MainAxisSize.min,
            onPress: () => onChanged(entry.key),
            child: entry.value,
          ),
      ],
    );
  }
}

/// Asks the user to confirm a single action in a Forui dialog.
Future<bool> showAdaptiveConfirm(
  BuildContext context, {
  required String title,
  String? message,
  required String confirmLabel,
}) async {
  final cancelLabel = MaterialLocalizations.of(context).cancelButtonLabel;
  final result = await showFDialog<bool>(
    context: context,
    builder: (ctx, style, animation) {
      final theme = FTheme.of(ctx);
      return FDialog(
        animation: animation,
        constraints: const BoxConstraints(minWidth: 280, maxWidth: 400),
        builder: (ctx, style) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: theme.typography.display.sm.copyWith(
                  color: theme.colors.foreground,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (message != null) ...[
                const SizedBox(height: 8),
                Text(
                  message,
                  style: theme.typography.body.sm.copyWith(
                    color: theme.colors.mutedForeground,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  FButton(
                    variant: FButtonVariant.outline,
                    size: FButtonSizeVariant.sm,
                    mainAxisSize: MainAxisSize.min,
                    onPress: () => Navigator.of(ctx).pop(false),
                    child: Text(cancelLabel),
                  ),
                  const SizedBox(width: 8),
                  FButton(
                    size: FButtonSizeVariant.sm,
                    mainAxisSize: MainAxisSize.min,
                    onPress: () => Navigator.of(ctx).pop(true),
                    child: Text(confirmLabel),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
  return result ?? false;
}
