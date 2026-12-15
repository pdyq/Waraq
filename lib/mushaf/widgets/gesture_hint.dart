import 'package:flutter/material.dart';

import '../../app/adaptive.dart';
import '../../l10n/app_localizations.dart';

/// A compact floating coach mark for the hands-on first-run guide. The bubble
/// only covers its own bounds, so gestures outside it reach the reader
/// underneath.
class GestureGuideBubble extends StatelessWidget {
  const GestureGuideBubble({
    super.key,
    required this.icon,
    required this.title,
    this.detail,
    required this.step,
    required this.total,
    required this.onNext,
    required this.onSkip,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? detail;

  /// 1-based position in the guide, used for the progress dots.
  final int step;
  final int total;
  final VoidCallback onNext;
  final VoidCallback onSkip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(20);
    final body = Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 19, color: scheme.onSurface),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                    if (detail != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        detail!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const SizedBox(width: 2),
              for (var i = 1; i <= total; i++) ...[
                _StepDot(active: i == step, done: i < step),
                if (i != total) const SizedBox(width: 4),
              ],
              const Spacer(),
              TextButton(
                onPressed: onSkip,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: Text(l10n.skip),
              ),
              TextButton(
                onPressed: onNext,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: Text(l10n.next),
              ),
            ],
          ),
        ],
      ),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Material(
        color: scheme.surface,
        elevation: 4,
        shadowColor: Colors.black.withValues(alpha: 0.2),
        borderRadius: radius,
        child: onTap == null
            ? body
            : InkWell(
                borderRadius: radius,
                onTap: onTap,
                child: body,
              ),
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({required this.active, required this.done});

  final bool active;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: reduceMotionOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
      width: active ? 14 : 6,
      height: 6,
      decoration: BoxDecoration(
        color: active || done
            ? scheme.onSurface.withValues(alpha: active ? 0.8 : 0.4)
            : scheme.onSurfaceVariant.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}
