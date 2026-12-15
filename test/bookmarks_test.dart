import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/core/refs.dart';
import 'package:waraq/data/bookmarks.dart';
import 'package:waraq/data/database.dart';

void main() {
  test('toggles, orders and removes bookmarks', () {
    final db = WaraqDb.inMemory();
    final repository = BookmarkRepository(db);
    const first = AyahRef(1, 1);
    const second = AyahRef(2, 255);
    const third = AyahRef(18, 10);
    repository.toggle(first, page: 1);
    repository.toggle(second, page: 42);
    repository.toggle(third, page: 293);

    expect(repository.all().map((b) => b.key), ['1:1', '2:255', '18:10']);
    expect(repository.contains('2:255'), isTrue);

    final reordered = repository.all();
    final moved = reordered.removeAt(2);
    reordered.insert(0, moved);
    repository.saveOrder(reordered);
    expect(repository.all().map((b) => b.key), ['18:10', '1:1', '2:255']);
    expect(repository.all().first.page, 293);

    repository.toggle(second, page: 42);
    expect(repository.contains('2:255'), isFalse);
    repository.remove('1:1');
    expect(repository.all().map((b) => b.key), ['18:10']);
    db.close();
  });
}
