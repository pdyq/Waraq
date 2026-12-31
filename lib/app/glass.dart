import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'adaptive.dart';

/// A platform-appropriate surface for the *functional layer* — controls and
/// navigation that float above content.
///
/// Per Apple's Human Interface Guidelines, iOS/iPadOS use Liquid Glass here: a
/// translucent layer that blurs and adapts the luminosity of what is beneath it
/// so content can peek through while labels stay legible
/// (the "regular" variant). We approximate it with [BackdropFilter], a tint
/// gradient and a specular top edge. It is intentionally *not* used in the
/// content layer (lists, text), which keeps standard materials.
///
/// On Android the same surface becomes a Material 3 surface: an opaque tonal
/// container with a soft elevation shadow and the large expressive corner
/// radius, so the shared code reads as current Material rather than Cupertino.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(22)),
    this.padding,
    this.margin = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    this.blur = 14,
    this.opacity = 1,
    this.border = true,
    this.elevated = true,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;

  /// Outer spacing used by the Material variant only; iOS glass sits exactly
  /// where the caller places it.
  final EdgeInsetsGeometry margin;

  /// Blur sigma for the iOS glass. Larger values read as a thicker material.
  final double blur;

  /// Overall visibility, used to fade the functional layer with the chrome.
  final double opacity;

  /// Whether to draw the hairline edge. Bars attached to a screen edge turn it
  /// off so the seam with the screen edge does not read as a floating card.
  final bool border;

  /// Whether to draw the drop shadow. Only detached islands need it.
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    if (!useCupertino) {
      return _MaterialSurface(
        borderRadius: borderRadius,
        padding: padding,
        margin: margin,
        opacity: opacity,
        elevated: elevated,
        child: child,
      );
    }
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.maybeOf(context)?.highContrast ?? false;

    // Accessibility: when the system increases contrast, glass must not sit
    // between the user and legibility.
    if (highContrast) {
      return Opacity(
        opacity: opacity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: borderRadius,
            border: border
                ? Border.all(
                    color: theme.colorScheme.outline.withValues(alpha: 0.6),
                  )
                : null,
          ),
          child: Padding(
            padding: padding ?? EdgeInsets.zero,
            child: child,
          ),
        ),
      );
    }

    final tint = dark
        ? theme.colorScheme.surface.withValues(alpha: 0.62)
        : theme.colorScheme.surface.withValues(alpha: 0.74);
    final edge = dark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.white.withValues(alpha: 0.9);

    return Opacity(
      opacity: opacity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: elevated
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: dark ? 0.28 : 0.1),
                    blurRadius: 12,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: borderRadius,
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: tint,
                borderRadius: borderRadius,
                border: border ? Border.all(color: edge, width: 0.8) : null,
              ),
              child: Padding(
                padding: padding ?? EdgeInsets.zero,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MaterialSurface extends StatelessWidget {
  const _MaterialSurface({
    required this.child,
    required this.borderRadius,
    required this.padding,
    required this.margin,
    required this.opacity,
    required this.elevated,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry margin;
  final double opacity;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Opacity(
      opacity: opacity,
      child: Padding(
        padding: margin,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: borderRadius,
            boxShadow: elevated
                ? [
                    BoxShadow(
                      color: scheme.shadow.withValues(alpha: 0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          padding: padding ?? EdgeInsets.zero,
          child: child,
        ),
      ),
    );
  }
}
