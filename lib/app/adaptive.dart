import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'glass.dart';

/// Whether the platform conventions we follow are Cupertino (iOS/iPadOS/macOS).
bool get useCupertino =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS);

/// Whether the system asks apps to reduce motion (accessibility setting).
bool reduceMotionOf(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// A screen shell that uses a [CupertinoNavigationBar] with an opaque,
/// theme-coloured bar on Apple platforms and a Material [AppBar] elsewhere.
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
    final theme = Theme.of(context);
    if (!useCupertino) {
      return Scaffold(
        backgroundColor: backgroundColor,
        appBar: AppBar(
          title: middle ?? (title == null ? null : Text(title!)),
          titleSpacing: middle == null ? NavigationToolbar.kMiddleSpacing : 12,
          actions: actions,
        ),
        body: body,
      );
    }
    final surface = theme.colorScheme.surface;
    final canvas = backgroundColor ?? theme.scaffoldBackgroundColor;
    return CupertinoTheme(
      data: CupertinoThemeData(
        brightness: theme.brightness,
        primaryColor: theme.colorScheme.primary,
        primaryContrastingColor: theme.colorScheme.onPrimary,
        barBackgroundColor: surface,
        scaffoldBackgroundColor: canvas,
      ),
      child: CupertinoPageScaffold(
        backgroundColor: canvas,
        navigationBar: CupertinoNavigationBar(
          middle: middle ?? (title == null ? null : Text(title!)),
          trailing: actions.isEmpty
              ? null
              : Row(mainAxisSize: MainAxisSize.min, children: actions),
        ),
        child: Material(type: MaterialType.transparency, child: body),
      ),
    );
  }
}

/// Presents [builder] as a bottom sheet: a Cupertino modal on Apple platforms
/// and a Material modal bottom sheet elsewhere. Both are given the same fixed
/// height so the content can rely on a bounded box.
Future<T?> showAdaptiveSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double heightFactor = 0.8,
  bool fitContent = false,
}) {
  if (!useCupertino) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        final maxHeight = MediaQuery.sizeOf(ctx).height * heightFactor;
        if (fitContent) {
          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: builder(ctx),
          );
        }
        return SizedBox(height: maxHeight, child: builder(ctx));
      },
    );
  }
  return showCupertinoModalPopup<T>(
    context: context,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final surface = theme.colorScheme.surface;
      final maxHeight = MediaQuery.sizeOf(ctx).height * heightFactor;
      final content = Container(
        width: double.infinity,
        height: fitContent ? null : maxHeight,
        constraints: fitContent
            ? BoxConstraints(maxHeight: maxHeight)
            : null,
        decoration: BoxDecoration(
          color: surface.withValues(alpha: 0.98),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(
            top: BorderSide(
              color: theme.colorScheme.outline.withValues(alpha: 0.4),
              width: 0.5,
            ),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: fitContent ? MainAxisSize.min : MainAxisSize.max,
              children: [
                const SizedBox(height: 8),
                Container(
                  width: 38,
                  height: 5,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: 6),
                if (fitContent)
                  Flexible(child: builder(ctx))
                else
                  Expanded(child: builder(ctx)),
              ],
            ),
          ),
        ),
      );
      return CupertinoTheme(
        data: CupertinoThemeData(
          brightness: theme.brightness,
          primaryColor: theme.colorScheme.primary,
          primaryContrastingColor: theme.colorScheme.onPrimary,
          scaffoldBackgroundColor: surface,
        ),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: content,
        ),
      );
    },
  );
}

/// Presents [builder] as a centered prompt card over a blurred backdrop.
/// Apple platforms get a centered popup card; Material gets a dialog.
Future<T?> showAdaptivePrompt<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double maxWidth = 400,
  double maxHeightFactor = 0.82,
  double blurSigma = 6,
}) {
  final maxHeight = MediaQuery.sizeOf(context).height * maxHeightFactor;

  Widget blurBackdrop(Widget child) {
    return BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
      child: child,
    );
  }

  Widget card(BuildContext ctx) {
    final theme = Theme.of(ctx);
    final surface = useCupertino
        ? theme.colorScheme.surface.withValues(alpha: 0.98)
        : theme.colorScheme.surfaceContainerLow;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
      child: Container(
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: theme.colorScheme.outline.withValues(alpha: 0.4),
            width: 0.5,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(type: MaterialType.transparency, child: builder(ctx)),
      ),
    );
  }

  Widget dismissWrapper(BuildContext ctx, Widget child) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(ctx).maybePop(),
      child: child,
    );
  }

  if (!useCupertino) {
    return showDialog<T>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.18),
      builder: (ctx) => blurBackdrop(
        dismissWrapper(
          ctx,
          SafeArea(
            child: Center(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {},
                  child: card(ctx),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
  return showCupertinoModalPopup<T>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.18),
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final surface = theme.colorScheme.surface;
      return CupertinoTheme(
        data: CupertinoThemeData(
          brightness: theme.brightness,
          primaryColor: theme.colorScheme.primary,
          primaryContrastingColor: theme.colorScheme.onPrimary,
          scaffoldBackgroundColor: surface,
        ),
        child: blurBackdrop(
          dismissWrapper(
            ctx,
            SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {},
                    child: card(ctx),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// A switch that follows current platform styling: Apple's standard 51×31
/// capsule toggle (white knob, solid green track when on) on Apple platforms
/// and Material's adaptive switch elsewhere.
class AdaptiveSwitch extends StatelessWidget {
  const AdaptiveSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    if (!useCupertino) {
      return Switch.adaptive(value: value, onChanged: onChanged);
    }
    return CupertinoSwitch(
      value: value,
      onChanged: onChanged,
      activeTrackColor: CupertinoColors.systemGreen.resolveFrom(context),
    );
  }
}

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

  /// When true the Cupertino control draws no fill of its own so it can sit on
  /// a [GlassSurface]. Ignored on Material.
  final bool transparentBackground;

  /// Extra padding around each segment label, used to give the control the
  /// taller, roomier feel of current iOS.
  final EdgeInsets childPadding;

  @override
  Widget build(BuildContext context) {
    if (!useCupertino) {
      return SegmentedButton<T>(
        segments: [
          for (final entry in children.entries)
            ButtonSegment<T>(value: entry.key, label: entry.value),
        ],
        selected: {value},
        onSelectionChanged: (selection) => onChanged(selection.first),
      );
    }
    return CupertinoSlidingSegmentedControl<T>(
      padding: const EdgeInsets.all(3),
      backgroundColor: transparentBackground
          ? Colors.transparent
          : CupertinoColors.tertiarySystemFill,
      children: {
        for (final entry in children.entries)
          entry.key: Padding(padding: childPadding, child: entry.value),
      },
      groupValue: value,
      onValueChanged: (next) {
        if (next != null) onChanged(next);
      },
    );
  }
}

/// Asks the user to confirm a single action. Returns false when dismissed.
///
/// Apple platforms get a hand-built Liquid Glass alert card (glass surface,
/// capsule actions); Material platforms get a Material 3 dialog with tonal
/// surface, headline/body text and text + filled buttons.
Future<bool> showAdaptiveConfirm(
  BuildContext context, {
  required String title,
  String? message,
  required String confirmLabel,
}) async {
  final cancelLabel = MaterialLocalizations.of(context).cancelButtonLabel;
  if (!useCupertino) {
    final result = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.32),
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final scheme = theme.colorScheme;
        return Dialog(
          backgroundColor: scheme.surfaceContainerHigh,
          surfaceTintColor: Colors.transparent,
          elevation: 6,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontSize: 22,
                      color: scheme.onSurface,
                    ),
                  ),
                  if (message != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      message,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  OverflowBar(
                    alignment: MainAxisAlignment.end,
                    overflowAlignment: OverflowBarAlignment.end,
                    spacing: 8,
                    overflowSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: Text(cancelLabel),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        child: Text(confirmLabel),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    return result ?? false;
  }
  final result = await showCupertinoModalPopup<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.18),
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final scheme = theme.colorScheme;
      return CupertinoTheme(
        data: CupertinoThemeData(
          brightness: theme.brightness,
          primaryColor: scheme.primary,
          primaryContrastingColor: scheme.onPrimary,
          scaffoldBackgroundColor: scheme.surface,
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(ctx).pop(false),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {},
                  child: SizedBox(
                    width: 300,
                    child: GlassSurface(
                    borderRadius: BorderRadius.circular(30),
                    blur: 30,
                    margin: EdgeInsets.zero,
                    padding: EdgeInsets.zero,
                    child: Material(
                      type: MaterialType.transparency,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                        child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.25,
                              color: scheme.onSurface,
                            ),
                          ),
                          if (message != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              message,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 13,
                                height: 1.35,
                                color: scheme.onSurface.withValues(alpha: 0.72),
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Expanded(
                                child: _ConfirmCapsule(
                                  label: cancelLabel,
                                  primary: false,
                                  onTap: () => Navigator.of(ctx).pop(false),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _ConfirmCapsule(
                                  label: confirmLabel,
                                  primary: true,
                                  onTap: () => Navigator.of(ctx).pop(true),
                                ),
                              ),
                            ],
                          ),
                        ],
                        ),
                      ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
  return result ?? false;
}

class _ConfirmCapsule extends StatefulWidget {
  const _ConfirmCapsule({
    required this.label,
    required this.primary,
    required this.onTap,
  });

  final String label;
  final bool primary;
  final VoidCallback onTap;

  @override
  State<_ConfirmCapsule> createState() => _ConfirmCapsuleState();
}

class _ConfirmCapsuleState extends State<_ConfirmCapsule> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = widget.primary
        ? scheme.primary
        : scheme.onSurface.withValues(alpha: _pressed ? 0.14 : 0.08);
    final foreground = widget.primary
        ? scheme.onPrimary
        : scheme.onSurface.withValues(alpha: 0.92);
    final reduceMotion = reduceMotionOf(context);
    final duration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 110);
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed && !reduceMotion ? 0.96 : 1,
          duration: duration,
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: duration,
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(22),
              border: widget.primary
                  ? null
                  : Border.all(
                      color: scheme.onSurface.withValues(alpha: 0.12),
                      width: 0.8,
                    ),
            ),
            child: Text(
              widget.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: widget.primary ? FontWeight.w600 : FontWeight.w500,
                letterSpacing: -0.1,
                color: foreground,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
