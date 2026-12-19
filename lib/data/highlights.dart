import 'package:flutter/foundation.dart';
import 'package:sqlite3/sqlite3.dart' show Row;

import 'database.dart';

/// Fixed highlight palette. Stored by name so the schema stays readable.
enum HighlightColor { yellow, red, blue }

extension HighlightColorX on HighlightColor {
  String get id => name;

  /// QVP band colour (#RRGGBBAA) — soft enough that the ink stays readable
  /// over every paper theme.
  String get bandHex => switch (this) {
        HighlightColor.yellow => '#F2C94C80',
        HighlightColor.red => '#EB6B6680',
        HighlightColor.blue => '#5B9DF580',
      };

  static HighlightColor parse(String? value) => HighlightColor.values.firstWhere(
        (color) => color.name == value,
        orElse: () => HighlightColor.yellow,
      );
}

/// One highlight entry: a continuous span of words in Quran reading order.
/// A tap creates a one-word span; a hold-drag creates one span. Separate taps
/// stay separate entries even when their words are adjacent. A drag may cross
/// ayah boundaries (for example dragging right-to-left on an RTL line).
@immutable
class HighlightSpan {
  const HighlightSpan({
    required this.id,
    required this.page,
    required this.surah,
    required this.ayah,
    required this.startWord,
    required this.endSurah,
    required this.endAyah,
    required this.endWord,
    required this.color,
    required this.createdAt,
  });

  final int id;
  final int page;

  /// Start of the span (1-based words inside the ayah).
  final int surah;
  final int ayah;
  final int startWord;

  /// End of the span, inclusive.
  final int endSurah;
  final int endAyah;
  final int endWord;

  final HighlightColor color;
  final int createdAt;

  String get ayahKey => '$surah:$ayah';
  String get endAyahKey => '$endSurah:$endAyah';

  bool get isRange =>
      startWord != endWord || surah != endSurah || ayah != endAyah;

  bool get spansAyahs => surah != endSurah || ayah != endAyah;

  bool coversWord(int surah, int ayah, int word) {
    return compareWordPos(surah, ayah, word, this.surah, this.ayah, startWord) >= 0 &&
        compareWordPos(surah, ayah, word, endSurah, endAyah, endWord) <= 0;
  }

  bool overlapsWords(int s1, int a1, int w1, int s2, int a2, int w2) {
    return compareWordPos(s1, a1, w1, endSurah, endAyah, endWord) <= 0 &&
        compareWordPos(s2, a2, w2, surah, ayah, startWord) >= 0;
  }

  HighlightSpan copyWith({
    int? id,
    int? page,
    int? startWord,
    int? endWord,
    HighlightColor? color,
  }) {
    return HighlightSpan(
      id: id ?? this.id,
      page: page ?? this.page,
      surah: surah,
      ayah: ayah,
      startWord: startWord ?? this.startWord,
      endSurah: endSurah,
      endAyah: endAyah,
      endWord: endWord ?? this.endWord,
      color: color ?? this.color,
      createdAt: createdAt,
    );
  }

  @override
  String toString() =>
      'HighlightSpan($id $surah:$ayah $startWord - $endSurah:$endAyah $endWord ${color.name} p$page)';
}

/// Lexicographic reading order across surah, ayah and word.
int compareWordPos(int s1, int a1, int w1, int s2, int a2, int w2) {
  if (s1 != s2) return s1.compareTo(s2);
  if (a1 != a2) return a1.compareTo(a2);
  return w1.compareTo(w2);
}

/// Normalises a dragged range. Direction does not matter: dragging from word 4
/// back to word 2 gives 2–4, and dragging across ayahs orders the endpoints in
/// reading order.
(int, int) normalizedHighlightRange(int a, int b) => a <= b ? (a, b) : (b, a);

({
  int surah,
  int ayah,
  int startWord,
  int endSurah,
  int endAyah,
  int endWord,
}) normalizeHighlightSpan({
  required int startSurah,
  required int startAyah,
  required int startWord,
  required int endSurah,
  required int endAyah,
  required int endWord,
}) {
  final forward =
      compareWordPos(startSurah, startAyah, startWord, endSurah, endAyah, endWord) <= 0;
  if (forward) {
    return (
      surah: startSurah,
      ayah: startAyah,
      startWord: startWord,
      endSurah: endSurah,
      endAyah: endAyah,
      endWord: endWord,
    );
  }
  return (
    surah: endSurah,
    ayah: endAyah,
    startWord: endWord,
    endSurah: startSurah,
    endAyah: startAyah,
    endWord: startWord,
  );
}

class HighlightRepository {
  HighlightRepository(this.db);

  final WaraqDb db;

  static const _columns =
      'id, page, surah, ayah, start_word, end_surah, end_ayah, end_word, '
      'color, created_at';

  List<HighlightSpan> all() {
    final rows = db.db.select(
      'SELECT $_columns FROM highlights '
      'ORDER BY page, surah, ayah, start_word, id',
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  List<HighlightSpan> forPage(int page) => forPages([page]);

  List<HighlightSpan> forPages(Iterable<int> pages) {
    final list = pages.toSet().toList(growable: false);
    if (list.isEmpty) return const [];
    final placeholders = List.filled(list.length, '?').join(',');
    final rows = db.db.select(
      'SELECT $_columns FROM highlights WHERE page IN ($placeholders) '
      'ORDER BY surah, ayah, start_word, id',
      list,
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  /// Tapping a word: if any span covers it, that whole entry is removed.
  /// Otherwise a new one-word span is inserted in [color].
  /// Returns the removed span, or null when a new highlight was added.
  HighlightSpan? toggleWord({
    required int page,
    required int surah,
    required int ayah,
    required int word,
    required HighlightColor color,
  }) {
    for (final existing in all()) {
      if (existing.coversWord(surah, ayah, word)) {
        db.db.execute('DELETE FROM highlights WHERE id = ?', [existing.id]);
        return existing;
      }
    }
    _insert(
      page: page,
      surah: surah,
      ayah: ayah,
      startWord: word,
      endSurah: surah,
      endAyah: ayah,
      endWord: word,
      color: color,
    );
    return null;
  }

  /// Hold-drag: paints one connected span from start to end (inclusive,
  /// either direction, possibly across ayahs) and replaces anything overlapping
  /// it in reading order.
  HighlightSpan paintRange({
    required int page,
    required int startSurah,
    required int startAyah,
    required int startWord,
    required int endSurah,
    required int endAyah,
    required int endWord,
    required HighlightColor color,
  }) {
    final range = normalizeHighlightSpan(
      startSurah: startSurah,
      startAyah: startAyah,
      startWord: startWord,
      endSurah: endSurah,
      endAyah: endAyah,
      endWord: endWord,
    );
    for (final existing in all()) {
      if (existing.overlapsWords(
        range.surah,
        range.ayah,
        range.startWord,
        range.endSurah,
        range.endAyah,
        range.endWord,
      )) {
        db.db.execute('DELETE FROM highlights WHERE id = ?', [existing.id]);
      }
    }
    return _insert(
      page: page,
      surah: range.surah,
      ayah: range.ayah,
      startWord: range.startWord,
      endSurah: range.endSurah,
      endAyah: range.endAyah,
      endWord: range.endWord,
      color: color,
    );
  }

  int remove(int id) {
    db.db.execute('DELETE FROM highlights WHERE id = ?', [id]);
    return db.db.updatedRows;
  }

  int removeForPages(Iterable<int> pages) {
    final list = pages.toSet().toList(growable: false);
    if (list.isEmpty) return 0;
    final placeholders = List.filled(list.length, '?').join(',');
    db.db.execute('DELETE FROM highlights WHERE page IN ($placeholders)', list);
    return db.db.updatedRows;
  }

  /// Replaces every stored highlight with [spans], preserving ids and order.
  /// Used to roll back a cancelled highlight-mode session.
  void replaceAll(Iterable<HighlightSpan> spans) {
    db.db.execute('BEGIN;');
    try {
      db.db.execute('DELETE FROM highlights;');
      for (final span in spans) {
        db.db.execute(
          'INSERT INTO highlights (id, page, surah, ayah, start_word, end_surah, end_ayah, end_word, color, created_at) '
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [
            span.id,
            span.page,
            span.surah,
            span.ayah,
            span.startWord,
            span.endSurah,
            span.endAyah,
            span.endWord,
            span.color.id,
            span.createdAt,
          ],
        );
      }
      db.db.execute('COMMIT;');
    } on Object {
      db.db.execute('ROLLBACK;');
      rethrow;
    }
  }

  HighlightSpan _insert({
    required int page,
    required int surah,
    required int ayah,
    required int startWord,
    required int endSurah,
    required int endAyah,
    required int endWord,
    required HighlightColor color,
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    db.db.execute(
      'INSERT INTO highlights (page, surah, ayah, start_word, end_surah, end_ayah, end_word, color, created_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        page,
        surah,
        ayah,
        startWord,
        endSurah,
        endAyah,
        endWord,
        color.id,
        now,
      ],
    );
    final id = db.db.lastInsertRowId;
    return HighlightSpan(
      id: id,
      page: page,
      surah: surah,
      ayah: ayah,
      startWord: startWord,
      endSurah: endSurah,
      endAyah: endAyah,
      endWord: endWord,
      color: color,
      createdAt: now,
    );
  }

  HighlightSpan _fromRow(Row row) {
    final surah = row['surah'] as int;
    final ayah = row['ayah'] as int;
    return HighlightSpan(
      id: row['id'] as int,
      page: row['page'] as int,
      surah: surah,
      ayah: ayah,
      startWord: row['start_word'] as int,
      endSurah: (row['end_surah'] as int?) ?? surah,
      endAyah: (row['end_ayah'] as int?) ?? ayah,
      endWord: row['end_word'] as int,
      color: HighlightColorX.parse(row['color'] as String?),
      createdAt: row['created_at'] as int,
    );
  }
}
