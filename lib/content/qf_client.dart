import 'package:dio/dio.dart';

import 'models.dart';

const String kWaraqApiBase = String.fromEnvironment(
  'WARAQ_API',
  defaultValue: 'https://waraq-qf.pdyq.fyi',
);

/// Backup host for networks that block the custom domain.
const String kWaraqFallbackApiBase = 'https://waraq-qf.pdyq-waraq.workers.dev';

class QfClient {
  QfClient({String? baseUrl, String? fallbackBaseUrl, Dio? dio})
      : _baseUrl = (baseUrl ?? kWaraqApiBase).replaceAll(RegExp(r'/+$'), ''),
        _fallbackBaseUrl = (fallbackBaseUrl ?? kWaraqFallbackApiBase)
            .replaceAll(RegExp(r'/+$'), ''),
        _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 12),
                receiveTimeout: const Duration(seconds: 20),
                headers: const {'Accept': 'application/json'},
              ),
            );

  final String _baseUrl;
  final String _fallbackBaseUrl;
  final Dio _dio;

  List<String> get _bases => [
        if (_baseUrl.isNotEmpty) _baseUrl,
        if (_fallbackBaseUrl.isNotEmpty && _fallbackBaseUrl != _baseUrl)
          _fallbackBaseUrl,
      ];

  Dio get dio => _dio;

  bool get isConfigured => _baseUrl.isNotEmpty;

  String get baseUrl => _baseUrl;

  /// Quick connectivity probe for the content service.
  Future<bool> ping() async {
    if (!isConfigured) return false;
    for (final base in _bases) {
      try {
        final response = await _dio.get<Object?>(
          '$base/health',
          options: Options(
            sendTimeout: const Duration(seconds: 4),
            receiveTimeout: const Duration(seconds: 4),
          ),
        );
        if (response.statusCode == 200) return true;
      } on Object {
        // Try the next host.
      }
    }
    return false;
  }

  Future<AyahContent> ayah(
    String key, {
    required int translationEdition,
    required int tafsirEdition,
    String language = 'en',
  }) async {
    final tafsirFuture = _tafsirOrNull(tafsirEdition, key);
    final response = await _get(
      'verses/by_key/$key',
      query: {
        'language': language,
        'translations': '$translationEdition',
        'fields': 'text_uthmani_tajweed',
        'words': 'true',
        'word_fields': 'text_uthmani,transliteration,translation',
      },
    );
    final tafsirResponse = await tafsirFuture;
    final verse = _asMap(response['verse']) ?? const {};
    return AyahContent(
      key: key,
      translations: _parseTranslations(verse['translations']),
      tafsir: _parseTafsirByAyah(tafsirResponse, tafsirEdition),
      words: _parseWords(verse['words']),
      tajweed: verse['text_uthmani_tajweed']?.toString(),
    );
  }

  Future<Map<String, Object?>?> _tafsirOrNull(int edition, String key) async {
    try {
      return await _get('tafsirs/$edition/by_ayah/$key');
    } on Object {
      return null;
    }
  }

  /// Translations for every ayah of [surah] in one edition. Paginates if the
  /// chapter exceeds the per-page cap.
  Future<Map<String, List<VerseTranslation>>> chapterTranslations(
    int surah, {
    required int edition,
    String language = 'en',
  }) async {
    final result = <String, List<VerseTranslation>>{};
    var page = 1;
    for (var guard = 0; guard < 12; guard++) {
      final response = await _get(
        'verses/by_chapter/$surah',
        query: {
          'language': language,
          'translations': '$edition',
          'per_page': '300',
          'page': '$page',
        },
      );
      for (final raw in _asList(response['verses'])) {
        final verse = _asMap(raw);
        if (verse == null) continue;
        final key = verse['verse_key']?.toString();
        if (key == null) continue;
        final translations = _parseTranslations(verse['translations']);
        if (translations.isNotEmpty) result[key] = translations;
      }
      final pagination = _asMap(response['pagination']);
      final next = pagination?['next_page'];
      if (next == null) break;
      final nextPage = _asInt(next);
      if (nextPage <= page) break;
      page = nextPage;
    }
    return result;
  }

  /// Grouped tafsir passages for every ayah of [surah]. QF stores a grouped
  /// passage's text on its first ayah and leaves later ayahs empty in the
  /// chapter listing, so consecutive empty rows are attached to the open
  /// passage.
  Future<List<VerseTafsir>> chapterTafsirs(
    int surah, {
    required int edition,
  }) async {
    final entries = <Map<String, Object?>>[];
    var page = 1;
    for (var guard = 0; guard < 12; guard++) {
      final response = await _get(
        'tafsirs/$edition/by_chapter/$surah',
        query: {'per_page': '300', 'page': '$page'},
      );
      for (final raw in _asList(response['tafsirs'])) {
        final map = _asMap(raw);
        if (map != null) entries.add(map);
      }
      final pagination = _asMap(response['pagination']);
      final next = pagination?['next_page'];
      if (next == null) break;
      final nextPage = _asInt(next);
      if (nextPage <= page) break;
      page = nextPage;
    }

    final groups = <VerseTafsir>[];
    String? from;
    String? to;
    String? text;
    var resourceId = edition;
    void flush() {
      final currentText = text;
      if (from != null && currentText != null && currentText.trim().isNotEmpty) {
        groups.add(
          VerseTafsir(
            edition: resourceId,
            text: currentText,
            groupFrom: from,
            groupTo: to ?? from,
          ),
        );
      }
      from = null;
      to = null;
      text = null;
    }

    for (final entry in entries) {
      final key = entry['verse_key']?.toString();
      if (key == null) continue;
      final value = (entry['text'] ?? '').toString();
      if (value.trim().isNotEmpty) {
        flush();
        from = key;
        to = key;
        text = value;
        final id = _asInt(entry['resource_id']);
        resourceId = id == 0 ? edition : id;
      } else if (from != null) {
        to = key;
      }
    }
    flush();
    return groups;
  }

  /// Per-word tajweed mark-up for every word on [page], keyed
  /// `surah:ayah:word`. Ayah-number markers are skipped.
  Future<Map<String, String>> pageTajweed(int page) async {
    final response = await _get(
      'verses/by_page/$page',
      query: const {
        'words': 'true',
        'word_fields': 'text_uthmani_tajweed',
      },
    );
    final result = <String, String>{};
    for (final verse in _asList(response['verses'])) {
      final map = _asMap(verse);
      if (map == null) continue;
      final key = map['verse_key']?.toString();
      if (key == null) continue;
      for (final word in _asList(map['words'])) {
        final w = _asMap(word);
        if (w == null) continue;
        if (w['char_type_name']?.toString() == 'end') continue;
        final position = _asInt(w['position']);
        final markup = w['text_uthmani_tajweed']?.toString();
        if (position > 0 && markup != null && markup.isNotEmpty) {
          result['$key:$position'] = markup;
        }
      }
    }
    return result;
  }

  Future<List<Edition>> translations({String? language}) async {
    final response = await _get(
      'resources/translations',
      query: {if (language != null) 'language': language},
    );
    return _parseEditions(response['translations']);
  }

  Future<List<Edition>> tafsirs({String? language}) async {
    final response = await _get(
      'resources/tafsirs',
      query: {if (language != null) 'language': language},
    );
    return _parseEditions(response['tafsirs']);
  }

  Future<List<Edition>> wordByWordTranslations() async {
    final response = await _get('resources/word_by_word_translations');
    return _parseEditions(response['word_by_word_translations']);
  }

  Future<List<Reciter>> chapterReciters() async {
    final response = await _get('resources/chapter_reciters');
    final raw = response['reciters'] ?? response['audio_reciters'];
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (_asMap(item) case final map?)
          Reciter(
            id: _asInt(map['id'] ?? map['reciter_id']),
            name: _reciterName(map),
            style: (map['style'] ?? map['recitation_style'])?.toString(),
          ),
    ].where((reciter) => reciter.id > 0).toList(growable: false);
  }

  Future<ChapterAudio> chapterAudio(int reciter, int chapter) async {
    final response = await _get(
      'chapter_recitations/$reciter/$chapter',
      query: const {'segments': 'true'},
    );
    final file = _asMap(response['audio_file']) ??
        (_asList(response['audio_files']).isEmpty
            ? null
            : _asMap(_asList(response['audio_files']).first));
    final url = (file?['audio_url'] ?? response['audio_url'])?.toString();
    if (url == null || url.isEmpty) {
      throw const ContentUnavailable('No audio file for this chapter');
    }
    final durationMs = file?['duration'];
    return ChapterAudio(
      reciter: reciter,
      chapter: chapter,
      url: url,
      duration: durationMs is num
          ? Duration(milliseconds: durationMs.toInt())
          : null,
      segments: _parseSegments(file?['timestamps'] ?? response['verse_timings']),
    );
  }

  Future<Map<String, Object?>> sync({
    String? token,
    required String resources,
    bool bootstrap = false,
  }) {
    return _get(
      'resources/sync',
      query: {
        if (bootstrap) 'bootstrap': 'true',
        if (token != null) 'sync_token': token,
        'resources': resources,
        'per_page': '100',
      },
    );
  }

  Future<Map<String, Object?>> snapshot(String group, int id) {
    return _get('resources/snapshots/$group/$id', query: const {});
  }

  Future<Map<String, Object?>> _get(
    String path, {
    Map<String, Object?>? query,
  }) async {
    if (!isConfigured) {
      throw const ContentUnavailable(
        'The Waraq content service is not configured for this build.',
      );
    }
    final bases = _bases;
    Object? lastError;
    for (var i = 0; i < bases.length; i++) {
      final hasFallback = i < bases.length - 1;
      try {
        final response = await _dio.get<Object?>(
          '${bases[i]}/qf/$path',
          queryParameters: query,
        );
        final map = _asMap(response.data);
        if (map == null) {
          lastError = const ContentUnavailable(
            'Unexpected response from content service',
          );
          if (hasFallback) continue;
          throw lastError;
        }
        return map;
      } on DioException catch (error) {
        final status = error.response?.statusCode;
        final body = _asMap(error.response?.data);
        final type = body?['type']?.toString();
        final message = body?['message']?.toString();
        final failure = ContentUnavailable(
          'Content service error${status != null ? ' ($status)' : ''}'
          '${type != null ? ': $type' : ''}${message != null ? ' - $message' : ''}',
        );
        final blockedOrNetwork = error.response == null ||
            body == null ||
            (status != null && status >= 500);
        if (hasFallback && blockedOrNetwork) {
          lastError = failure;
          continue;
        }
        throw failure;
      }
    }
    throw lastError ??
        const ContentUnavailable('Content service unreachable');
  }

  List<Edition> _parseEditions(Object? raw) {
    final list = _asList(raw);
    return [
      for (final item in list)
        if (_asMap(item) case final map?)
          if (_asInt(map['id']) > 0)
            Edition(
              id: _asInt(map['id']),
              name: (map['name'] ?? _asMap(map['translated_name'])?['name'] ?? '')
                  .toString(),
              language: (map['language_name'] ?? 'en').toString(),
              author: map['author_name']?.toString(),
            ),
    ];
  }

  List<VerseTranslation> _parseTranslations(Object? raw) {
    return [
      for (final item in _asList(raw))
        if (_asMap(item) case final map?)
          VerseTranslation(
            edition: _asInt(map['resource_id'] ?? map['id']),
            text: (map['text'] ?? '').toString(),
            footNotes: [
              for (final note in _asList(map['foot_notes']))
                if (_asMap(note)?['text'] != null)
                  _asMap(note)!['text'].toString(),
            ],
          ),
    ];
  }

  VerseTafsir? _parseTafsirByAyah(
    Map<String, Object?>? response,
    int edition,
  ) {
    final tafsir = _asMap(response?['tafsir']);
    if (tafsir == null) return null;
    final text = (tafsir['text'] ?? '').toString();
    if (text.isEmpty) return null;
    final verses = _asMap(tafsir['verses']);
    String? from;
    String? to;
    if (verses != null && verses.isNotEmpty) {
      final keys = verses.keys.map((key) => key.toString()).toList()
        ..sort(_compareAyahKeys);
      from = keys.first;
      to = keys.last;
    }
    final parsed = _asInt(tafsir['resource_id']);
    return VerseTafsir(
      edition: parsed == 0 ? edition : parsed,
      text: text,
      groupFrom: from,
      groupTo: to,
    );
  }

  int _compareAyahKeys(String a, String b) {
    final pa = a.split(':');
    final pb = b.split(':');
    final sa = pa.isEmpty ? 0 : int.tryParse(pa[0]) ?? 0;
    final sb = pb.isEmpty ? 0 : int.tryParse(pb[0]) ?? 0;
    if (sa != sb) return sa.compareTo(sb);
    final aa = pa.length > 1 ? int.tryParse(pa[1]) ?? 0 : 0;
    final ab = pb.length > 1 ? int.tryParse(pb[1]) ?? 0 : 0;
    return aa.compareTo(ab);
  }

  List<WordGloss> _parseWords(Object? raw) {
    final words = [
      for (final item in _asList(raw))
        if (_asMap(item) case final map?)
          WordGloss(
            position: _asInt(map['position']),
            arabic: map['text_uthmani']?.toString(),
            transliteration: _nestedText(map['transliteration']),
            gloss: _nestedText(map['translation']),
            audioUrl: map['audio_url']?.toString(),
          ),
    ];
    words.sort((a, b) => a.position.compareTo(b.position));
    return words;
  }

  List<AudioSegment> _parseSegments(Object? raw) {
    final segments = <AudioSegment>[];
    for (final item in _asList(raw)) {
      final map = _asMap(item);
      if (map == null) continue;
      final key = map['verse_key']?.toString();
      final ayah = key?.split(':').last;
      if (ayah == null) continue;
      segments.add(
        AudioSegment(
          ayah: int.tryParse(ayah) ?? 0,
          startMs: _asInt(map['timestamp_from']),
          endMs: _asInt(map['timestamp_to']),
          words: [
            for (final segment in _asList(map['segments']))
              if (segment is List && segment.length >= 3)
                WordSegment(
                  position: _asInt(segment[0]),
                  startMs: _asInt(segment[1]),
                  endMs: _asInt(segment[2]),
                ),
          ],
        ),
      );
    }
    return segments;
  }

  String _reciterName(Map<String, Object?> map) {
    final translated = _asMap(map['translated_name']);
    return (map['name'] ?? translated?['name'] ?? 'Reciter ${map['id']}')
        .toString();
  }

  String? _nestedText(Object? raw) {
    if (raw == null) return null;
    final map = _asMap(raw);
    return (map?['text'] ?? raw).toString();
  }

  Map<String, Object?>? _asMap(Object? value) {
    if (value is Map<String, Object?>) return value;
    if (value is Map) {
      return {for (final entry in value.entries) entry.key.toString(): entry.value};
    }
    return null;
  }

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
