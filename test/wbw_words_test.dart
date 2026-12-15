import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/content/models.dart';
import 'package:waraq/content/wbw_words.dart';

WordGloss word(int position, String arabic) =>
    WordGloss(position: position, arabic: arabic);

void main() {
  test('drops the trailing ayah number token', () {
    final boxes = wordBoxes([
      word(1, 'بِسْمِ'),
      word(2, 'ٱللَّهِ'),
      word(3, '٧'),
    ]);
    expect(boxes.map((w) => w.arabic), ['بِسْمِ', 'ٱللَّهِ']);
  });

  test('drops an end-of-ayah glyph with number', () {
    final boxes = wordBoxes([word(1, 'قُلْ'), word(2, '۝١')]);
    expect(boxes, hasLength(1));
  });

  test('keeps words without arabic text', () {
    final boxes = wordBoxes([word(1, 'قُلْ'), word(2, '')]);
    expect(boxes, hasLength(2));
  });

  test('keeps ordinary words', () {
    expect(isAyahMarkerWord(word(1, 'هُوَ')), isFalse);
  });

  test('strips pause signs from isolated words', () {
    expect(stripWaqfMarks('مَرَضًۭا ۖ'), 'مَرَضًۭا');
    expect(stripWaqfMarks('كَانُوا۟ ۗ'), 'كَانُوا۟');
    expect(stripWaqfMarks('قُلْ ۘ'), 'قُلْ');
    expect(stripWaqfMarks('قُلْ'), 'قُلْ');
  });
}