import 'package:dio/dio.dart';

import 'models.dart';

const String kWaraqApiBase = String.fromEnvironment('WARAQ_API');

class QfClient {
  QfClient({String? baseUrl, Dio? dio})
      : _baseUrl = (baseUrl ?? kWaraqApiBase).replaceAll(RegExp(r'/+$'), ''),
        _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 12),
                receiveTimeout: const Duration(seconds: 20),
                headers: const {'Accept': 'application/json'},
              ),
            );

  final String _baseUrl;
  final Dio _dio;

  Dio get dio => _dio;

  bool get isConfigured => _baseUrl.isNotEmpty;

  String get baseUrl => _baseUrl;

  Future<AyahContent> ayah(
    String key, {
    required int translationEdition,
    required int tafsirEdition,
    String language = 'en',
  }) async {
    final response = await _get(
      'verses/by_key/$key',
      query: {
        'language': language,
        'translations': '$translationEdition',
        'tafsir': '$tafsirEdition',
        'words': 'true',
        'word_fields': 'text_uthmani,transliteration,translation',
      },
    );
    final verse = _asMap(response['verse']) ?? const {};
    return AyahContent(
      key: key,
      translations: _parseTranslations(verse['translations']),
      tafsir: _parseTafsir(verse['tafsir']),
      words: _parseWords(verse['words']),
    );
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
    final response = await _get('chapter_recitations/$reciter/$chapter');
    final file = _asMap(response['audio_file']) ??
        (_asList(response['audio_files']).isEmpty
            ? null
            : _asMap(_asList(response['audio_files']).first));
    final url = (file?['audio_url'] ?? response['audio_url'])?.toString();
    if (url == null || url.isEmpty) {
      throw const ContentUnavailable('No audio file for this chapter');
    }
    return ChapterAudio(
      reciter: reciter,
      chapter: chapter,
      url: url,
      segments: _parseSegments(response['verse_timings']),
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
    try {
      final response = await _dio.get<Object?>(
        '$_baseUrl/qf/$path',
        queryParameters: query,
      );
      final data = response.data;
      final map = _asMap(data);
      if (map == null) {
        throw const ContentUnavailable('Unexpected response from content service');
      }
      return map;
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      final body = _asMap(error.response?.data);
      final type = body?['type']?.toString();
      final message = body?['message']?.toString();
      throw ContentUnavailable(
        'Content service error${status != null ? ' ($status)' : ''}'
        '${type != null ? ': $type' : ''}${message != null ? ' - $message' : ''}',
      );
    }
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

  VerseTafsir? _parseTafsir(Object? raw) {
    final list = _asList(raw);
    final map = _asMap(raw);
    final item = map ?? (list.isEmpty ? null : _asMap(list.first));
    if (item == null) return null;
    final text = (item['text'] ?? '').toString();
    if (text.isEmpty) return null;
    return VerseTafsir(
      edition: _asInt(item['resource_id'] ?? item['id']),
      text: text,
      groupFrom: item['group_verse_key_from']?.toString(),
      groupTo: item['group_verse_key_to']?.toString(),
    );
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
