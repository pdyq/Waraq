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
    db.db.execute(
      'INSERT INTO translations(ayah_key, edition, lang, text, foot_notes) '
      'VALUES (?, ?, ?, ?, ?)',
      ['1:1', 20, 'en', 'In the name of Allah', '[]'],
    );
    db.db.execute(
      'INSERT INTO translations(ayah_key, edition, lang, text, foot_notes) '
      'VALUES (?, ?, ?, ?, ?)',
      ['1:2', 20, 'en', 'All praise is for Allah', '[]'],
    );
    db.db.execute(
      'INSERT INTO tafsirs(ayah_key, edition, text, group_from, group_to) '
      'VALUES (?, ?, ?, ?, ?)',
      ['1:1', 169, 'Tafsir one', '1:1', '1:1'],
    );
    db.db.execute(
      'INSERT INTO tafsirs(ayah_key, edition, text, group_from, group_to) '
      'VALUES (?, ?, ?, ?, ?)',
      ['1:2', 169, 'Tafsir two', '1:2', '1:2'],
    );
    db.db.execute(
      'INSERT INTO tafsirs(ayah_key, edition, text, group_from, group_to) '
      'VALUES (?, ?, ?, ?, ?)',
      ['1:3', 169, 'Tafsir three', '1:3', '1:3'],
    );

    expect(repository.translationCountsBySurah(20), {1: 2});
    expect(repository.tafsirCountsBySurah(169), {1: 3});
    expect(
      repository.surahDownloaded(1, translationEdition: 20, tafsirEdition: 169),
      isFalse,
    );
    db.db.execute(
      'INSERT INTO translations(ayah_key, edition, lang, text, foot_notes) '
      'VALUES (?, ?, ?, ?, ?)',
      ['1:3', 20, 'en', 'The Most Gracious', '[]'],
    );
    expect(
      repository.surahDownloaded(1, translationEdition: 20, tafsirEdition: 169),
      isTrue,
    );
    db.close();
  });
}
