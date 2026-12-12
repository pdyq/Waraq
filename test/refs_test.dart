import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/core/quran_meta.dart';
import 'package:waraq/core/refs.dart';

void main() {
  group('AyahRef', () {
    test('parses and formats', () {
      expect(AyahRef.parse('2:255').key, '2:255');
      expect(AyahRef.parse('2:255'), const AyahRef(2, 255));
    });

    test('rejects malformed keys', () {
      expect(() => AyahRef.parse('2'), throwsFormatException);
      expect(() => AyahRef.parse('2:255:1'), throwsFormatException);
      expect(() => AyahRef.parse('a:b'), throwsFormatException);
    });

    test('tryKey returns null for malformed input', () {
      expect(AyahRef.tryKey(null), isNull);
      expect(AyahRef.tryKey('nope'), isNull);
      expect(AyahRef.tryKey('1:1'), '1:1');
    });

    test('orders by surah then ayah', () {
      expect(const AyahRef(1, 7).compareTo(const AyahRef(2, 1)), lessThan(0));
      expect(
        const AyahRef(2, 255).compareTo(const AyahRef(2, 1)),
        greaterThan(0),
      );
    });
  });

  group('surah metadata', () {
    test('has 114 surahs and the Hafs total of 6236 ayahs', () {
      expect(kSurahs.length, 114);
      expect(kSurahs.first.ayahs, 7);
      expect(kSurahs[1].ayahs, 286);
      expect(kSurahs.last.ayahs, 6);
      final total = kSurahs.fold<int>(0, (sum, surah) => sum + surah.ayahs);
      expect(total, 6236);
    });

    test('lookup rejects out of range numbers', () {
      expect(() => surahMeta(0), throwsRangeError);
      expect(() => surahMeta(115), throwsRangeError);
    });

    test('search matches latin, arabic and number', () {
      expect(searchSurahs('kahf').single.number, 18);
      expect(searchSurahs('الكهف').single.number, 18);
      expect(searchSurahs('36').single.number, 36);
    });
  });
}
