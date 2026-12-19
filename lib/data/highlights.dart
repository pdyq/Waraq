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

/// One highlight entry: a continuous span of words inside a single ayah.
/// A tap creates a one-word span; a hold-drag creates one span. Separate taps
/// stay separate entries even when their words are adjacent.
@immutable
class HighlightSpan {
  const HighlightSpan({
    required this.id,
    required this.page,
    required this.surah,
    required this.ayah,
    required this.startWord,
    required this.endWord,
    required this.color,
    required this.createdAt,
  });

  final int id;
  final int page;
  final int surah;
  final int ayah;

  /// 1-based word positions inside the ayah, inclusive.
  final int startWord;
  final int endWord;
  final HighlightColor color;
  final int createdAt;

  String get ayahKey => '$surah:$ayah';
  bool get isRange => startWord != endWord;
  bool coversWord(int word) => word >= startWord && word <= endWord;
  bool overlaps(int start, int end) => !(endWord < start || startWord > end);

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
      endWord: endWord ?? this.endWord,
      color: color ?? this.color,
      createdAt: createdAt,
    );
  }

  @override
  String toString() =>
      'HighlightSpan($id $surah:$ayah $startWord-$endWord ${color.name} p$page)';
}

/// Normalises a dragged range. Direction does not matter: dragging from word 4
/// back to word 2 gives 2–4.
(int, int) normalizedHighlightRange(int a, int b) => a <= b ? (a, b) : (b, a);

class HighlightRepository {
  HighlightRepository(this.db);

  final WaraqDb db;

  List<HighlightSpan> all() {
    final rows = db.db.select(
      'SELECT id, page, surah, ayah, start_word, end_word, color, created_at '
      'FROM highlights ORDER BY page, surah, ayah, start_word, id',
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  List<HighlightSpan> forPage(int page) => forPages([page]);

  List<HighlightSpan> forPages(Iterable<int> pages) {
    final list = pages.toSet().toList(growable: false);
    if (list.isEmpty) return const [];
    final placeholders = List.filled(list.length, '?').join(',');
    final rows = db.db.select(
      'SELECT id, page, surah, ayah, start_word, end_word, color, created_at '
      'FROM highlights WHERE page IN ($placeholders) '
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
    final rows = db.db.select(
      'SELECT id, page, surah, ayah, start_word, end_word, color, created_at '
      'FROM highlights WHERE surah = ? AND ayah = ? '
      'AND start_word <= ? AND end_word >= ? ORDER BY id LIMIT 1',
      [surah, ayah, word, word],
    );
    if (rows.isNotEmpty) {
      final existing = _fromRow(rows.first);
      db.db.execute('DELETE FROM highlights WHERE id = ?', [existing.id]);
      return existing;
    }
    _insert(page, surah, ayah, word, word, color);
    return null;
  }

  /// Hold-drag: paints one connected span over [a]..[b] (inclusive) and
  /// replaces any existing spans in the same ayah that overlap it.
  HighlightSpan paintRange({
    required int page,
    required int surah,
    required int ayah,
    required int a,
    required int b,
    required HighlightColor color,
  }) {
    final (start, end) = normalizedHighlightRange(a, b);
    db.db.execute(
      'DELETE FROM highlights WHERE surah = ? AND ayah = ? '
      'AND NOT (end_word < ? OR start_word > ?)',
      [surah, ayah, start, end],
    );
    return _insert(page, surah, ayah, start, end, color);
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

  HighlightSpan _insert(
    int page,
    int surah,
    int ayah,
    int start,
    int end,
    HighlightColor color,
  ) {
    final now = DateTime.now().millisecondsSinceEpoch;
    db.db.execute(
      'INSERT INTO highlights (page, surah, ayah, start_word, end_word, color, created_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?)',
      [page, surah, ayah, start, end, color.id, now],
    );
    final id = db.db.lastInsertRowId;
    return HighlightSpan(
      id: id,
      page: page,
      surah: surah,
      ayah: ayah,
      startWord: start,
      endWord: end,
      color: color,
      createdAt: now,
    );
  }

  HighlightSpan _fromRow(Row row) => HighlightSpan(
        id: row['id'] as int,
        page: row['page'] as int,
        surah: row['surah'] as int,
        ayah: row['ayah'] as int,
        startWord: row['start_word'] as int,
        endWord: row['end_word'] as int,
        color: HighlightColorX.parse(row['color'] as String?),
        createdAt: row['created_at'] as int,
      );
}
