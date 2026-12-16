import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/content/tafsir_html.dart';

void main() {
  test('preserves headings, paragraphs, lists and inline styles', () {
    const html =
        '<h2>The Tafsir of the Two Ayat</h2>'
        '<p>Al-Bukhari recorded &amp; said, <b>whoever</b> recites '
        '<i>these two ayat</i>.</p>'
        '<ul><li>First point</li><li>Second<br>line</li></ul>'
        '<blockquote>Quoted</blockquote>';
    final blocks = parseTafsirHtml(html);
    expect(blocks.map((b) => b.kind).toList(), [
      TafsirBlockKind.heading2,
      TafsirBlockKind.paragraph,
      TafsirBlockKind.listItem,
      TafsirBlockKind.listItem,
      TafsirBlockKind.quote,
    ]);
    expect(blocks[0].text, 'The Tafsir of the Two Ayat');
    expect(blocks[1].text, 'Al-Bukhari recorded & said, whoever recites these two ayat.');
    final paragraph = blocks[1].runs;
    expect(paragraph.any((r) => r.bold && r.text.contains('whoever')), isTrue);
    expect(paragraph.any((r) => r.italic && r.text.contains('these two ayat')), isTrue);
    expect(blocks[3].text, 'Second\nline');
  });

  test('collapses whitespace and decodes numeric entities', () {
    const html = '  <p>Hello&nbsp;&#160;<b>world</b>&#x21;</p>  ';
    final blocks = parseTafsirHtml(html);
    expect(blocks, hasLength(1));
    expect(blocks.single.text, 'Hello world!');
  });

  test('detects Arabic-dominant blocks', () {
    expect(isArabicDominant('قُلْ هُوَ ٱللَّهُ أَحَدٌ'), isTrue);
    expect(isArabicDominant('«مَنْ قَرَأَ بِالْآيَتَيْنِ»'), isTrue);
    expect(isArabicDominant('The Hadiths on the Virtue of These Two Ayat'), isFalse);
    expect(isArabicDominant('He said «مَنْ قَرَأَ» in the hadith'), isFalse);
  });

  test('handles plain text without tags', () {
    final blocks = parseTafsirHtml('Plain tafsir text.');
    expect(blocks.single.kind, TafsirBlockKind.paragraph);
    expect(blocks.single.text, 'Plain tafsir text.');
  });
}
