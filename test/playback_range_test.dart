import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/audio/playback_range.dart';
import 'package:waraq/core/quran_meta.dart';

void main() {
  group('wrappedAyahStep', () {
    test('moves within a surah', () {
      final next = wrappedAyahStep(2, 255, 1);
      expect(next.surah, 2);
      expect(next.ayah, 256);
    });

    test('steps back at the start of the mushaf to 114:6', () {
      final previous = wrappedAyahStep(1, 1, -1);
      expect(previous.surah, 114);
      expect(previous.ayah, 6);
    });

    test('steps forward at the end of the mushaf to 1:1', () {
      final next = wrappedAyahStep(114, 6, 1);
      expect(next.surah, 1);
      expect(next.ayah, 1);
    });

    test('crosses a surah boundary forwards', () {
      final next = wrappedAyahStep(1, 7, 1);
      expect(next.surah, 2);
      expect(next.ayah, 1);
    });

    test('crosses a surah boundary backwards', () {
      final previous = wrappedAyahStep(2, 1, -1);
      expect(previous.surah, 1);
      expect(previous.ayah, 7);
    });
  });

  group('PlaybackRange', () {
    test('accepts an ordered range', () {
      expect(
        const PlaybackRange(
          fromSurah: 112,
          fromAyah: 1,
          toSurah: 112,
          toAyah: 4,
        ).isValid,
        isTrue,
      );
    });

    test('rejects an inverted range', () {
      expect(
        const PlaybackRange(
          fromSurah: 2,
          fromAyah: 1,
          toSurah: 1,
          toAyah: 7,
        ).isValid,
        isFalse,
      );
    });

    test('withStart and withEnd keep the other end and repeat', () {
      const range = PlaybackRange(
        fromSurah: 1,
        fromAyah: 7,
        toSurah: 2,
        toAyah: 5,
        repeat: true,
      );
      final withStart = range.withStart(2, 3);
      expect(withStart.fromSurah, 2);
      expect(withStart.fromAyah, 3);
      expect(withStart.toSurah, 2);
      expect(withStart.toAyah, surahMeta(2).ayahs);
      expect(withStart.repeat, isTrue);
      final withEnd = range.withEnd(3, 9);
      expect(withEnd.fromSurah, 1);
      expect(withEnd.fromAyah, 7);
      expect(withEnd.toSurah, 3);
      expect(withEnd.toAyah, 9);
      expect(withEnd.repeat, isTrue);
    });

    test('accepts a cross-surah range', () {
      expect(
        const PlaybackRange(
          fromSurah: 1,
          fromAyah: 7,
          toSurah: 2,
          toAyah: 5,
          repeat: true,
        ).isValid,
        isTrue,
      );
    });
  });

  test('compareAyahPositions orders by surah then ayah', () {
    expect(compareAyahPositions(1, 7, 2, 1), lessThan(0));
    expect(compareAyahPositions(2, 1, 2, 2), lessThan(0));
    expect(compareAyahPositions(2, 2, 2, 2), 0);
  });

  test('repeatCount bounds passes and null repeats forever', () {
    const finite = PlaybackRange(
      fromSurah: 1,
      fromAyah: 1,
      toSurah: 1,
      toAyah: 7,
      repeat: true,
      repeatCount: 3,
    );
    expect(finite.shouldRepeatAgain(0), isTrue);
    expect(finite.shouldRepeatAgain(1), isTrue);
    expect(finite.shouldRepeatAgain(2), isTrue);
    expect(finite.shouldRepeatAgain(3), isFalse);
    const endless = PlaybackRange(
      fromSurah: 1,
      fromAyah: 1,
      toSurah: 1,
      toAyah: 7,
      repeat: true,
    );
    expect(endless.shouldRepeatAgain(999), isTrue);
    const once = PlaybackRange(
      fromSurah: 1,
      fromAyah: 1,
      toSurah: 1,
      toAyah: 1,
      repeat: true,
      repeatCount: 1,
    );
    expect(once.shouldRepeatAgain(1), isFalse);
    const off = PlaybackRange(fromSurah: 1, fromAyah: 1, toSurah: 1, toAyah: 1);
    expect(off.shouldRepeatAgain(0), isFalse);
  });
}
