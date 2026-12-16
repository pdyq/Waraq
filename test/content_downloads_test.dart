import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/content/content_repository.dart';
import 'package:waraq/content/models.dart';
import 'package:waraq/content/qf_client.dart';
import 'package:waraq/data/database.dart';

class _FakeClient extends QfClient {
  _FakeClient() : super(baseUrl: 'https://example.test');

  @override
  Future<Map<String, List<VerseTranslation>>> chapterTranslations(
    int surah, {
    required int edition,
    String language = 'en',
  }) async {
    return {
      for (var ayah = 1; ayah <= 7; ayah++)
        '1:$ayah': [
          VerseTranslation(
            edition: edition,
            text: 'Translation $ayah',
            footNotes: const [],
          ),
        ],
    };
  }

  @override
  Future<List<VerseTafsir>> chapterTafsirs(
    int surah, {
    required int edition,
  }) async {
    return [
      const VerseTafsir(
        edition: 169,
        text: 'Opening passage',
        groupFrom: '1:1',
        groupTo: '1:2',
      ),
      for (var ayah = 3; ayah <= 7; ayah++)
        VerseTafsir(
          edition: 169,
          text: 'Tafsir $ayah',
          groupFrom: '1:$ayah',
          groupTo: '1:$ayah',
        ),
    ];
  }
}

void main() {
  test('counts downloaded surah translations and tafsir', () {
    final db = WaraqDb.inMemory();
    final repository = ContentRepository(
      db: db,
      client: QfClient(baseUrl: ''),
    );
    for (var ayah = 1; ayah <= 7; ayah++) {
      if (ayah <= 6) {
        db.db.execute(
          'INSERT INTO translations(ayah_key, edition, lang, text, foot_notes) '
          'VALUES (?, ?, ?, ?, ?)',
          ['1:$ayah', 20, 'en', 'Translation $ayah', '[]'],
        );
      }
      db.db.execute(
        'INSERT INTO tafsirs(ayah_key, edition, text, group_from, group_to) '
        'VALUES (?, ?, ?, ?, ?)',
        ['1:$ayah', 169, 'Tafsir $ayah', '1:$ayah', '1:$ayah'],
      );
    }
    expect(repository.translationCountsBySurah(20), {1: 6});
    expect(repository.tafsirCountsBySurah(169), {1: 7});
    expect(
      repository.surahDownloaded(1, translationEdition: 20, tafsirEdition: 169),
      isFalse,
    );
    db.db.execute(
      'INSERT INTO translations(ayah_key, edition, lang, text, foot_notes) '
      'VALUES (?, ?, ?, ?, ?)',
      ['1:7', 20, 'en', 'Translation 7', '[]'],
    );
    expect(
      repository.surahDownloaded(1, translationEdition: 20, tafsirEdition: 169),
      isTrue,
    );
    db.close();
  });

  test('later ayahs of a grouped tafsir reuse the passage', () {
    final db = WaraqDb.inMemory();
    final repository = ContentRepository(
      db: db,
      client: QfClient(baseUrl: ''),
    );
    db.db.execute(
      'INSERT INTO tafsirs(ayah_key, edition, text, group_from, group_to) '
      'VALUES (?, ?, ?, ?, ?)',
      ['2:285', 169, 'Passage for two ayahs', '2:285', '2:286'],
    );
    final first = repository.cachedAyah(
      '2:285',
      translationEdition: 20,
      tafsirEdition: 169,
    );
    final second = repository.cachedAyah(
      '2:286',
      translationEdition: 20,
      tafsirEdition: 169,
    );
    expect(first.tafsir?.text, 'Passage for two ayahs');
    expect(second.tafsir?.text, 'Passage for two ayahs');
    expect(second.tafsir?.groupFrom, '2:285');
    expect(second.tafsir?.groupTo, '2:286');
    db.close();
  });

  test('downloads and deletes translation and tafsir surahs', () async {
    final db = WaraqDb.inMemory();
    final repository = ContentRepository(db: db, client: _FakeClient());
    await repository.downloadTranslationSurah(1, edition: 20);
    await repository.downloadTafsirSurah(1, edition: 169);
    expect(
      repository.translationSurahDownloaded(1, 20),
      isTrue,
    );
    expect(repository.tafsirSurahDownloaded(1, 169), isTrue);
    expect(
      repository.cachedAyah(
        '1:2',
        translationEdition: 20,
        tafsirEdition: 169,
      ).tafsir?.text,
      'Opening passage',
    );
    repository.deleteTranslationSurah(1, 20);
    repository.deleteTafsirSurah(1, 169);
    expect(repository.translationSurahDownloaded(1, 20), isFalse);
    expect(repository.tafsirSurahDownloaded(1, 169), isFalse);
    db.close();
  });
}
