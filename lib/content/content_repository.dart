import 'dart:convert';

import '../core/quran_meta.dart';
import '../data/database.dart';
import '../core/refs.dart';
import 'models.dart';
import 'qf_client.dart';
import 'quran_text.dart';
import 'wbw_words.dart';

class ContentRepository {
  ContentRepository({required this.db, required this.client});

  final WaraqDb db;
  final QfClient client;

  Future<AyahContent> ayah(
    String key, {
    required int translationEdition,
    int? secondTranslationEdition,
    required int tafsirEdition,
    String language = 'en',
    bool allowNetwork = true,
  }) async {
    final second = secondTranslationEdition == translationEdition
        ? null
        : secondTranslationEdition;
    final cached = cachedAyah(
      key,
      translationEdition: translationEdition,
      tafsirEdition: tafsirEdition,
      language: language,
    );
    final complete = cached.translations
            .any((item) => item.edition == translationEdition) &&
        (second == null ||
            cached.translations.any((item) => item.edition == second)) &&
        cached.tafsir != null &&
        cached.tafsir!.groupFrom != null &&
        cached.tafsir!.groupTo != null &&
        cached.words.isNotEmpty &&
        cached.tajweed != null;
    if (complete || !allowNetwork || !client.isConfigured) return cached;

    try {
      final fresh = await client.ayah(
        key,
        translationEdition: translationEdition,
        tafsirEdition: tafsirEdition,
        language: language,
      );
      _store(fresh, language: language);
      if (second != null &&
          !cached.translations.any((item) => item.edition == second)) {
        try {
          final extra = await client.ayah(
            key,
            translationEdition: second,
            tafsirEdition: tafsirEdition,
            language: language,
          );
          _store(extra, language: language);
        } on Object {
          // The primary translation is still usable if the second fetch fails.
        }
      }
      return cachedAyah(
        key,
        translationEdition: translationEdition,
        tafsirEdition: tafsirEdition,
        language: language,
      );
    } on ContentUnavailable {
      if (cached.isEmpty) rethrow;
      return cached;
    }
  }

  AyahContent cachedAyah(
    String key, {
    required int translationEdition,
    required int tafsirEdition,
    String language = 'en',
  }) {
    final translations = <VerseTranslation>[];
    for (final row in db.db.select(
      'SELECT edition, text, foot_notes FROM translations WHERE ayah_key = ?',
      [key],
    )) {
      final notes = row['foot_notes'] as String?;
      translations.add(
        VerseTranslation(
          edition: row['edition'] as int,
          text: row['text'] as String,
          footNotes: notes == null
              ? const []
              : (jsonDecode(notes) as List).cast<String>(),
        ),
      );
    }

    VerseTafsir? tafsir;
    final tafsirRows = db.db.select(
      'SELECT edition, text, group_from, group_to FROM tafsirs WHERE ayah_key = ? AND edition = ?',
      [key, tafsirEdition],
    );
    if (tafsirRows.isNotEmpty) {
      final row = tafsirRows.first;
      tafsir = VerseTafsir(
        edition: row['edition'] as int,
        text: row['text'] as String,
        groupFrom: row['group_from'] as String?,
        groupTo: row['group_to'] as String?,
      );
    } else {
      // A grouped tafsir may only be stored under the first ayah of its
      // passage (for example after Content Sync); match the whole range.
      final keyRef = _tryAyahRef(key);
      if (keyRef != null) {
        final rows = db.db.select(
          'SELECT edition, text, group_from, group_to FROM tafsirs '
          'WHERE edition = ? AND group_from IS NOT NULL '
          'AND group_to IS NOT NULL',
          [tafsirEdition],
        );
        for (final row in rows) {
          final from = _tryAyahRef(row['group_from'] as String?);
          final to = _tryAyahRef(row['group_to'] as String?);
          if (from == null || to == null) continue;
          if (keyRef.compareTo(from) >= 0 && keyRef.compareTo(to) <= 0) {
            tafsir = VerseTafsir(
              edition: row['edition'] as int,
              text: row['text'] as String,
              groupFrom: row['group_from'] as String?,
              groupTo: row['group_to'] as String?,
            );
            break;
          }
        }
      }
    }

    final words = [
      for (final row in db.db.select(
        'SELECT position, arabic, translit, gloss, audio_url FROM words '
        'WHERE ayah_key = ? AND lang = ? ORDER BY position',
        [key, language],
      ))
        WordGloss(
          position: row['position'] as int,
          arabic: _arabic(row['arabic'] as String?),
          transliteration: row['translit'] as String?,
          gloss: row['gloss'] as String?,
          audioUrl: row['audio_url'] as String?,
        ),
    ];

    final tajweedRows = db.db.select(
      'SELECT markup FROM ayah_tajweed WHERE ayah_key = ?',
      [key],
    );
    final tajweed = tajweedRows.isEmpty
        ? null
        : tajweedRows.first['markup'] as String?;

    return AyahContent(
      key: key,
      translations: translations,
      tafsir: tafsir,
      words: words,
      tajweed: tajweed,
    );
  }

  String ayahText(String key) {
    final rows = db.db.select(
      'SELECT text FROM ayahs WHERE ayah_key = ?',
      [key],
    );
    return rows.isEmpty ? '' : normalizeQuranText(rows.first['text'] as String);
  }

  Map<int, int> translationCountsBySurah(int edition) {
    final rows = db.db.select(
      "SELECT CAST(substr(ayah_key, 1, instr(ayah_key, ':') - 1) AS INTEGER) "
      'AS surah, COUNT(DISTINCT ayah_key) AS count FROM translations '
      'WHERE edition = ? GROUP BY surah',
      [edition],
    );
    return {
      for (final row in rows) row['surah'] as int: row['count'] as int,
    };
  }

  Map<int, int> tafsirCountsBySurah(int edition) {
    final rows = db.db.select(
      "SELECT CAST(substr(ayah_key, 1, instr(ayah_key, ':') - 1) AS INTEGER) "
      'AS surah, COUNT(DISTINCT ayah_key) AS count FROM tafsirs '
      'WHERE edition = ? GROUP BY surah',
      [edition],
    );
    return {
      for (final row in rows) row['surah'] as int: row['count'] as int,
    };
  }

  bool surahDownloaded(
    int surah, {
    required int translationEdition,
    required int tafsirEdition,
  }) {
    final total = surahMeta(surah).ayahs;
    final tr = db.db.select(
      'SELECT COUNT(DISTINCT ayah_key) AS count FROM translations '
      'WHERE edition = ? AND ayah_key LIKE ?',
      [translationEdition, '$surah:%'],
    ).first['count'] as int;
    final tf = db.db.select(
      'SELECT COUNT(DISTINCT ayah_key) AS count FROM tafsirs '
      'WHERE edition = ? AND ayah_key LIKE ?',
      [tafsirEdition, '$surah:%'],
    ).first['count'] as int;
    return tr >= total && tf >= total;
  }

  bool translationSurahDownloaded(int surah, int edition) {
    final total = surahMeta(surah).ayahs;
    final count = db.db.select(
      'SELECT COUNT(DISTINCT ayah_key) AS count FROM translations '
      'WHERE edition = ? AND ayah_key LIKE ?',
      [edition, '$surah:%'],
    ).first['count'] as int;
    return count >= total;
  }

  bool tafsirSurahDownloaded(int surah, int edition) {
    final total = surahMeta(surah).ayahs;
    final count = db.db.select(
      'SELECT COUNT(DISTINCT ayah_key) AS count FROM tafsirs '
      'WHERE edition = ? AND ayah_key LIKE ?',
      [edition, '$surah:%'],
    ).first['count'] as int;
    return count >= total;
  }

  Future<void> downloadTranslationSurah(
    int surah, {
    required int edition,
    String language = 'en',
  }) async {
    final verses = await client.chapterTranslations(
      surah,
      edition: edition,
      language: language,
    );
    for (final entry in verses.entries) {
      for (final translation in entry.value) {
        db.db.execute(
          'INSERT INTO translations(ayah_key, edition, lang, text, foot_notes) '
          'VALUES(?, ?, ?, ?, ?) ON CONFLICT(ayah_key, edition) DO UPDATE SET '
          'text = excluded.text, foot_notes = excluded.foot_notes',
          [
            entry.key,
            edition,
            language,
            translation.text,
            jsonEncode(translation.footNotes),
          ],
        );
      }
    }
  }

  Future<void> downloadTafsirSurah(int surah, {required int edition}) async {
    final groups = await client.chapterTafsirs(surah, edition: edition);
    for (final group in groups) {
      final keys = group.groupFrom != null && group.groupTo != null
          ? ayahKeysInRange(group.groupFrom!, group.groupTo!)
          : const <String>[];
      final targets = keys.isEmpty ? <String>[] : keys;
      for (final key in targets) {
        db.db.execute(
          'INSERT INTO tafsirs(ayah_key, edition, text, group_from, group_to) '
          'VALUES(?, ?, ?, ?, ?) ON CONFLICT(ayah_key, edition) DO UPDATE SET '
          'text = excluded.text, group_from = excluded.group_from, '
          'group_to = excluded.group_to',
          [
            key,
            edition,
            group.text,
            group.groupFrom,
            group.groupTo,
          ],
        );
      }
    }
  }

  void deleteTranslationSurah(int surah, int edition) {
    db.db.execute(
      'DELETE FROM translations WHERE edition = ? AND ayah_key LIKE ?',
      [edition, '$surah:%'],
    );
  }

  void deleteTafsirSurah(int surah, int edition) {
    db.db.execute(
      'DELETE FROM tafsirs WHERE edition = ? AND ayah_key LIKE ?',
      [edition, '$surah:%'],
    );
  }

  int? pageOfAyah(String key) {
    final rows = db.db.select(
      'SELECT page FROM ayahs WHERE ayah_key = ?',
      [key],
    );
    return rows.isEmpty ? null : rows.first['page'] as int;
  }

  String? ayahKeyOnPage(int page, {bool first = true}) {
    final rows = db.db.select(
      'SELECT ayah_key FROM ayahs WHERE page = ? '
      'ORDER BY surah ${first ? 'ASC' : 'DESC'}, ayah ${first ? 'ASC' : 'DESC'} LIMIT 1',
      [page],
    );
    return rows.isEmpty ? null : rows.first['ayah_key'] as String;
  }

  List<String> ayahKeysOnPage(int page) => [
        for (final row in db.db.select(
          'SELECT ayah_key FROM ayahs WHERE page = ? ORDER BY surah, ayah',
          [page],
        ))
          row['ayah_key'] as String,
      ];

  Map<String, String> cachedPageTajweed(int page) {
    final rows = db.db.select(
      'SELECT words FROM page_tajweed WHERE page = ?',
      [page],
    );
    if (rows.isEmpty) return const {};
    final decoded = jsonDecode(rows.first['words'] as String);
    if (decoded is! Map) return const {};
    return {
      for (final entry in decoded.entries)
        entry.key.toString(): entry.value.toString(),
    };
  }

  Future<Map<String, String>> pageTajweed(int page) async {
    final cached = cachedPageTajweed(page);
    if (!client.isConfigured) return cached;
    try {
      final fresh = await client.pageTajweed(page);
      if (fresh.isNotEmpty) {
        db.db.execute(
          'INSERT INTO page_tajweed(page, words) VALUES(?, ?) '
          'ON CONFLICT(page) DO UPDATE SET words = excluded.words',
          [page, jsonEncode(fresh)],
        );
        return fresh;
      }
      return cached;
    } on ContentUnavailable {
      return cached;
    }
  }

  Future<List<Edition>> editions(
    String kind, {
    String? language,
  }) async {
    final cached = _cachedEditions(kind, language: language);
    if (!client.isConfigured) return cached;

    try {
      final fresh = kind == 'tafsir'
          ? await client.tafsirs(language: language)
          : await client.translations(language: language);
      if (fresh.isNotEmpty) {
        _replaceEditions(kind, fresh, language: language);
      }
      return _cachedEditions(kind, language: language);
    } on ContentUnavailable {
      if (cached.isNotEmpty) return cached;
      rethrow;
    }
  }

  void _replaceEditions(
    String kind,
    List<Edition> editions, {
    String? language,
  }) {
    if (language == null) {
      db.db.execute('DELETE FROM editions WHERE kind = ?', [kind]);
    } else {
      for (final edition in editions) {
        db.db.execute(
          'DELETE FROM editions WHERE kind = ? AND language = ?',
          [kind, edition.language],
        );
      }
    }
    _storeEditions(kind, editions);
  }

  List<Edition> _cachedEditions(String kind, {String? language}) {
    final rows = db.db.select(
      'SELECT id, name, language, author FROM editions WHERE kind = ? '
      '${language == null ? '' : 'AND language = ?'} ORDER BY language, name',
      [kind, if (language != null) language],
    );
    return [
      for (final row in rows)
        Edition(
          id: row['id'] as int,
          name: row['name'] as String,
          language: row['language'] as String,
          author: row['author'] as String?,
        ),
    ];
  }

  void _storeEditions(String kind, List<Edition> editions) {
    for (final edition in editions) {
      db.db.execute(
        'INSERT INTO editions(kind, id, language, name, author) '
        'VALUES(?, ?, ?, ?, ?) ON CONFLICT(kind, id) DO UPDATE SET '
        'language = excluded.language, name = excluded.name, author = excluded.author',
        [kind, edition.id, edition.language, edition.name, edition.author],
      );
    }
  }

  void _store(AyahContent content, {required String language}) {
    final tajweed = content.tajweed;
    if (tajweed != null && tajweed.isNotEmpty) {
      db.db.execute(
        'INSERT INTO ayah_tajweed(ayah_key, markup) VALUES(?, ?) '
        'ON CONFLICT(ayah_key) DO UPDATE SET markup = excluded.markup',
        [content.key, tajweed],
      );
    }
    for (final translation in content.translations) {
      db.db.execute(
        'INSERT INTO translations(ayah_key, edition, lang, text, foot_notes) '
        'VALUES(?, ?, ?, ?, ?) ON CONFLICT(ayah_key, edition) DO UPDATE SET '
        'text = excluded.text, foot_notes = excluded.foot_notes',
        [
          content.key,
          translation.edition,
          language,
          translation.text,
          jsonEncode(translation.footNotes),
        ],
      );
    }
    final tafsir = content.tafsir;
    if (tafsir != null) {
      final keys = tafsir.groupFrom != null && tafsir.groupTo != null
          ? ayahKeysInRange(tafsir.groupFrom!, tafsir.groupTo!)
          : const <String>[];
      final targets = keys.isEmpty
          ? [content.key]
          : {...keys, content.key};
      for (final key in targets) {
        db.db.execute(
          'INSERT INTO tafsirs(ayah_key, edition, text, group_from, group_to) '
          'VALUES(?, ?, ?, ?, ?) ON CONFLICT(ayah_key, edition) DO UPDATE SET '
          'text = excluded.text, group_from = excluded.group_from, '
          'group_to = excluded.group_to',
          [
            key,
            tafsir.edition,
            tafsir.text,
            tafsir.groupFrom,
            tafsir.groupTo,
          ],
        );
      }
    }
    for (final word in content.words) {
      db.db.execute(
        'INSERT INTO words(ayah_key, position, lang, arabic, translit, gloss, audio_url) '
        'VALUES(?, ?, ?, ?, ?, ?, ?) ON CONFLICT(ayah_key, position, lang) '
        'DO UPDATE SET arabic = excluded.arabic, translit = excluded.translit, '
        'gloss = excluded.gloss, audio_url = excluded.audio_url',
        [
          content.key,
          word.position,
          language,
          word.arabic,
          word.transliteration,
          word.gloss,
          word.audioUrl,
        ],
      );
    }
  }
}

String? _arabic(String? text) =>
    text == null ? null : stripWaqfMarks(normalizeQuranText(text));


AyahRef? _tryAyahRef(String? key) {
  if (key == null) return null;
  try {
    return AyahRef.parse(key);
  } on FormatException {
    return null;
  }
}
