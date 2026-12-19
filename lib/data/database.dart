import 'package:sqlite3/sqlite3.dart';

class WaraqDb {
  WaraqDb._(this.db);

  final Database db;

  static const int schemaVersion = 9;

  static WaraqDb open(String path) {
    final db = sqlite3.open(path);
    db.execute('PRAGMA journal_mode = WAL;');
    db.execute('PRAGMA foreign_keys = ON;');
    final instance = WaraqDb._(db);
    instance._migrate();
    return instance;
  }

  static WaraqDb inMemory() {
    final instance = WaraqDb._(sqlite3.openInMemory());
    instance._migrate();
    return instance;
  }

  void _migrate() {
    final current = db.select('PRAGMA user_version;').first.values.first as int;
    if (current >= schemaVersion) return;
    db.execute('BEGIN;');
    try {
      db.execute('''
        CREATE TABLE IF NOT EXISTS settings (
          key TEXT PRIMARY KEY,
          value TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS position (
          id INTEGER PRIMARY KEY CHECK (id = 1),
          page INTEGER NOT NULL,
          ayah_key TEXT,
          updated_at INTEGER NOT NULL
        );
        CREATE TABLE IF NOT EXISTS ayahs (
          ayah_key TEXT PRIMARY KEY,
          page INTEGER NOT NULL,
          surah INTEGER NOT NULL,
          ayah INTEGER NOT NULL,
          text TEXT NOT NULL
        );
        CREATE INDEX IF NOT EXISTS ayahs_page ON ayahs(page);
        CREATE INDEX IF NOT EXISTS ayahs_surah ON ayahs(surah, ayah);
        CREATE TABLE IF NOT EXISTS translations (
          ayah_key TEXT NOT NULL,
          edition INTEGER NOT NULL,
          lang TEXT NOT NULL,
          text TEXT NOT NULL,
          foot_notes TEXT,
          PRIMARY KEY (ayah_key, edition)
        );
        CREATE TABLE IF NOT EXISTS tafsirs (
          ayah_key TEXT NOT NULL,
          edition INTEGER NOT NULL,
          text TEXT NOT NULL,
          group_from TEXT,
          group_to TEXT,
          PRIMARY KEY (ayah_key, edition)
        );
        CREATE TABLE IF NOT EXISTS words (
          ayah_key TEXT NOT NULL,
          position INTEGER NOT NULL,
          lang TEXT NOT NULL,
          arabic TEXT,
          translit TEXT,
          gloss TEXT,
          audio_url TEXT,
          PRIMARY KEY (ayah_key, position, lang)
        );
        CREATE TABLE IF NOT EXISTS downloads (
          reciter INTEGER NOT NULL,
          chapter INTEGER NOT NULL,
          path TEXT,
          bytes INTEGER NOT NULL DEFAULT 0,
          state TEXT NOT NULL DEFAULT 'queued',
          progress REAL NOT NULL DEFAULT 0,
          segments TEXT,
          error TEXT,
          PRIMARY KEY (reciter, chapter)
        );
        CREATE TABLE IF NOT EXISTS search_history (
          query TEXT PRIMARY KEY,
          searched_at INTEGER NOT NULL,
          seq INTEGER NOT NULL DEFAULT 0
        );
        CREATE TABLE IF NOT EXISTS audio_resume (
          id INTEGER PRIMARY KEY CHECK (id = 1),
          reciter INTEGER NOT NULL,
          chapter INTEGER NOT NULL,
          position_ms INTEGER NOT NULL,
          ayah INTEGER,
          updated_at INTEGER NOT NULL
        );
        CREATE TABLE IF NOT EXISTS sync_state (
          resource TEXT PRIMARY KEY,
          sync_token TEXT,
          last_sync_at INTEGER,
          resource_version TEXT
        );
        CREATE TABLE IF NOT EXISTS editions (
          kind TEXT NOT NULL,
          id INTEGER NOT NULL,
          language TEXT NOT NULL,
          name TEXT NOT NULL,
          author TEXT,
          PRIMARY KEY (kind, id)
        );
        CREATE TABLE IF NOT EXISTS bookmarks (
          ayah_key TEXT PRIMARY KEY,
          surah INTEGER NOT NULL,
          ayah INTEGER NOT NULL,
          page INTEGER NOT NULL,
          position INTEGER NOT NULL,
          created_at INTEGER NOT NULL
        );
        CREATE INDEX IF NOT EXISTS bookmarks_position ON bookmarks(position);
        CREATE TABLE IF NOT EXISTS ayah_tajweed (
          ayah_key TEXT PRIMARY KEY,
          markup TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS page_tajweed (
          page INTEGER PRIMARY KEY,
          words TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS highlights (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          page INTEGER NOT NULL,
          surah INTEGER NOT NULL,
          ayah INTEGER NOT NULL,
          start_word INTEGER NOT NULL,
          end_word INTEGER NOT NULL,
          color TEXT NOT NULL CHECK (color IN ('yellow', 'red', 'blue')),
          created_at INTEGER NOT NULL
        );
        CREATE INDEX IF NOT EXISTS highlights_page ON highlights(page);
        CREATE INDEX IF NOT EXISTS highlights_ayah ON highlights(surah, ayah);
      ''');
      if (current == 1) {
        db.execute('ALTER TABLE words ADD COLUMN arabic TEXT;');
        db.execute('DELETE FROM words;');
      }
      final downloadColumns = db.select('PRAGMA table_info(downloads);');
      final hasSegments = downloadColumns.any(
        (row) => row['name'] == 'segments',
      );
      if (!hasSegments) {
        db.execute('ALTER TABLE downloads ADD COLUMN segments TEXT;');
      }
      if (!downloadColumns.any((row) => row['name'] == 'error')) {
        db.execute('ALTER TABLE downloads ADD COLUMN error TEXT;');
      }
      final highlightColumns = db.select('PRAGMA table_info(highlights);');
      if (highlightColumns.isNotEmpty) {
        if (!highlightColumns.any((row) => row['name'] == 'end_surah')) {
          db.execute('ALTER TABLE highlights ADD COLUMN end_surah INTEGER;');
          db.execute('UPDATE highlights SET end_surah = surah WHERE end_surah IS NULL;');
        }
        if (!highlightColumns.any((row) => row['name'] == 'end_ayah')) {
          db.execute('ALTER TABLE highlights ADD COLUMN end_ayah INTEGER;');
          db.execute('UPDATE highlights SET end_ayah = ayah WHERE end_ayah IS NULL;');
        }
      }
      db.execute('''
        CREATE VIRTUAL TABLE IF NOT EXISTS search_fts USING fts5(
          norm,
          ayah_key UNINDEXED,
          page UNINDEXED,
          tokenize = 'unicode61 remove_diacritics 2'
        );
      ''');
      db.execute('PRAGMA user_version = $schemaVersion;');
      db.execute('COMMIT;');
    } on Object {
      db.execute('ROLLBACK;');
      rethrow;
    }
  }

  void close() => db.dispose();
}
