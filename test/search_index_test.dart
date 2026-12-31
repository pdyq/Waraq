import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/data/database.dart';
import 'package:waraq/search/search_repository.dart';

class _FileBundle extends CachingAssetBundle {
  _FileBundle(this.file);

  final File file;

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(file.readAsBytesSync());
}

void main() {
  final indexFile = File('assets/qvp/search_index.json');

  test(
    'bundled index imports into sqlite and serves Arabic queries',
    () async {
      if (!indexFile.existsSync()) {
        markTestSkipped('run ./tool/fetch_pages.sh first');
        return;
      }
      final db = WaraqDb.inMemory();
      addTearDown(db.db.dispose);
      final repo = SearchRepository(db: db, bundle: _FileBundle(indexFile));

      await repo.ensureIndexed();
      expect(repo.indexedAyahCount, 6236);

      final pages = db.db.select('SELECT COUNT(DISTINCT page) AS p FROM ayahs');
      expect(pages.first['p'], 604);

      final basmala = repo.search('بسم الله');
      expect(basmala, isNotEmpty);

      final reference = repo.search('2:255');
      expect(reference, hasLength(1));
      expect(reference.first.ayahKey, '2:255');
      expect(repo.search('2:999'), isEmpty);
      expect(repo.search('115:1'), isEmpty);

      final rahman = repo.search('الرحمن');
      expect(rahman, isNotEmpty);
      expect(rahman.first.ayahKey, matches(RegExp(r'^\d+:\d+$')));

      final meta = jsonDecode(indexFile.readAsStringSync()) as Map;
      final expected = (meta['ayahs'] as List).length;
      expect(expected, 6236);
    },
  );
}
