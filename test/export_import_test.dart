import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/core/refs.dart';
import 'package:waraq/data/bookmarks.dart';
import 'package:waraq/data/database.dart';
import 'package:waraq/data/export_import.dart';
import 'package:waraq/data/highlights.dart';
import 'package:waraq/data/settings.dart';
import 'package:waraq/data/settings_repository.dart';

WaraqExportData _sample() => WaraqExportData(
      settings: const WaraqSettings(
        theme: PaperTheme.night,
        allowStretching: false,
        keepScreenOn: true,
        fancyPageTurn: true,
        experimentalUiTranslation: true,
        secondTranslationEdition: 85,
        playbackSpeed: 1.25,
        highlightColor: 'blue',
        numeralStyle: NumeralStyle.eastern,
      ),
      bookmarks: const [
        Bookmark(key: '2:255', surah: 2, ayah: 255, page: 42),
        Bookmark(key: '18:10', surah: 18, ayah: 10, page: 293),
      ],
      highlights: const [
        HighlightSpan(
          id: 7,
          page: 2,
          surah: 2,
          ayah: 5,
          startWord: 2,
          endSurah: 2,
          endAyah: 5,
          endWord: 4,
          color: HighlightColor.red,
          createdAt: 1234,
        ),
        HighlightSpan(
          id: 9,
          page: 3,
          surah: 2,
          ayah: 6,
          startWord: 1,
          endSurah: 2,
          endAyah: 7,
          endWord: 1,
          color: HighlightColor.yellow,
          createdAt: 5678,
        ),
      ],
      position: const ReadingPosition(page: 42, ayahKey: '2:255'),
    );

void main() {
  test('export round trips every part of the data', () {
    final original = _sample();
    final decoded = WaraqExportData.decode(original.encode());

    expect(decoded.settings.theme, PaperTheme.night);
    expect(decoded.settings.allowStretching, isFalse);
    expect(decoded.settings.keepScreenOn, isTrue);
    expect(decoded.settings.fancyPageTurn, isTrue);
    expect(decoded.settings.experimentalUiTranslation, isTrue);
    expect(decoded.settings.secondTranslationEdition, 85);
    expect(decoded.settings.playbackSpeed, 1.25);
    expect(decoded.settings.highlightColor, 'blue');
    expect(decoded.settings.numeralStyle, NumeralStyle.eastern);

    expect(decoded.bookmarks.map((b) => b.key), ['2:255', '18:10']);
    expect(decoded.bookmarks.last.page, 293);

    expect(decoded.highlights.length, 2);
    expect(decoded.highlights.first.id, 1);
    expect(decoded.highlights.last.id, 2);
    expect(decoded.highlights.last.endAyah, 7);
    expect(decoded.highlights.last.color, HighlightColor.yellow);
    expect(decoded.highlights.last.createdAt, 5678);

    expect(decoded.position?.page, 42);
    expect(decoded.position?.ayahKey, '2:255');
  });

  test('export without a reading position stays without one', () {
    final original = WaraqExportData(
      settings: const WaraqSettings(),
      bookmarks: const [],
      highlights: const [],
    );
    final decoded = WaraqExportData.decode(original.encode());
    expect(decoded.position, isNull);
    expect(decoded.bookmarks, isEmpty);
    expect(decoded.highlights, isEmpty);
  });

  test('rejects files that are not Waraq exports', () {
    expect(
      () => WaraqExportData.decode('not json'),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => WaraqExportData.decode('[]'),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => WaraqExportData.decode(jsonEncode({'app': 'other', 'format': 1})),
      throwsA(isA<FormatException>()),
    );
    final future = jsonDecode(_sample().encode()) as Map<String, Object?>;
    future['format'] = 2;
    expect(
      () => WaraqExportData.decode(jsonEncode(future)),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects out-of-range bookmarks and positions', () {
    Map<String, Object?> exportJson() =>
        jsonDecode(_sample().encode()) as Map<String, Object?>;

    final badBookmark = exportJson();
    (badBookmark['bookmarks'] as List).first['page'] = 605;
    expect(
      () => WaraqExportData.decode(jsonEncode(badBookmark)),
      throwsA(isA<FormatException>()),
    );

    final duplicateBookmark = exportJson();
    (duplicateBookmark['bookmarks'] as List).add({'surah': 2, 'ayah': 255, 'page': 42});
    expect(
      () => WaraqExportData.decode(jsonEncode(duplicateBookmark)),
      throwsA(isA<FormatException>()),
    );

    final badPosition = exportJson();
    (badPosition['position'] as Map)['page'] = 0;
    expect(
      () => WaraqExportData.decode(jsonEncode(badPosition)),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects bad highlights', () {
    Map<String, Object?> exportJson() =>
        jsonDecode(_sample().encode()) as Map<String, Object?>;

    final reversed = exportJson();
    final first = (reversed['highlights'] as List).first as Map;
    first['startWord'] = 5;
    first['endWord'] = 1;
    first['endAyah'] = 5;
    expect(
      () => WaraqExportData.decode(jsonEncode(reversed)),
      throwsA(isA<FormatException>()),
    );

    final badColor = exportJson();
    ((badColor['highlights'] as List).first as Map)['color'] = 'green';
    expect(
      () => WaraqExportData.decode(jsonEncode(badColor)),
      throwsA(isA<FormatException>()),
    );
  });

  test('replacing bookmarks preserves imported order', () {
    final db = WaraqDb.inMemory();
    addTearDown(db.close);
    final repository = BookmarkRepository(db);
    repository.add(const AyahRef(1, 1), page: 1);
    repository.replaceAll(const [
      Bookmark(key: '2:255', surah: 2, ayah: 255, page: 42),
      Bookmark(key: '18:10', surah: 18, ayah: 10, page: 293),
    ]);
    expect(repository.all().map((b) => b.key), ['2:255', '18:10']);
    expect(repository.contains('1:1'), isFalse);
  });
}
