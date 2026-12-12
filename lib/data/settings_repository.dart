import 'database.dart';
import 'settings.dart';

class SettingsRepository {
  SettingsRepository(this.db);

  final WaraqDb db;

  static const String _key = 'settings';

  WaraqSettings load() {
    final rows = db.db.select(
      'SELECT value FROM settings WHERE key = ?',
      [_key],
    );
    if (rows.isEmpty) return const WaraqSettings();
    final raw = rows.first['value'] as String;
    try {
      return WaraqSettings.decode(raw);
    } on Object {
      return const WaraqSettings();
    }
  }

  void save(WaraqSettings settings) {
    db.db.execute(
      'INSERT INTO settings(key, value) VALUES(?, ?) '
      'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
      [_key, settings.encode()],
    );
  }
}

class ReadingPosition {
  const ReadingPosition({required this.page, this.ayahKey});

  final int page;
  final String? ayahKey;

  @override
  String toString() => 'ReadingPosition(page: $page, ayah: $ayahKey)';
}

class PositionRepository {
  PositionRepository(this.db);

  final WaraqDb db;

  ReadingPosition? load() {
    final rows = db.db.select(
      'SELECT page, ayah_key FROM position WHERE id = 1',
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return ReadingPosition(
      page: row['page'] as int,
      ayahKey: row['ayah_key'] as String?,
    );
  }

  void save(int page, {String? ayahKey}) {
    db.db.execute(
      'INSERT INTO position(id, page, ayah_key, updated_at) VALUES(1, ?, ?, ?) '
      'ON CONFLICT(id) DO UPDATE SET page = excluded.page, '
      'ayah_key = excluded.ayah_key, updated_at = excluded.updated_at',
      [page, ayahKey, DateTime.now().millisecondsSinceEpoch],
    );
  }
}
