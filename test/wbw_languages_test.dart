import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/content/wbw_languages.dart';

void main() {
  test('maps catalogue names to codes', () {
    expect(wbwLanguageCode('english'), 'en');
    expect(wbwLanguageCode('Urdu'), 'ur');
    expect(wbwLanguageCode('bengali'), 'bn');
    expect(wbwLanguageCode('divehi, dhivehi, maldivian'), 'dv');
  });

  test('falls back to english', () {
    expect(wbwLanguageCode('klingon'), 'en');
  });
}
