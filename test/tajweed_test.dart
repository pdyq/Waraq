import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/content/quran_text.dart';
import 'package:waraq/content/tajweed.dart';

void main() {
  test('parses tajweed tags into spans and plain text', () {
    const markup =
        'بِسْمِ <tajweed class=ham_wasl>ٱ</tajweed>للَّهِ '
        'رَّحْمَ<tajweed class=madda_normal>ـٰ</tajweed>نِ '
        '<span class=end>١</span>';
    final parsed = parseTajweedMarkup(markup)!;
    expect(
      parsed.text,
      normalizeQuranText('بِسْمِ ٱللَّهِ رَّحْمَـٰنِ'),
    );
    expect(
      parsed.spans.map((span) => span.rule),
      ['ham_wasl', 'madda_normal'],
    );
    for (final span in parsed.spans) {
      final slice = parsed.text.substring(span.start, span.end);
      expect(slice, span.rule == 'ham_wasl' ? 'ٱ' : 'ـٰ');
    }
  });

  test('accepts rule tags and quoted classes', () {
    const markup = '<rule class="ghunnah">نَّ</rule> <rule class=\'iqlab\'>ب</rule>';
    final parsed = parseTajweedMarkup(markup)!;
    expect(parsed.text, 'نَّ ب');
    expect(parsed.spans.length, 2);
    expect(parsed.spans.first.rule, 'ghunnah');
    expect(parsed.spans.last.rule, 'iqlab');
    expect(parsed.text.substring(parsed.spans.last.start, parsed.spans.last.end), 'ب');
  });

  test('normalises verse tajweed mark-up with U+0672 dagger alef', () {
    final parsed = parseTajweedMarkup(
      'صُحُفِ إِبْرَ<tajweed class=madda_normal>َٲ</tajweed>هِيمَ',
    )!;
    expect(parsed.text.contains('\u0672'), isFalse);
    expect(parsed.text, contains('\u0670'));
    final span = parsed.spans.single;
    expect(parsed.text.substring(span.start, span.end), 'َ\u0670');
  });

  test('ignores empty markup', () {
    expect(parseTajweedMarkup(null), isNull);
    expect(parseTajweedMarkup('   '), isNull);
    expect(parseTajweedMarkup('<span class=end>١</span>'), isNull);
  });

  test('normalises Quranic marks to the KFGQPC font codepoints', () {
    final parsed = parseTajweedMarkup(
      'سْمۡ<div>خَشْيَةً إِمَالَةٌ إِشْمَامٌ تَشِيلٌ مِّن',
    )!;
    expect(parsed.text.contains('\u0652'), isFalse);
    // sukoon -> Quranic head of kha
    expect(parsed.text, contains('\u06E1'));
  });

  test('aligns QF word mark-up to QPC offsets across text variants', () {
    // Al-Fatiha 1:6 word 2: QF mark-up omits the fatha before the dagger alif
    // while the QPC form includes it. Madd must still land on the dagger alif.
    const markup =
        '<rule class=ham_wasl>ٱ</rule><rule class=laam_shamsiyah>ل</rule>'
        'صِّر<rule class=madda_normal><rule class=custom-alef-maksora>ٰ'
        '</rule></rule>طَ';
    const qpc = 'ٱلصِّرَٰطَ';
    final spans = alignTajweedWord('1:6:2', markup, qpc);
    final ham = spans.firstWhere((span) => span.rule == 'ham_wasl');
    expect(qpc.substring(ham.from, ham.to + 1), 'ٱ');
    final laam = spans.firstWhere((span) => span.rule == 'laam_shamsiyah');
    expect(qpc.substring(laam.from, laam.to + 1), 'ل');
    final madda = spans.firstWhere((span) => span.rule == 'madda_normal');
    expect(qpc.substring(madda.from, madda.to + 1), 'ٰ');
  });

  test('handles zero-width joiners and tanween variants', () {
    final spans = alignTajweedWord(
      '2:253:6',
      'بَعۡضٍ\u200cۘ',
      'بَعۡضࣲۘ',
    );
    expect(spans, isEmpty);
    final withRule = alignTajweedWord(
      '2:253:6',
      'بَعۡ<rule class=qalaqah>ضٍ</rule>\u200cۘ',
      'بَعۡضࣲۘ',
    );
    expect(withRule.single.rule, 'qalaqah');
    expect(withRule.single.to, greaterThanOrEqualTo(withRule.single.from));
  });

  test('groups rule class names', () {
    expect(tajweedRuleGroup('madda_obligatory_monfasel'), 'madda');
    expect(tajweedRuleGroup('idgham_with_ghunnah'), 'idgham');
    expect(tajweedRuleGroup('ikhafa_shafawi'), 'ikhafa');
    expect(tajweedRuleGroup('qalaqah'), 'qalaqah');
    expect(tajweedRuleGroup('custom-alef-maksora'), isNull);
  });
}
