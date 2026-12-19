import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/adaptive.dart';
import '../app/adaptive_menu.dart';
import '../app/app_icons.dart';
import '../app/labels.dart';
import '../app/numerals.dart';
import '../app/providers.dart';
import '../l10n/app_localizations.dart';
import '../core/quran_meta.dart';
import 'playback_range.dart';

sealed class RangeSheetResult {
  const RangeSheetResult();
}

class RangeConfirmed extends RangeSheetResult {
  const RangeConfirmed(this.range);

  final PlaybackRange range;
}

class RangePickRequest extends RangeSheetResult {
  const RangePickRequest({required this.draft, required this.target});

  final PlaybackRange draft;
  final RangePickTarget target;
}

Future<RangeSheetResult?> showRangeSheet(
  BuildContext context, {
  required int chapter,
  int? fallbackAyah,
  PlaybackRange? initialDraft,
}) {
  final media = MediaQuery.of(context);
  final heightFactor =
      ((330 + 19 + media.padding.bottom + 20) / media.size.height)
          .clamp(0.4, 0.85);
  return showAdaptiveSheet<RangeSheetResult>(
    context,
    heightFactor: heightFactor,
    builder: (context) => _RangeSheet(
      chapter: chapter,
      fallbackAyah: fallbackAyah,
      initialDraft: initialDraft,
    ),
  );
}

class _RangeSheet extends ConsumerStatefulWidget {
  const _RangeSheet({
    required this.chapter,
    this.fallbackAyah,
    this.initialDraft,
  });

  final int chapter;
  final int? fallbackAyah;
  final PlaybackRange? initialDraft;

  @override
  ConsumerState<_RangeSheet> createState() => _RangeSheetState();
}

class _RangeSheetState extends ConsumerState<_RangeSheet> {
  late int _fromSurah;
  late int _fromAyah;
  late int _toSurah;
  late int _toAyah;
  late bool _repeat;

  @override
  void initState() {
    super.initState();
    final state = ref.read(audioControllerProvider).snapshot;
    final range = widget.initialDraft ?? state.range;
    final chapter = range?.fromSurah ?? state.chapter ?? widget.chapter;
    _fromSurah = range?.fromSurah ?? chapter;
    _fromAyah = range?.fromAyah ??
        state.cursor?.ayah ??
        widget.fallbackAyah ??
        1;
    _toSurah = range?.toSurah ?? chapter;
    _toAyah = range?.toAyah ?? surahMeta(chapter).ayahs;
    _repeat = range?.repeat ?? false;
    _fromAyah = _fromAyah.clamp(1, surahMeta(_fromSurah).ayahs);
    _toAyah = _toAyah.clamp(1, surahMeta(_toSurah).ayahs);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final fromAyahs = surahMeta(_fromSurah).ayahs;
    final toAyahs = surahMeta(_toSurah).ayahs;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Text(
          l10n.range,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 16),
        _label(l10n.from, theme),
        const SizedBox(height: 6),
        _surahAyahRow(
          surah: _fromSurah,
          ayah: _fromAyah.clamp(1, fromAyahs),
          ayahCount: fromAyahs,
          onSurah: (surah) => setState(() {
            _fromSurah = surah;
            _fromAyah = _fromAyah.clamp(1, surahMeta(surah).ayahs);
            _toSurah = surah;
            _toAyah = surahMeta(surah).ayahs;
          }),
          onAyah: (ayah) => setState(() => _fromAyah = ayah),
          onPick: () => _pick(RangePickTarget.start),
        ),
        const SizedBox(height: 12),
        _label(l10n.to, theme),
        const SizedBox(height: 6),
        _surahAyahRow(
          surah: _toSurah,
          ayah: _toAyah.clamp(1, toAyahs),
          ayahCount: toAyahs,
          onSurah: (surah) => setState(() {
            _toSurah = surah;
            _toAyah = surahMeta(surah).ayahs;
          }),
          onAyah: (ayah) => setState(() => _toAyah = ayah),
          onPick: () => _pick(RangePickTarget.end),
        ),
        const SizedBox(height: 14),
        AdaptiveSegmented<bool>(
          value: _repeat,
          onChanged: (repeat) => setState(() => _repeat = repeat),
          children: {
            false: Text(l10n.once),
            true: Text(l10n.repeat),
          },
        ),
        const SizedBox(height: 14),
        _confirmButton(l10n),
      ],
    );
  }

  Widget _label(String text, ThemeData theme) {
    return Text(
      text,
      style: theme.textTheme.labelMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }

  Widget _surahAyahRow({
    required int surah,
    required int ayah,
    required int ayahCount,
    required ValueChanged<int> onSurah,
    required ValueChanged<int> onAyah,
    required VoidCallback onPick,
  }) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: AdaptiveMenuField<int>(
            value: surah,
            items: [for (var value = 1; value <= 114; value++) value],
            labelOf: (value) => localizeNumerals(
              context,
              '$value ${surahDisplayName(context, value)}',
            ),
            onChanged: onSurah,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: AdaptiveMenuField<int>(
            value: ayah,
            items: [for (var value = 1; value <= ayahCount; value++) value],
            labelOf: (value) => formatNumerals(context, value),
            onChanged: onAyah,
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          onPressed: onPick,
          tooltip: AppLocalizations.of(context).pickOnMushaf,
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 40, height: 36),
          icon: Icon(
            AppIcons.search,
            size: 20,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  void _pick(RangePickTarget target) {
    Navigator.of(context).pop(
      RangePickRequest(draft: _draft(), target: target),
    );
  }

  Widget _confirmButton(AppLocalizations l10n) {
    if (useCupertino) {
      return CupertinoButton.filled(
        borderRadius: BorderRadius.circular(14),
        padding: const EdgeInsets.symmetric(vertical: 14),
        onPressed: () => _confirm(l10n),
        child: Text(l10n.confirm),
      );
    }
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: () => _confirm(l10n),
        child: Text(l10n.confirm),
      ),
    );
  }

  PlaybackRange _draft() {
    return PlaybackRange(
      fromSurah: _fromSurah,
      fromAyah: _fromAyah.clamp(1, surahMeta(_fromSurah).ayahs),
      toSurah: _toSurah,
      toAyah: _toAyah.clamp(1, surahMeta(_toSurah).ayahs),
      repeat: _repeat,
    );
  }

  void _confirm(AppLocalizations l10n) {
    var fromSurah = _fromSurah;
    var fromAyah = _fromAyah.clamp(1, surahMeta(fromSurah).ayahs);
    var toSurah = _toSurah;
    var toAyah = _toAyah.clamp(1, surahMeta(toSurah).ayahs);
    if (compareAyahPositions(fromSurah, fromAyah, toSurah, toAyah) > 0) {
      final swapSurah = fromSurah;
      final swapAyah = fromAyah;
      fromSurah = toSurah;
      fromAyah = toAyah;
      toSurah = swapSurah;
      toAyah = swapAyah;
    }
    Navigator.of(context).pop(
      RangeConfirmed(
        PlaybackRange(
          fromSurah: fromSurah,
          fromAyah: fromAyah,
          toSurah: toSurah,
          toAyah: toAyah,
          repeat: _repeat,
        ),
      ),
    );
  }
}
