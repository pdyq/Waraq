import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../mushaf/spread_math.dart';
import 'bookmarks.dart';
import 'highlights.dart';
import 'settings.dart';
import 'settings_repository.dart';

/// A portable copy of the user's own Waraq data: settings, bookmarks,
/// highlights and reading position. Translations, tafsir, audio and the
/// mushaf itself are derived content and stay out of the file.
@immutable
class WaraqExportData {
  const WaraqExportData({
    required this.settings,
    required this.bookmarks,
    required this.highlights,
    this.position,
  });

  static const int formatVersion = 1;
  static const String appId = 'waraq';

  final WaraqSettings settings;
  final List<Bookmark> bookmarks;
  final List<HighlightSpan> highlights;
  final ReadingPosition? position;

  Map<String, Object?> toJson() => {
        'app': appId,
        'format': formatVersion,
        'settings': settings.toJson(),
        'bookmarks': [
          for (final bookmark in bookmarks)
            {
              'surah': bookmark.surah,
              'ayah': bookmark.ayah,
              'page': bookmark.page,
            },
        ],
        'highlights': [
          for (final highlight in highlights)
            {
              'page': highlight.page,
              'surah': highlight.surah,
              'ayah': highlight.ayah,
              'startWord': highlight.startWord,
              'endSurah': highlight.endSurah,
              'endAyah': highlight.endAyah,
              'endWord': highlight.endWord,
              'color': highlight.color.name,
              'createdAt': highlight.createdAt,
            },
        ],
        'position': position == null
            ? null
            : {'page': position!.page, 'ayahKey': position!.ayahKey},
      };

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  factory WaraqExportData.decode(String raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      throw const FormatException('Not a Waraq export file.');
    }
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Not a Waraq export file.');
    }
    if (decoded['app'] != appId) {
      throw const FormatException('Not a Waraq export file.');
    }
    if (decoded['format'] != formatVersion) {
      throw const FormatException('Unsupported Waraq export version.');
    }

    final settingsRaw = decoded['settings'];
    if (settingsRaw is! Map) {
      throw const FormatException('The export has no settings.');
    }
    final WaraqSettings settings;
    try {
      settings = WaraqSettings.fromJson(
        settingsRaw.cast<String, Object?>(),
      );
    } on Object {
      throw const FormatException('The export has invalid settings.');
    }

    final bookmarksRaw = decoded['bookmarks'];
    if (bookmarksRaw is! List) {
      throw const FormatException('The export has invalid bookmarks.');
    }
    final bookmarks = <Bookmark>[];
    final bookmarkKeys = <String>{};
    for (final raw in bookmarksRaw) {
      if (raw is! Map) {
        throw const FormatException('The export has an invalid bookmark.');
      }
      final surah = _int(raw, 'surah', min: 1, max: 114);
      final ayah = _int(raw, 'ayah', min: 1);
      final page = _int(raw, 'page', min: 1, max: kMadaniPageCount);
      final key = '$surah:$ayah';
      if (!bookmarkKeys.add(key)) {
        throw const FormatException('The export repeats a bookmark.');
      }
      bookmarks.add(Bookmark(key: key, surah: surah, ayah: ayah, page: page));
    }

    final highlightsRaw = decoded['highlights'];
    if (highlightsRaw is! List) {
      throw const FormatException('The export has invalid highlights.');
    }
    final highlights = <HighlightSpan>[];
    for (var i = 0; i < highlightsRaw.length; i++) {
      final raw = highlightsRaw[i];
      if (raw is! Map) {
        throw const FormatException('The export has an invalid highlight.');
      }
      final page = _int(raw, 'page', min: 1, max: kMadaniPageCount);
      final surah = _int(raw, 'surah', min: 1, max: 114);
      final ayah = _int(raw, 'ayah', min: 1);
      final startWord = _int(raw, 'startWord', min: 1);
      final endSurah = _int(raw, 'endSurah', min: 1, max: 114);
      final endAyah = _int(raw, 'endAyah', min: 1);
      final endWord = _int(raw, 'endWord', min: 1);
      if (compareWordPos(surah, ayah, startWord, endSurah, endAyah, endWord) >
          0) {
        throw const FormatException('The export has a reversed highlight.');
      }
      final colorName = raw['color'];
      if (colorName is! String ||
          !HighlightColor.values.any((color) => color.name == colorName)) {
        throw const FormatException('The export has an invalid highlight color.');
      }
      final createdAt = raw['createdAt'];
      highlights.add(
        HighlightSpan(
          id: i + 1,
          page: page,
          surah: surah,
          ayah: ayah,
          startWord: startWord,
          endSurah: endSurah,
          endAyah: endAyah,
          endWord: endWord,
          color: HighlightColor.values.firstWhere(
            (color) => color.name == colorName,
          ),
          createdAt: createdAt is num
              ? createdAt.toInt()
              : DateTime.now().millisecondsSinceEpoch,
        ),
      );
    }

    ReadingPosition? position;
    final positionRaw = decoded['position'];
    if (positionRaw != null) {
      if (positionRaw is! Map) {
        throw const FormatException('The export has an invalid position.');
      }
      final ayahKey = positionRaw['ayahKey'];
      position = ReadingPosition(
        page: _int(positionRaw, 'page', min: 1, max: kMadaniPageCount),
        ayahKey: ayahKey is String ? ayahKey : null,
      );
    }

    return WaraqExportData(
      settings: settings,
      bookmarks: List.unmodifiable(bookmarks),
      highlights: List.unmodifiable(highlights),
      position: position,
    );
  }

  static int _int(Map raw, String key, {required int min, int? max}) {
    final value = raw[key];
    if (value is! num || value != value.roundToDouble()) {
      throw FormatException('Invalid $key.');
    }
    final number = value.toInt();
    if (number < min || (max != null && number > max)) {
      throw FormatException('Invalid $key.');
    }
    return number;
  }
}
