import 'package:flutter/foundation.dart';

import '../core/refs.dart';
import 'database.dart';

@immutable
class Bookmark {
  const Bookmark({
    required this.key,
    required this.surah,
    required this.ayah,
    required this.page,
  });

  final String key;
  final int surah;
  final int ayah;
  final int page;

  AyahRef get ref => AyahRef(surah, ayah);
}

class BookmarkRepository {
  BookmarkRepository(this.db);

  final WaraqDb db;

  List<Bookmark> all() {
    final rows = db.db.select(
      'SELECT ayah_key, surah, ayah, page FROM bookmarks '
      'ORDER BY position, created_at',
    );
    return [
      for (final row in rows)
        Bookmark(
          key: row['ayah_key'] as String,
          surah: row['surah'] as int,
          ayah: row['ayah'] as int,
          page: row['page'] as int,
        ),
    ];
  }

  bool contains(String key) {
    final rows = db.db.select(
      'SELECT 1 FROM bookmarks WHERE ayah_key = ? LIMIT 1',
      [key],
    );
    return rows.isNotEmpty;
  }

  void add(AyahRef ref, {required int page}) {
    final rows = db.db.select(
      'SELECT COALESCE(MAX(position), -1) + 1 AS next FROM bookmarks',
    );
    final position = rows.first['next'] as int;
    db.db.execute(
      'INSERT OR REPLACE INTO bookmarks(ayah_key, surah, ayah, page, position, '
      'created_at) VALUES(?, ?, ?, ?, ?, ?)',
      [
        ref.key,
        ref.surah,
        ref.ayah,
        page,
        position,
        DateTime.now().millisecondsSinceEpoch,
      ],
    );
  }

  void remove(String key) {
    db.db.execute('DELETE FROM bookmarks WHERE ayah_key = ?', [key]);
  }

  void toggle(AyahRef ref, {required int page}) {
    if (contains(ref.key)) {
      remove(ref.key);
    } else {
      add(ref, page: page);
    }
  }

  /// Replaces every stored bookmark with [bookmarks], preserving their order.
  void replaceAll(List<Bookmark> bookmarks) {
    db.db.execute('BEGIN;');
    try {
      db.db.execute('DELETE FROM bookmarks;');
      final now = DateTime.now().millisecondsSinceEpoch;
      for (var i = 0; i < bookmarks.length; i++) {
        final bookmark = bookmarks[i];
        db.db.execute(
          'INSERT INTO bookmarks(ayah_key, surah, ayah, page, position, '
          'created_at) VALUES(?, ?, ?, ?, ?, ?)',
          [
            bookmark.key,
            bookmark.surah,
            bookmark.ayah,
            bookmark.page,
            i,
            now,
          ],
        );
      }
      db.db.execute('COMMIT;');
    } on Object {
      db.db.execute('ROLLBACK;');
      rethrow;
    }
  }

  void saveOrder(List<Bookmark> ordered) {
    db.db.execute('BEGIN;');
    try {
      final update = db.db.prepare(
        'UPDATE bookmarks SET position = ? WHERE ayah_key = ?',
      );
      for (var i = 0; i < ordered.length; i++) {
        update.execute([i, ordered[i].key]);
      }
      update.dispose();
      db.db.execute('COMMIT;');
    } on Object {
      db.db.execute('ROLLBACK;');
      rethrow;
    }
  }
}
