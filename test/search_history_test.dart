import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/data/database.dart';
import 'package:waraq/search/search_repository.dart';

void main() {
  test('stores, orders, dedupes, removes and clears search history', () {
    final db = WaraqDb.inMemory();
    final repository = SearchRepository(db: db);
    expect(repository.history(), isEmpty);

    repository.addHistory('mercy');
    repository.addHistory('  patience  ');
    repository.addHistory('');
    expect(repository.history(), ['patience', 'mercy']);

    repository.addHistory('mercy');
    expect(repository.history(), ['mercy', 'patience']);

    repository.addHistory('light');
    expect(repository.history(limit: 2), ['light', 'mercy']);

    repository.removeHistory('mercy');
    expect(repository.history(), ['light', 'patience']);

    repository.clearHistory();
    expect(repository.history(), isEmpty);
    db.close();
  });
}
