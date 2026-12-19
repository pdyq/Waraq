import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/data/database.dart';
import 'package:waraq/data/highlights.dart';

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
      final span = repo.paintRange(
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
      repo.paintRange(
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

    test('tapping any word inside a multi-word span removes the whole entry', () {
      repo.paintRange(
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
}
