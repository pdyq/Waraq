import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/content/content_repository.dart';
import 'package:waraq/content/qf_client.dart';
import 'package:waraq/data/database.dart';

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
}
