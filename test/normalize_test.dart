import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/search/normalize.dart';

void main() {
  group('normalizeArabic', () {
    test('removes harakat and tatweel', () {
      expect(normalizeArabic('بِسْمِ'), 'بسم');
      expect(normalizeArabic('اللــــه'), 'الله');
    });

    test('unifies alef forms', () {
      expect(normalizeArabic('أحمد'), 'احمد');
      expect(normalizeArabic('إسلام'), 'اسلام');
      expect(normalizeArabic('آمنوا'), 'امنوا');
      expect(normalizeArabic('ٱلْقُرْآن'), 'القران');
    });

    test('unifies ya, ta marbuta and hamza carriers', () {
      expect(normalizeArabic('هدى'), 'هدي');
      expect(normalizeArabic('رحمة'), 'رحمه');
      expect(normalizeArabic('مسؤول'), 'مسوول');
    });

    test('drops punctuation and ayah marks', () {
      expect(normalizeArabic('قَالَ، ۝'), 'قال');
    });

    test('collapses whitespace', () {
      expect(normalizeArabic('  الله   نور  '), 'الله نور');
    });
  });


  group('parseAyahReference', () {
    test('parses surah:ayah references', () {
      expect(parseAyahReference('2:255'), (surah: 2, ayah: 255));
      expect(parseAyahReference(' 114 : 6 '), (surah: 114, ayah: 6));
      expect(parseAyahReference('2：255'), (surah: 2, ayah: 255));
    });

    test('rejects invalid or non-reference input', () {
      expect(parseAyahReference('2:'), isNull);
      expect(parseAyahReference('0:1'), isNull);
      expect(parseAyahReference('115:1'), isNull);
      expect(parseAyahReference('2:0'), isNull);
      expect(parseAyahReference('2:255-257'), isNull);
      expect(parseAyahReference('البقرة'), isNull);
    });
  });

  group('searchTokens', () {
    test('splits normalized words', () {
      expect(searchTokens('الْحَمْدُ لِلَّهِ'), ['الحمد', 'لله']);
    });

    test('returns nothing for empty input', () {
      expect(searchTokens('   '), isEmpty);
      expect(searchTokens('،،'), isEmpty);
    });

    test('caps long queries at eight tokens', () {
      final tokens = searchTokens(
        'واحد اثنان ثلاثة اربعه خمسه سته سبعه ثمانيه تسعه عشره',
      );
      expect(tokens.length, 8);
    });
  });

  group('ftsQuery', () {
    test('prefix matches every token', () {
      expect(ftsQuery('الله نور'), '"الله"* "نور"*');
    });

    test('treats quotes as separators, never as FTS syntax', () {
      expect(ftsQuery('a"b'), '"a"* "b"*');
      expect(ftsQuery('"الله"'), '"الله"*');
    });

    test('empty query is empty', () {
      expect(ftsQuery(' '), '');
    });
  });
}
