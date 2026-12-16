import 'database.dart';

class AudioResume {
  const AudioResume({
    required this.reciter,
    required this.chapter,
    required this.positionMs,
    this.ayah,
  });

  final int reciter;
  final int chapter;
  final int positionMs;
  final int? ayah;
}

class AudioResumeRepository {
  AudioResumeRepository(this.db);

  final WaraqDb db;

  AudioResume? load() {
    final rows = db.db.select(
      'SELECT reciter, chapter, position_ms, ayah FROM audio_resume WHERE id = 1',
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return AudioResume(
      reciter: row['reciter'] as int,
      chapter: row['chapter'] as int,
      positionMs: row['position_ms'] as int,
      ayah: row['ayah'] as int?,
    );
  }

  void save(
    int reciter,
    int chapter,
    int positionMs, {
    int? ayah,
  }) {
    db.db.execute(
      'INSERT INTO audio_resume(id, reciter, chapter, position_ms, ayah, updated_at) '
      'VALUES(1, ?, ?, ?, ?, ?) ON CONFLICT(id) DO UPDATE SET '
      'reciter = excluded.reciter, chapter = excluded.chapter, '
      'position_ms = excluded.position_ms, ayah = excluded.ayah, '
      'updated_at = excluded.updated_at',
      [reciter, chapter, positionMs, ayah, DateTime.now().millisecondsSinceEpoch],
    );
  }

  void clear() {
    db.db.execute('DELETE FROM audio_resume WHERE id = 1');
  }
}
