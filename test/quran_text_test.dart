import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/content/quran_text.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('maps marks onto the font standard', () {
    expect(
      normalizeQuranText('قُلْ\u06ED \u06DF \u06E2 \u0652 \u06EA \u06EB \u06EC'),
      'قُل\u06E1\u06E2 \u06E0 \u06E2 \u06E1 \u06E0 \u06E0 \u06E0',
    );
  });

  test('maps the tajweed wavy-hamza alef to the dagger alif', () {
    expect(normalizeQuranText('ر\u0672هِيمَ'), 'ر\u0670هِيمَ');
  });

  test('maps open tanween marks to the standard ones', () {
    expect(
      normalizeQuranText('مَرَض\u08F1 فَزَادَهُم مَرَض\u08F0ا يَكْذِب\u064Fون\u08F2'),
      'مَرَض\u064C فَزَادَهُم مَرَض\u064Bا يَك\u06E1ذِب\u064Fون\u064D',
    );
  });

  test('leaves letters and other vowels alone', () {
    expect(normalizeQuranText('ٱللَّهُ'), 'ٱللَّهُ');
    expect(normalizeQuranText('مَرَضٌ'), 'مَرَضٌ');
  });

  test('the bundled ayah text is fully covered after normalization', () async {
    final raw = await rootBundle.loadString('assets/qvp/search_index.json');
    final decoded = jsonDecode(raw) as Map<String, Object?>;
    final ayahs = (decoded['ayahs']! as List).cast<Map<String, Object?>>();
    const legacyMarks = {
      0x0652,
      0x06DF,
      0x06EA,
      0x06EB,
      0x06EC,
      0x06ED,
      0x08F0,
      0x08F1,
      0x08F2,
    };
    var touched = false;
    for (final ayah in ayahs) {
      final text = ayah['t'] as String? ?? '';
      touched = touched || text.runes.any(legacyMarks.contains);
      final normalized = normalizeQuranText(text);
      expect(
        normalized.runes.where(legacyMarks.contains),
        isEmpty,
        reason: '${ayah['k']} still carries an unnormalized mark',
      );
    }
    expect(ayahs, hasLength(6236));
    expect(touched, isTrue);
  });
}
