import '../core/quran_meta.dart';
import '../data/database.dart';
import 'models.dart';
import 'qf_client.dart';

class SyncReport {
  const SyncReport({
    required this.at,
    this.updatedResources = 0,
    this.error,
    this.skipped = false,
  });

  final DateTime at;
  final int updatedResources;
  final String? error;
  final bool skipped;

  bool get ok => error == null;
}

class SyncService {
  SyncService({required this.db, required this.client});

  final WaraqDb db;
  final QfClient client;

  static const String resources =
      'translations:20;tafsirs:91,169;word_by_word_translations:59;chapter_recitations:7';

  DateTime? lastSync() {
    final rows = db.db.select(
      "SELECT last_sync_at FROM sync_state WHERE resource = 'global'",
    );
    if (rows.isEmpty) return null;
    final value = rows.first['last_sync_at'] as int?;
    if (value == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(value);
  }

  Future<SyncReport> update({bool force = false, Duration? maxAge}) async {
    final now = DateTime.now();
    final previous = lastSync();
    final age = maxAge ?? const Duration(days: 6);
    if (!force &&
        previous != null &&
        now.difference(previous) < age) {
      return SyncReport(at: previous, skipped: true);
    }
    if (!client.isConfigured) {
      return SyncReport(
        at: previous ?? now,
        error: 'The content service is not configured for this build.',
      );
    }

    try {
      final token = _token();
      final response = await client.sync(
        token: token,
        resources: resources,
        bootstrap: token == null,
      );

      final sync = response['sync'];
      final body = sync is Map
          ? {for (final entry in sync.entries) entry.key.toString(): entry.value}
          : response;
      final updated = await _applyChanges(
        _asList(body['mutations'] ?? response['sync.mutations']),
      );
      final nextToken = (body['next_sync_token'] ??
              response['next_sync_token'])
          ?.toString();
      _saveState(nextToken ?? token, now);
      return SyncReport(at: now, updatedResources: updated);
    } on ContentUnavailable catch (error) {
      return SyncReport(at: previous ?? now, error: error.message);
    } on Object catch (error) {
      return SyncReport(at: previous ?? now, error: error.toString());
    }
  }

  String? _token() {
    final rows = db.db.select(
      "SELECT sync_token FROM sync_state WHERE resource = 'global'",
    );
    if (rows.isEmpty) return null;
    return rows.first['sync_token'] as String?;
  }

  void _saveState(String? token, DateTime at) {
    db.db.execute(
      "INSERT INTO sync_state(resource, sync_token, last_sync_at) "
      "VALUES('global', ?, ?) ON CONFLICT(resource) DO UPDATE SET "
      'sync_token = excluded.sync_token, last_sync_at = excluded.last_sync_at',
      [token, at.millisecondsSinceEpoch],
    );
  }

  Future<int> _applyChanges(List<Object?> changes) async {
    var updated = 0;
    for (final raw in changes) {
      if (raw is! Map) continue;
      final change = {
        for (final entry in raw.entries) entry.key.toString(): entry.value,
      };
      final type = change['type']?.toString() ?? '';
      final group = change['resource_group']?.toString() ?? '';
      final id = _asInt(change['resource_id']);
      final snapshotUrl = change['snapshot_url']?.toString();

      if ((type == 'RESOURCE_CREATE' || type == 'RESOURCE_INVALIDATE') &&
          snapshotUrl != null &&
          id > 0) {
        if (group != 'translations' && group != 'tafsirs') continue;
        final snapshot = await client.snapshot(group, id);
        if (_applySnapshot(group, id, _asList(snapshot['records']))) {
          updated++;
        }
        continue;
      }

      final data = change['data'];
      if (data is Map &&
          (type == 'ROW_CREATE' || type == 'ROW_UPDATE') &&
          _applyRow(group, {
            for (final entry in data.entries)
              entry.key.toString(): entry.value,
          })) {
        updated++;
      }
    }
    return updated;
  }

  bool _applySnapshot(String group, int resourceId, List<Object?> records) {
    if (group == 'translations') {
      db.db.execute(
        'DELETE FROM translations WHERE edition = ?',
        [resourceId],
      );
      for (final record in records) {
        if (record is Map) _applyRow(group, _stringMap(record));
      }
      return true;
    }
    if (group == 'tafsirs') {
      db.db.execute('DELETE FROM tafsirs WHERE edition = ?', [resourceId]);
      for (final record in records) {
        if (record is Map) _applyRow(group, _stringMap(record));
      }
      return true;
    }
    return false;
  }

  bool _applyRow(String group, Map<String, Object?> data) {
    final key = (data['verse_key'] ?? data['ayah_key'] ?? '').toString();
    final edition = _asInt(data['resource_id'] ?? data['resource_content_id']);
    if (key.isEmpty || edition == 0) return false;

    if (group == 'translations') {
      final text = data['text']?.toString();
      if (text == null) return false;
      db.db.execute(
        'INSERT INTO translations(ayah_key, edition, lang, text, foot_notes) '
        'VALUES(?, ?, ?, ?, ?) ON CONFLICT(ayah_key, edition) DO UPDATE SET '
        'text = excluded.text',
        [
          key,
          edition,
          data['language_name']?.toString() ?? 'en',
          text,
          '[]',
        ],
      );
      return true;
    }

    if (group == 'tafsirs') {
      final text = data['text']?.toString();
      if (text == null) return false;
      final groupFrom = data['group_verse_key_from']?.toString();
      final groupTo = data['group_verse_key_to']?.toString();
      final ranged = groupFrom != null && groupTo != null
          ? ayahKeysInRange(groupFrom, groupTo)
          : const <String>[];
      final targets = ranged.isEmpty ? [key] : ranged;
      for (final ayahKey in targets) {
        db.db.execute(
          'INSERT INTO tafsirs(ayah_key, edition, text, group_from, group_to) '
          'VALUES(?, ?, ?, ?, ?) ON CONFLICT(ayah_key, edition) DO UPDATE SET '
          'text = excluded.text, group_from = excluded.group_from, '
          'group_to = excluded.group_to',
          [
            ayahKey,
            edition,
            text,
            groupFrom,
            groupTo,
          ],
        );
      }
      return true;
    }

    return false;
  }

  Map<String, Object?> _stringMap(Map<dynamic, dynamic> map) => {
        for (final entry in map.entries) entry.key.toString(): entry.value,
      };

  List<Object?> _asList(Object? value) {
    if (value is List) return value;
    if (value == null) return const [];
    return [value];
  }

  int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }
}
