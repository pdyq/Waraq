import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/core/quran_meta.dart';
import 'package:waraq/core/refs.dart';

void main() {
  test('moves to the next and previous ayah within a surah', () {
    expect(nextAyahRef(const AyahRef(1, 1)), const AyahRef(1, 2));
    expect(previousAyahRef(const AyahRef(1, 2)), const AyahRef(1, 1));
  });

  test('crosses surah boundaries', () {
    expect(nextAyahRef(const AyahRef(1, 7)), const AyahRef(2, 1));
    expect(previousAyahRef(const AyahRef(2, 1)), const AyahRef(1, 7));
    expect(previousAyahRef(const AyahRef(112, 1)), const AyahRef(111, 5));
    expect(nextAyahRef(const AyahRef(112, 4)), const AyahRef(113, 1));
  });

  test('expands inclusive ayah key ranges', () {
    expect(ayahKeysInRange('2:285', '2:286'), ['2:285', '2:286']);
    expect(ayahKeysInRange('1:7', '2:1'), ['1:7', '2:1']);
    expect(ayahKeysInRange('2:286', '2:285'), isEmpty);
    expect(ayahKeysInRange('bad', '2:1'), isEmpty);
  });

  test('stops at the ends of the Quran', () {
    expect(previousAyahRef(const AyahRef(1, 1)), isNull);
    expect(nextAyahRef(const AyahRef(114, 6)), isNull);
  });
}
