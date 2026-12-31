import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/database.dart';
import 'normalize.dart';

@immutable
class SearchHit {
  const SearchHit({
    required this.ayahKey,
    required this.page,
    required this.text,
  });

  final String ayahKey;
  final int page;
  final String text;

  int get surah => int.parse(ayahKey.split(':').first);

  int get ayah => int.parse(ayahKey.split(':').last);

  @override
  String toString() => 'SearchHit($ayahKey p.$page)';
}

class SearchRepository {
  SearchRepository({required this.db, AssetBundle? bundle})
      : _bundle = bundle ?? rootBundle;

  final WaraqDb db;
  final AssetBundle _bundle;

  bool _indexed = false;

  bool get isIndexed => _indexed;

  Future<void> ensureIndexed() async {
    if (_indexed) return;
    final rows = db.db.select('SELECT COUNT(*) AS count FROM ayahs');
    final count = rows.first['count'] as int;
    if (count > 0) {
      _indexed = true;
      return;
    }
    await importBundledIndex();
  }

  Future<void> importBundledIndex() async {
    final data = await _bundle.loadString('assets/qvp/search_index.json');
    final decoded = jsonDecode(data);
    final ayahs = decoded is Map ? decoded['ayahs'] : decoded;
    if (ayahs is! List) {
      throw const FormatException('search_index.json must contain an "ayahs" list');
    }

    db.db.execute('BEGIN;');
    try {
      db.db.execute('DELETE FROM ayahs;');
      db.db.execute('DELETE FROM search_fts;');
      final insertAyah = db.db.prepare(
        'INSERT OR REPLACE INTO ayahs(ayah_key, page, surah, ayah, text) '
        'VALUES(?, ?, ?, ?, ?)',
      );
      final insertFts = db.db.prepare(
        'INSERT INTO search_fts(norm, ayah_key, page) VALUES(?, ?, ?)',
      );
      for (final raw in ayahs) {
        if (raw is! Map) continue;
        final key = raw['k']?.toString();
        final page = raw['p'];
        if (key == null || page is! int) continue;
        final parts = key.split(':');
        if (parts.length != 2) continue;
        final surah = int.tryParse(parts[0]);
        final ayah = int.tryParse(parts[1]);
        if (surah == null || ayah == null) continue;
        final text = (raw['t'] ?? '').toString();
        final norm = (raw['n'] ?? normalizeArabic(text)).toString();
        insertAyah.execute([key, page, surah, ayah, text]);
        insertFts.execute([norm, key, page]);
      }
      insertAyah.dispose();
      insertFts.dispose();
      db.db.execute('COMMIT;');
    } on Object {
      db.db.execute('ROLLBACK;');
      rethrow;
    }
    _indexed = true;
  }

  List<SearchHit> search(String query, {int limit = 100}) {
    final reference = parseAyahReference(query);
    if (reference != null) {
      final rows = db.db.select(
        'SELECT ayah_key AS key, page, text FROM ayahs '
        'WHERE surah = ? AND ayah = ? LIMIT 1',
        [reference.surah, reference.ayah],
      );
      return [
        for (final row in rows)
          SearchHit(
            ayahKey: row['key'] as String,
            page: row['page'] as int,
            text: row['text'] as String,
          ),
      ];
    }
    final match = ftsQuery(query);
    if (match.isEmpty) return const [];
    final rows = db.db.select(
      'SELECT f.ayah_key AS key, f.page AS page, a.text AS text '
      'FROM search_fts f JOIN ayahs a ON a.ayah_key = f.ayah_key '
      'WHERE search_fts MATCH ? ORDER BY rank LIMIT ?',
      [match, limit],
    );
    return [
      for (final row in rows)
        SearchHit(
          ayahKey: row['key'] as String,
          page: row['page'] as int,
          text: row['text'] as String,
        ),
    ];
  }

  List<String> history({int limit = 12}) {
    final rows = db.db.select(
      'SELECT query FROM search_history ORDER BY seq DESC LIMIT ?',
      [limit],
    );
    return [for (final row in rows) row['query'] as String];
  }

  void addHistory(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final next = db.db.select(
      'SELECT COALESCE(MAX(seq), 0) + 1 AS seq FROM search_history',
    ).first['seq'] as int;
    db.db.execute(
      'INSERT INTO search_history(query, searched_at, seq) VALUES(?, ?, ?) '
      'ON CONFLICT(query) DO UPDATE SET searched_at = excluded.searched_at, '
      'seq = excluded.seq',
      [trimmed, DateTime.now().millisecondsSinceEpoch, next],
    );
  }

  void removeHistory(String query) {
    db.db.execute('DELETE FROM search_history WHERE query = ?', [query]);
  }

  void clearHistory() {
    db.db.execute('DELETE FROM search_history;');
  }

  int get indexedAyahCount {
    final rows = db.db.select('SELECT COUNT(*) AS count FROM ayahs');
    return rows.first['count'] as int;
  }
}
