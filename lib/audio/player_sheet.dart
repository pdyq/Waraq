import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

import '../app/adaptive.dart';
import '../app/forui_controls.dart';
import '../app/app_icons.dart';
import '../app/labels.dart';
import '../app/numerals.dart';
import '../app/providers.dart';
import '../app/theme.dart';
import '../core/quran_meta.dart';
import '../l10n/app_localizations.dart';
import 'audio_controller.dart';
import 'playback_range.dart';
import 'range_sheet.dart';

Future<void> showPlayerSheet(
  BuildContext context, {
  required int chapter,
  int? startAyah,
  bool initialRangeOpen = false,
  PlaybackRange? draft,
}) {
  return showAdaptivePrompt<void>(
    context,
    builder: (context) => PlayerSheet(
      chapter: chapter,
      initialAyah: startAyah,
      initialRangeOpen: initialRangeOpen,
      draft: draft,
    ),
  );
}

class PlayerSheet extends ConsumerStatefulWidget {
  const PlayerSheet({
    super.key,
    required this.chapter,
    this.initialAyah,
    this.initialRangeOpen = false,
    this.draft,
  });

  final int chapter;
  final int? initialAyah;
  final bool initialRangeOpen;
  final PlaybackRange? draft;

  @override
  ConsumerState<PlayerSheet> createState() => _PlayerSheetState();
}

class _PlayerSheetState extends ConsumerState<PlayerSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(audioControllerProvider).setSpeed(
            ref.read(settingsProvider).playbackSpeed,
          );
    });
    if (widget.initialRangeOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openRange();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final controller = ref.watch(audioControllerProvider);

    return StreamBuilder<PlaybackSnapshot>(
      stream: controller.states,
      initialData: controller.snapshot,
      builder: (context, snapshot) {
        final state = snapshot.data ?? controller.snapshot;
        final hasRecord = state.chapter != null;
        final chapter = state.chapter ?? widget.chapter;
        final meta = surahMeta(chapter);
        final discSize = math.min(MediaQuery.sizeOf(context).width * 0.5, 188.0);

        return ListView(
          shrinkWrap: true,
          primary: false,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          children: [
            Center(
              child: _VinylDisc(
                size: discSize,
                playing: state.playing,
                label: hasRecord ? meta.arabic : '',
                chapter: chapter,
              ),
            ),
            const SizedBox(height: 12),
            if (hasRecord) ...[
              Text(
                _title(context, state, chapter),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 2),
              Text(
                _reciterName(ref, state.reciter ?? settings.reciter) ?? '',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (state.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Column(
                  children: [
                    Text(
                      localizeNumerals(
                        context,
                        l10n.playbackErrorWith(state.error ?? ''),
                      ),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                    FButton(
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      mainAxisSize: MainAxisSize.min,
                      onPress: () {
                        controller.playChapter(
                          widget.chapter,
                          reciter: state.reciter ?? settings.reciter,
                          startAyah: widget.initialAyah,
                        );
                      },
                      child: Text(l10n.retry),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ForuiIconButton(
                  icon: AppIcons.skipPrevious,
                  size: 26,
                  buttonSize: FButtonSizeVariant.sm,
                  tooltip: l10n.previousAyah,
                  onPressed: hasRecord ? () => controller.step(-1) : null,
                ),
                const SizedBox(width: 8),
                FButton(
                  size: FButtonSizeVariant.lg,
                  mainAxisSize: MainAxisSize.min,
                  onPress: () async {
                    if (hasRecord) {
                      controller.toggle();
                    } else {
                      final startAyah = widget.initialAyah ?? 1;
                      final confirmed = await showAdaptiveConfirm(
                        context,
                        title: l10n.startRecitation,
                        message: surahAyahMessage(
                          context,
                          widget.chapter,
                          startAyah,
                        ),
                        confirmLabel: l10n.play,
                      );
                      if (!confirmed) return;
                      controller.playChapter(
                        widget.chapter,
                        reciter: settings.reciter,
                        startAyah: widget.initialAyah,
                      );
                    }
                  },
                  child: Icon(
                    state.playing ? AppIcons.pause : AppIcons.play,
                    size: 24,
                    semanticLabel: state.playing ? l10n.pause : l10n.play,
                  ),
                ),
                const SizedBox(width: 8),
                ForuiIconButton(
                  icon: AppIcons.skipNext,
                  size: 26,
                  buttonSize: FButtonSizeVariant.sm,
                  tooltip: l10n.nextAyah,
                  onPressed: hasRecord ? () => controller.step(1) : null,
                ),
                const SizedBox(width: 8),
                ForuiIconButton(
                  icon: AppIcons.delete,
                  size: 22,
                  buttonSize: FButtonSizeVariant.sm,
                  tooltip: l10n.clearPlayback,
                  onPressed: hasRecord ? () => controller.clear() : null,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  localizeNumerals(context, _clock(state.position)),
                  style: theme.textTheme.bodySmall,
                ),
                const Spacer(),
                Text(
                  localizeNumerals(context, _clock(state.duration)),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            _disclosure(
              context: context,
              l10n: l10n,
              theme: theme,
              state: state,
            ),
            const SizedBox(height: 8),
            _HifzPanel(state: state, chapter: chapter, initialAyah: widget.initialAyah),
          ],
        );
      },
    );
  }

  String _title(
    BuildContext context,
    PlaybackSnapshot state,
    int chapter,
  ) {
    final ayah = state.cursor?.ayah ?? 1;
    return surahAyahMessage(context, chapter, ayah);
  }

  Future<void> _openRange() async {
    final result = await showRangeSheet(
      context,
      chapter: widget.chapter,
      fallbackAyah: widget.initialAyah,
      initialDraft: widget.draft,
    );
    if (!mounted || result == null) return;
    if (result is RangePickRequest) {
      ref.read(rangePickProvider.notifier).state = RangePick(
        draft: result.draft,
        target: result.target,
        chapter: widget.chapter,
      );
      ref.read(readerProvider.notifier).hideChrome();
      Navigator.of(context).pop();
      return;
    }
    if (result is RangeConfirmed) {
      final controller = ref.read(audioControllerProvider);
      final reciter =
          controller.snapshot.reciter ?? ref.read(settingsProvider).reciter;
      await controller.playChapter(
        result.range.fromSurah,
        reciter: reciter,
        startAyah: result.range.fromAyah,
        range: result.range,
      );
    }
  }

  Widget _disclosure({
    required BuildContext context,
    required AppLocalizations l10n,
    required ThemeData theme,
    required PlaybackSnapshot state,
  }) {
    final range = state.range;
    final summary = range == null
        ? ''
        : localizeNumerals(
            context,
            '${range.fromSurah}:${range.fromAyah} - '
            '${range.toSurah}:${range.toAyah}'
            '${range.repeat ? ' · ${l10n.repeat}' : ''}',
          );
    return Semantics(
      button: true,
      label: l10n.range,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _openRange,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(
            alpha: 0.5,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
          child: Row(
            children: [
              Text(l10n.range, style: theme.textTheme.titleSmall),
              const Spacer(),
              if (summary.isNotEmpty)
                Text(
                  summary,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              const SizedBox(width: 6),
              Icon(
                AppIcons.chevronDown,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _reciterName(WidgetRef ref, int id) {
    for (final reciter in ref.watch(recitersProvider).valueOrNull ?? const []) {
      if (reciter.id == id) return reciter.name;
    }
    return null;
  }

  String _clock(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}


class _HifzPanel extends ConsumerWidget {
  const _HifzPanel({
    required this.state,
    required this.chapter,
    this.initialAyah,
  });

  final PlaybackSnapshot state;
  final int chapter;
  final int? initialAyah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ftheme = FTheme.of(context);
    final colors = ftheme.colors;
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(audioControllerProvider);
    final hasRecord = state.chapter != null;
    final range = state.range;
    final singleAyahRange = range != null &&
        range.fromSurah == range.toSurah &&
        range.fromAyah == range.toAyah;
    final repeating = range != null && range.repeat;
    final mode = !repeating
        ? 0
        : (singleAyahRange ? 1 : 2);
    final canRepeatRange = range != null && !singleAyahRange;
    final times = repeating ? range.repeatCount : 3;
    final timesCode = times ?? -1;
    const speeds = [0.75, 1.0, 1.25, 1.5];
    final speedValue = speeds.firstWhere(
      (value) => (settings.playbackSpeed - value).abs() < 0.01,
      orElse: () => 1.0,
    );

    final repeatItems = <String, int>{
      l10n.repeatOff: 0,
      l10n.repeatAyah: 1,
      if (canRepeatRange) l10n.repeatRange: 2,
    };
    final modeValue = repeatItems.containsValue(mode) ? mode : 0;

    Widget compactSwitch({
      required IconData icon,
      required String title,
      String? subtitle,
      required bool value,
      required ValueChanged<bool> onChanged,
    }) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Icon(icon, size: 17, color: colors.mutedForeground),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: ftheme.typography.body.sm.copyWith(
                        fontSize: 14.5,
                        height: 1.35,
                        color: colors.foreground,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        style: ftheme.typography.body.xs.copyWith(
                          fontSize: 11.5,
                          height: 1.35,
                          color: colors.mutedForeground,
                        ),
                      ),
                  ],
                ),
              ),
              FSwitch(value: value, onChange: onChanged),
            ],
          ),
        );

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(
        color: colors.muted.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FSelect<int>(
            control: FSelectControl<int>.lifted(
              value: modeValue,
              onChange: (value) {
                if (value == null) return;
                switch (value) {
                  case 0:
                    controller.clearRepeat();
                  case 1:
                    controller.repeatAyah(times: times);
                  case 2:
                    controller.repeatRange(times: times);
                }
              },
            ),
            items: repeatItems,
            enabled: hasRecord,
            label: Text(l10n.replayRepeat),
            contentConstraints: const FAutoWidthPortalConstraints(maxHeight: 240),
          ),
          if (modeValue != 0) ...[
            const SizedBox(height: 10),
            FSelect<int>(
              control: FSelectControl<int>.lifted(
                value: timesCode,
                onChange: (value) {
                  if (value == null) return;
                  final selected = value == -1 ? null : value;
                  if (modeValue == 1) {
                    controller.repeatAyah(times: selected);
                  } else {
                    controller.repeatRange(times: selected);
                  }
                },
              ),
              items: {
                for (final option in <int?>[1, 3, 5, 10, null])
                  (option?.toString() ?? l10n.repeatInfinite): option ?? -1,
              },
              label: Text(l10n.repeatTimes),
              contentConstraints: const FAutoWidthPortalConstraints(maxHeight: 240),
            ),
          ],
          const SizedBox(height: 10),
          FSelect<double>(
            control: FSelectControl<double>.lifted(
              value: speedValue,
              onChange: (speed) {
                if (speed == null) return;
                controller.setSpeed(speed);
                ref.read(settingsProvider.notifier).setPlaybackSpeed(speed);
              },
            ),
            items: {
              for (final speed in speeds)
                localizeNumerals(
                  context,
                  '${speed == 1.0 ? '1' : speed.toString()}×',
                ): speed,
            },
            label: Text(l10n.playbackSpeed),
            contentConstraints: const FAutoWidthPortalConstraints(maxHeight: 240),
          ),
          const SizedBox(height: 8),
          compactSwitch(
            icon: ref.watch(hideTextWhilePlayingProvider)
                ? AppIcons.visibilityOff
                : AppIcons.visibility,
            title: l10n.hideText,
            subtitle: l10n.hideTextHint,
            value: ref.watch(hideTextWhilePlayingProvider),
            onChanged: (value) => ref
                .read(hideTextWhilePlayingProvider.notifier)
                .state = value,
          ),
          compactSwitch(
            icon: AppIcons.follow,
            title: l10n.followRecitation,
            value: ref.watch(followPlaybackProvider),
            onChanged: (value) =>
                ref.read(followPlaybackProvider.notifier).state = value,
          ),
        ],
      ),
    );
  }
}

class _VinylDisc extends StatefulWidget {
  const _VinylDisc({
    required this.size,
    required this.playing,
    required this.label,
    required this.chapter,
  });

  final double size;
  final bool playing;
  final String label;
  final int chapter;

  @override
  State<_VinylDisc> createState() => _VinylDiscState();
}

class _VinylDiscState extends State<_VinylDisc>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );

  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = reduceMotionOf(context);
    _syncSpin();
  }

  @override
  void didUpdateWidget(covariant _VinylDisc oldWidget) {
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
    final scheme = Theme.of(context).colorScheme;
    final labelSize = widget.size * 0.46;
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: scheme.onSurface.withValues(alpha: 0.1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 22,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: RotationTransition(
        turns: _reduceMotion ? const AlwaysStoppedAnimation<double>(0) : _spin,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size.square(widget.size),
              painter: _VinylPainter(),
            ),
            Container(
              width: labelSize,
              height: labelSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.surface,
                border: Border.all(
                  color: scheme.outline.withValues(alpha: 0.5),
                ),
              ),
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(widget.size * 0.05),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      widget.label,
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontFamily: kArabicFontFamily,
                        fontSize: widget.size * 0.11,
                        height: 1.1,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VinylPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.35),
          radius: 1.1,
          colors: [Color(0xFF2B2B2F), Color(0xFF0A0A0B)],
        ).createShader(rect),
    );
    for (var i = 0; i < 16; i++) {
      canvas.drawCircle(
        center,
        radius * (0.48 + i * 0.031),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = Colors.white.withValues(alpha: 0.035),
      );
    }
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.92),
      -2.5,
      1.6,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.22
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.05),
    );
  }

  @override
  bool shouldRepaint(_VinylPainter oldDelegate) => false;
}
