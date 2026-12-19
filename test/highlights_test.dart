import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/data/database.dart';
import 'package:waraq/data/highlights.dart';

HighlightSpan paintSameAyah(
  HighlightRepository repo, {
  required int page,
  required int surah,
  required int ayah,
  required int a,
  required int b,
  required HighlightColor color,
}) {
  return repo.paintRange(
    page: page,
    startSurah: surah,
    startAyah: ayah,
    startWord: a,
    endSurah: surah,
    endAyah: ayah,
    endWord: b,
    color: color,
  );
}

void main() {
  group('HighlightRepository', () {
    late WaraqDb db;
    late HighlightRepository repo;

    setUp(() {
      db = WaraqDb.inMemory();
      repo = HighlightRepository(db);
    });

    tearDown(() => db.close());

    test('tap adds a one-word span and tapping it again removes the entry', () {
      final removed = repo.toggleWord(
        page: 3,
        surah: 2,
        ayah: 255,
        word: 4,
        color: HighlightColor.yellow,
      );
      expect(removed, isNull);
      var all = repo.all();
      expect(all, hasLength(1));
      expect(all.single.startWord, 4);
      expect(all.single.endWord, 4);

      final removedAgain = repo.toggleWord(
        page: 3,
        surah: 2,
        ayah: 255,
        word: 4,
        color: HighlightColor.yellow,
      );
      expect(removedAgain, isNotNull);
      expect(repo.all(), isEmpty);
    });

    test('separate taps create separate entries even when adjacent', () {
      repo.toggleWord(
        page: 3,
        surah: 1,
        ayah: 2,
        word: 1,
        color: HighlightColor.yellow,
      );
      repo.toggleWord(
        page: 3,
        surah: 1,
        ayah: 2,
        word: 2,
        color: HighlightColor.yellow,
      );
      final all = repo.all();
      expect(all, hasLength(2));
      expect(all[0].startWord, 1);
      expect(all[1].startWord, 2);
    });

    test('drag paints one connected span in reading order either direction', () {
      final span = paintSameAyah(
        repo,
        page: 3,
        surah: 2,
        ayah: 255,
        a: 7,
        b: 3,
        color: HighlightColor.blue,
      );
      expect(span.startWord, 3);
      expect(span.endWord, 7);
      expect(span.isRange, isTrue);
      expect(repo.all(), hasLength(1));
    });

    test('drag right-to-left across an ayah boundary paints one span', () {
      final span = repo.paintRange(
        page: 2,
        startSurah: 2,
        startAyah: 2,
        startWord: 8,
        endSurah: 2,
        endAyah: 3,
        endWord: 4,
        color: HighlightColor.yellow,
      );
      expect(span.surah, 2);
      expect(span.ayah, 2);
      expect(span.startWord, 8);
      expect(span.endSurah, 2);
      expect(span.endAyah, 3);
      expect(span.endWord, 4);
      expect(span.spansAyahs, isTrue);
      expect(repo.all(), hasLength(1));
    });

    test('reverse drag across ayahs normalizes to reading order', () {
      final span = repo.paintRange(
        page: 2,
        startSurah: 2,
        startAyah: 3,
        startWord: 4,
        endSurah: 2,
        endAyah: 2,
        endWord: 8,
        color: HighlightColor.yellow,
      );
      expect(span.ayah, 2);
      expect(span.startWord, 8);
      expect(span.endAyah, 3);
      expect(span.endWord, 4);
    });

    test('drag replaces overlapping highlights and keeps unrelated ones', () {
      repo.toggleWord(
        page: 3,
        surah: 2,
        ayah: 255,
        word: 2,
        color: HighlightColor.yellow,
      );
      repo.toggleWord(
        page: 3,
        surah: 2,
        ayah: 255,
        word: 8,
        color: HighlightColor.red,
      );
      paintSameAyah(
        repo,
        page: 3,
        surah: 2,
        ayah: 255,
        a: 3,
        b: 6,
        color: HighlightColor.blue,
      );
      final all = repo.all();
      expect(all.map((h) => h.startWord), [2, 3, 8]);
      expect(all[1].color, HighlightColor.blue);
    });

    test('tapping any word inside a span removes the whole entry', () {
      paintSameAyah(
        repo,
        page: 3,
        surah: 2,
        ayah: 255,
        a: 2,
        b: 5,
        color: HighlightColor.red,
      );
      final removed = repo.toggleWord(
        page: 3,
        surah: 2,
        ayah: 255,
        word: 4,
        color: HighlightColor.red,
      );
      expect(removed?.startWord, 2);
      expect(removed?.endWord, 5);
      expect(repo.all(), isEmpty);
    });

    test('tapping a word in the second ayah removes a cross-ayah entry', () {
      repo.paintRange(
        page: 2,
        startSurah: 2,
        startAyah: 2,
        startWord: 8,
        endSurah: 2,
        endAyah: 3,
        endWord: 4,
        color: HighlightColor.yellow,
      );
      final removed = repo.toggleWord(
        page: 2,
        surah: 2,
        ayah: 3,
        word: 2,
        color: HighlightColor.yellow,
      );
      expect(removed, isNotNull);
      expect(repo.all(), isEmpty);
    });

    test('removeForPages only clears the visible page(s)', () {
      repo.toggleWord(
        page: 3,
        surah: 2,
        ayah: 255,
        word: 1,
        color: HighlightColor.yellow,
      );
      repo.toggleWord(
        page: 4,
        surah: 2,
        ayah: 256,
        word: 1,
        color: HighlightColor.yellow,
      );
      repo.toggleWord(
        page: 5,
        surah: 2,
        ayah: 257,
        word: 1,
        color: HighlightColor.yellow,
      );
      expect(repo.removeForPages([3, 4]), 2);
      expect(repo.all().map((h) => h.page), [5]);
    });
  });

  test('normalizedHighlightRange sorts either direction', () {
    expect(normalizedHighlightRange(5, 2), (2, 5));
    expect(normalizedHighlightRange(2, 5), (2, 5));
    expect(normalizedHighlightRange(3, 3), (3, 3));
  });

  test('compareWordPos orders surah, ayah, word', () {
    expect(compareWordPos(2, 3, 1, 2, 2, 9), greaterThan(0));
    expect(compareWordPos(1, 7, 9, 2, 1, 1), lessThan(0));
    expect(compareWordPos(2, 3, 1, 2, 3, 2), lessThan(0));
  });
  test('replaceAll restores a cancelled highlight-mode snapshot', () {
    final db = WaraqDb.inMemory();
    addTearDown(db.close);
    final repo = HighlightRepository(db);
    paintSameAyah(
      repo,
      page: 3,
      surah: 2,
      ayah: 255,
      a: 2,
      b: 4,
      color: HighlightColor.yellow,
    );
    final snapshot = repo.all();
    repo.toggleWord(
      page: 3,
      surah: 2,
      ayah: 255,
      word: 9,
      color: HighlightColor.blue,
    );
    expect(repo.all(), hasLength(2));
    repo.replaceAll(snapshot);
    final restored = repo.all();
    expect(restored, hasLength(1));
    expect(restored.single.id, snapshot.single.id);
    expect(restored.single.color, HighlightColor.yellow);
    expect(restored.single.startWord, 2);
    expect(restored.single.endWord, 4);
  });

}
