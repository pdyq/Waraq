import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/app/numerals.dart';

void main() {
  test('western style leaves digits untouched', () {
    expect(convertNumerals('Page 42 · 2:255', NumeralStyle.western), 'Page 42 · 2:255');
  });

  test('eastern style converts every ascii digit', () {
    expect(convertNumerals('Page 42 · 2:255', NumeralStyle.eastern), 'Page ٤٢ · ٢:٢٥٥');
    expect(convertNumerals('0 1 2 3 4 5 6 7 8 9', NumeralStyle.eastern), '٠ ١ ٢ ٣ ٤ ٥ ٦ ٧ ٨ ٩');
  });

  test('eastern style leaves arabic text and punctuation alone', () {
    expect(convertNumerals('سورة ٢:٢٥٥ (page 4)', NumeralStyle.eastern), 'سورة ٢:٢٥٥ (page ٤)');
  });
}
