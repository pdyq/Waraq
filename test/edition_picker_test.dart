import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/content/edition_picker.dart';
import 'package:waraq/content/models.dart';

const editions = [
  Edition(id: 1, name: 'Sahih', language: 'english'),
  Edition(id: 2, name: 'Muyassar', language: 'arabic'),
  Edition(id: 3, name: 'Asad', language: 'english'),
  Edition(id: 4, name: 'Jalalayn', language: 'arabic', author: 'Suyuti'),
];

void main() {
  test('sorts by language then name', () {
    expect(
      sortedEditions(editions).map((e) => e.id),
      [4, 2, 3, 1],
    );
  });

  test('lists distinct languages in sorted order', () {
    expect(editionLanguages(sortedEditions(editions)), ['arabic', 'english']);
  });

  test('groups languages regardless of casing', () {
    const mixed = [
      Edition(id: 1, name: 'A', language: 'Arabic'),
      Edition(id: 2, name: 'B', language: 'arabic'),
      Edition(id: 3, name: 'C', language: 'English'),
    ];
    final sorted = sortedEditions(mixed);
    expect(editionLanguages(sorted), ['arabic', 'english']);
    expect(sorted.map((e) => e.id), [1, 2, 3]);
    expect(languageLabel('Arabic'), 'Arabic');
  });

  test('finds an edition by id', () {
    expect(editionById(editions, 3)?.name, 'Asad');
    expect(editionById(editions, 99), isNull);
  });

  test('capitalises language labels', () {
    expect(languageLabel('english'), 'English');
    expect(languageLabel('English'), 'English');
    expect(languageLabel(''), 'Unknown');
  });
}
