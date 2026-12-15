import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/adaptive.dart';
import '../app/app_icons.dart';
import '../app/labels.dart';
import '../app/providers.dart';
import '../l10n/app_localizations.dart';
import 'audio_controller.dart';
import 'player_sheet.dart';

/// Compact transport cluster shown inside the reader's bottom chrome bar.
/// Tapping anywhere on the pill (outside the buttons) opens the player sheet.
class TransportPill extends ConsumerWidget {
  const TransportPill({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(audioControllerProvider);
    final settings = ref.watch(settingsProvider);
    final reader = ref.watch(readerProvider);
    final following = ref.watch(followPlaybackProvider);
    final pageInfo = ref.watch(pageInfoProvider(reader.page));
    final firstKey = pageInfo.firstAyahKey?.split(':');
    final chapter = firstKey != null && firstKey.length == 2
        ? int.tryParse(firstKey.first) ?? pageInfo.surah ?? 1
        : pageInfo.surah ?? 1;
    final pageAyah = firstKey != null && firstKey.length == 2
        ? int.tryParse(firstKey.last)
        : null;

    return StreamBuilder<PlaybackSnapshot>(
      stream: controller.states,
      initialData: controller.snapshot,
      builder: (context, snapshot) {
        final state = snapshot.data ?? controller.snapshot;
        final active = state.chapter != null;
        final ayah = state.cursor?.ayah;

        return Material(
          color: color.withValues(alpha: 0.08),
          shape: StadiumBorder(
            side: BorderSide(
              color: color.withValues(alpha: 0.18),
              width: 0.8,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onLongPress: () {
              HapticFeedback.mediumImpact();
              ref.read(gestureGuideProvider.notifier).reportPlayerOpened();
              showPlayerSheet(
                context,
                chapter: state.chapter ?? chapter,
                startAyah: ayah ?? pageAyah,
              );
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _PillButton(
                    icon: AppIcons.skipPrevious,
                    label: AppLocalizations.of(context).previousAyah,
                    size: 19,
                    color: color,
                    onTap: active ? () => controller.step(-1) : null,
                  ),
                  _VinylButton(
                    color: color,
                    playing: state.playing,
                    enabled: active,
                    onTap: () async {
                      if (!active) {
                        final l10n = AppLocalizations.of(context);
                        final confirmed = await showAdaptiveConfirm(
                          context,
                          title: l10n.startRecitation,
                          message: surahAyahMessage(
                            context,
                            chapter,
                            pageAyah ?? 1,
                          ),
                          confirmLabel: l10n.play,
                        );
                        if (!confirmed) return;
                        controller.playChapter(
                          chapter,
                          reciter: settings.reciter,
                          startAyah: pageAyah,
                        );
                      } else {
                        controller.toggle();
                      }
                    },
                  ),
                  _PillButton(
                    icon: AppIcons.skipNext,
                    label: AppLocalizations.of(context).nextAyah,
                    size: 19,
                    color: color,
                    onTap: active ? () => controller.step(1) : null,
                  ),
                  if (active && !state.playing && !state.buffering) ...[
                    const SizedBox(width: 1),
                    _PillButton(
                      icon: AppIcons.delete,
                      label: AppLocalizations.of(context).clearPlayback,
                      size: 19,
                      color: color,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        controller.clear();
                      },
                    ),
                  ],
                  if (active && !following) ...[
                    const SizedBox(width: 1),
                    _PillButton(
                      icon: AppIcons.follow,
                      label: AppLocalizations.of(context).followRecitation,
                      size: 19,
                      color: color,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref.read(followPlaybackProvider.notifier).state =
                            true;
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _VinylButton extends StatefulWidget {
  const _VinylButton({
    required this.color,
    required this.playing,
    required this.enabled,
    required this.onTap,
  });

  final Color color;
  final bool playing;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_VinylButton> createState() => _VinylButtonState();
}

class _VinylButtonState extends State<_VinylButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = reduceMotionOf(context);
    _syncSpin();
  }

  @override
  void didUpdateWidget(covariant _VinylButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSpin();
  }

  void _syncSpin() {
    if (widget.playing && !_reduceMotion) {
      if (!_spin.isAnimating) _spin.repeat();
    } else if (_spin.isAnimating) {
      _spin.stop();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = widget.playing ? l10n.pause : l10n.play;
    final disc = CustomPaint(
      size: const Size.square(30),
      painter: _VinylButtonPainter(
        color: widget.color,
        playing: widget.playing,
      ),
    );
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: label,
      child: InkResponse(
        onTap: widget.onTap,
        radius: 20,
        containedInkWell: true,
        highlightShape: BoxShape.circle,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Center(
            child: Opacity(
              opacity: widget.enabled ? 1 : 0.35,
              child: _reduceMotion ? disc : RotationTransition(turns: _spin, child: disc),
            ),
          ),
        ),
      ),
    );
  }
}

class _VinylButtonPainter extends CustomPainter {
  const _VinylButtonPainter({required this.color, required this.playing});

  final Color color;
  final bool playing;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;

    final discFill = Paint()
      ..style = PaintingStyle.fill
      ..color = color.withValues(alpha: playing ? 0.16 : 0.08);
    canvas.drawCircle(center, radius, discFill);

    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = color.withValues(alpha: 0.85);
    canvas.drawCircle(center, radius - 0.65, outline);

    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = color.withValues(alpha: 0.28);
    for (final factor in const [0.78, 0.62, 0.46]) {
      canvas.drawCircle(center, radius * factor, groove);
    }

    final highlight = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: playing ? 0.55 : 0.3);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.86),
      -2.4,
      0.85,
      false,
      highlight,
    );

    if (playing) {
      final label = Paint()
        ..style = PaintingStyle.fill
        ..color = color.withValues(alpha: 0.88);
      canvas.drawCircle(center, radius * 0.34, label);
      final spindle = Paint()
        ..style = PaintingStyle.fill
        ..color = color.withValues(alpha: 0.18);
      canvas.drawCircle(center, radius * 0.1, spindle);
      final notch = Paint()
        ..style = PaintingStyle.fill
        ..color = color.withValues(alpha: 0.6);
      canvas.drawCircle(
        Offset(center.dx, center.dy - radius * 0.34),
        radius * 0.07,
        notch,
      );
    } else {
      final play = Path()
        ..moveTo(center.dx - radius * 0.18, center.dy - radius * 0.3)
        ..lineTo(center.dx + radius * 0.32, center.dy)
        ..lineTo(center.dx - radius * 0.18, center.dy + radius * 0.3)
        ..close();
      canvas.drawPath(
        play,
        Paint()
          ..style = PaintingStyle.fill
          ..color = color.withValues(alpha: 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(_VinylButtonPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.playing != playing;
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.icon,
    required this.label,
    required this.size,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final double size;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 20,
        containedInkWell: true,
        highlightShape: BoxShape.circle,
        child: ExcludeSemantics(
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(
              icon,
              size: size,
              color: color.withValues(alpha: enabled ? 0.9 : 0.35),
            ),
          ),
        ),
      ),
    );
  }
}
