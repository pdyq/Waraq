import 'dart:convert';

import '../data/database.dart';
import 'models.dart';
import 'qf_client.dart';

class ContentRepository {
  ContentRepository({required this.db, required this.client});

  final WaraqDb db;
  final QfClient client;

  Future<AyahContent> ayah(
    String key, {
    required int translationEdition,
    required int tafsirEdition,
    String language = 'en',
    bool allowNetwork = true,
  }) async {
    final cached = cachedAyah(
      key,
      translationEdition: translationEdition,
      tafsirEdition: tafsirEdition,
      language: language,
    );
    final complete = cached.translations
            .any((item) => item.edition == translationEdition) &&
        cached.tafsir != null &&
        cached.words.isNotEmpty;
    if (complete || !allowNetwork || !client.isConfigured) return cached;

    try {
      final fresh = await client.ayah(
        key,
        translationEdition: translationEdition,
        tafsirEdition: tafsirEdition,
        language: language,
      );
      _store(fresh, language: language);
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
    }

    final words = [
      for (final row in db.db.select(
        'SELECT position, translit, gloss, audio_url FROM words '
        'WHERE ayah_key = ? AND lang = ? ORDER BY position',
        [key, language],
      ))
        WordGloss(
          position: row['position'] as int,
          transliteration: row['translit'] as String?,
          gloss: row['gloss'] as String?,
          audioUrl: row['audio_url'] as String?,
        ),
    ];

    return AyahContent(
      key: key,
      translations: translations,
      tafsir: tafsir,
      words: words,
    );
  }

  String ayahText(String key) {
    final rows = db.db.select(
      'SELECT text FROM ayahs WHERE ayah_key = ?',
      [key],
    );
    return rows.isEmpty ? '' : rows.first['text'] as String;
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

  Future<List<Edition>> editions(
    String kind, {
    String? language,
    bool forceRefresh = false,
  }) async {
    final cached = _cachedEditions(kind, language: language);
    if (cached.isNotEmpty && !forceRefresh) return cached;
    if (!client.isConfigured) return cached;

    try {
      final fresh = kind == 'tafsir'
          ? await client.tafsirs(language: language)
          : await client.translations(language: language);
      _storeEditions(kind, fresh);
      return _cachedEditions(kind, language: language);
    } on ContentUnavailable {
      if (cached.isNotEmpty) return cached;
      rethrow;
    }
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
      db.db.execute(
        'INSERT INTO tafsirs(ayah_key, edition, text, group_from, group_to) '
        'VALUES(?, ?, ?, ?, ?) ON CONFLICT(ayah_key, edition) DO UPDATE SET '
        'text = excluded.text, group_from = excluded.group_from, '
        'group_to = excluded.group_to',
        [
          content.key,
          tafsir.edition,
          tafsir.text,
          tafsir.groupFrom,
          tafsir.groupTo,
        ],
      );
    }
    for (final word in content.words) {
      db.db.execute(
        'INSERT INTO words(ayah_key, position, lang, translit, gloss, audio_url) '
        'VALUES(?, ?, ?, ?, ?, ?) ON CONFLICT(ayah_key, position, lang) '
        'DO UPDATE SET translit = excluded.translit, gloss = excluded.gloss, '
        'audio_url = excluded.audio_url',
        [
          content.key,
          word.position,
          language,
          word.transliteration,
          word.gloss,
          word.audioUrl,
        ],
      );
    }
  }
}
