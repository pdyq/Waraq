import 'package:flutter/foundation.dart';

import '../core/quran_meta.dart';

/// A playback range spanning one or more surahs, from [fromSurah]:[fromAyah] to
/// [toSurah]:[toAyah] inclusive. [repeat] loops the range endlessly instead of
/// stopping at its end.
@immutable
class PlaybackRange {
  const PlaybackRange({
    required this.fromSurah,
    required this.fromAyah,
    required this.toSurah,
    required this.toAyah,
    this.repeat = false,
    this.repeatCount,
  });

  final int fromSurah;
  final int fromAyah;
  final int toSurah;
  final int toAyah;
  final bool repeat;

  /// How many passes to play when [repeat] is true. Null means repeat forever.
  final int? repeatCount;

  /// Whether another pass should run after [completedPasses] passes.
  bool shouldRepeatAgain(int completedPasses) {
    if (!repeat) return false;
    final limit = repeatCount;
    return limit == null || limit <= 0 || completedPasses < limit;
  }

  PlaybackRange copyWith({bool? repeat, int? repeatCount, bool clearRepeatCount = false}) {
    return PlaybackRange(
      fromSurah: fromSurah,
      fromAyah: fromAyah,
      toSurah: toSurah,
      toAyah: toAyah,
      repeat: repeat ?? this.repeat,
      repeatCount: clearRepeatCount ? null : (repeatCount ?? this.repeatCount),
    );
  }

  /// Sets the start and moves the end to the last ayah of the same surah.
  PlaybackRange withStart(int surah, int ayah) => PlaybackRange(
        fromSurah: surah,
        fromAyah: ayah,
        toSurah: surah,
        toAyah: surahMeta(surah).ayahs,
        repeat: repeat,
        repeatCount: repeatCount,
      );

  PlaybackRange withEnd(int surah, int ayah) => PlaybackRange(
        fromSurah: fromSurah,
        fromAyah: fromAyah,
        toSurah: surah,
        toAyah: ayah,
        repeat: repeat,
        repeatCount: repeatCount,
      );

  bool get isValid =>
      fromSurah >= 1 &&
      fromSurah <= 114 &&
      toSurah >= 1 &&
      toSurah <= 114 &&
      fromAyah >= 1 &&
      fromAyah <= surahMeta(fromSurah).ayahs &&
      toAyah >= 1 &&
      toAyah <= surahMeta(toSurah).ayahs &&
      compareAyahPositions(fromSurah, fromAyah, toSurah, toAyah) <= 0;

  @override
  bool operator ==(Object other) =>
      other is PlaybackRange &&
      other.fromSurah == fromSurah &&
      other.fromAyah == fromAyah &&
      other.toSurah == toSurah &&
      other.toAyah == toAyah &&
      other.repeat == repeat &&
      other.repeatCount == repeatCount;

  @override
  int get hashCode =>
      Object.hash(fromSurah, fromAyah, toSurah, toAyah, repeat, repeatCount);

  @override
  String toString() =>
      '$fromSurah:$fromAyah-$toSurah:$toAyah${repeat ? ' repeat${repeatCount ?? ''}' : ''}';
}

/// Which end of the range a mushaf tap is meant to set.
enum RangePickTarget { start, end }

/// A range being edited while the user picks one of its ends on the mushaf.
@immutable
class RangePick {
  const RangePick({
    required this.draft,
    required this.target,
    required this.chapter,
  });

  final PlaybackRange draft;
  final RangePickTarget target;

  /// The surah shown as a fallback when the draft has no useful context.
  final int chapter;
}

/// Orders two (surah, ayah) positions within the 114-surah mushaf.
int compareAyahPositions(int surahA, int ayahA, int surahB, int ayahB) {
  if (surahA != surahB) return surahA.compareTo(surahB);
  return ayahA.compareTo(ayahB);
}

/// Moves one ayah forwards ([delta] > 0) or backwards ([delta] < 0), wrapping
/// across surah boundaries so 1:1 steps back to the last ayah of 114 and the
/// final ayah steps to 1:1.
({int surah, int ayah}) wrappedAyahStep(int surah, int ayah, int delta) {
  var currentSurah = surah.clamp(1, 114);
  var currentAyah = ayah.clamp(1, surahMeta(currentSurah).ayahs);
  if (delta == 0) return (surah: currentSurah, ayah: currentAyah);
  final step = delta > 0 ? 1 : -1;
  var remaining = delta.abs();

  while (remaining > 0) {
    currentAyah += step;
    if (currentAyah < 1) {
      currentSurah = currentSurah == 1 ? 114 : currentSurah - 1;
      currentAyah = surahMeta(currentSurah).ayahs;
    } else if (currentAyah > surahMeta(currentSurah).ayahs) {
      currentSurah = currentSurah == 114 ? 1 : currentSurah + 1;
      currentAyah = 1;
    }
    remaining--;
  }

  return (surah: currentSurah, ayah: currentAyah);
}
