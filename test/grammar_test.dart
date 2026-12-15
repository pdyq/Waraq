import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/content/grammar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('parses the packaged TSV format', () {
    const raw = '# header\n'
        '2:10:3\tN\tNOM\tINDEF\t\t\tمرض\tمَّرَض\tSSRR\tمرض\n'
        '2:10:4\tV\t\t\t\tPERF\tزيد\tزَادَ\n';
    final words = parseGrammarTsv(raw);
    expect(words, hasLength(2));
    final marad = words['2:10:3']!;
    expect(marad.pos, 'N');
    expect(marad.caseMarker, 'NOM');
    expect(marad.state, 'INDEF');
    expect(marad.root, 'مرض');
    expect(marad.pattern, 'SSRR');
    expect(marad.surface, 'مرض');
    expect(marad.mood, isNull);
    final zada = words['2:10:4']!;
    expect(zada.tense, 'PERF');
    expect(zada.caseMarker, isNull);
  });

  test('groups corpus codes into the three classical word classes', () {
    expect(grammarClassOf('N'), GrammarClass.noun);
    expect(grammarClassOf('PN'), GrammarClass.noun);
    expect(grammarClassOf('ADJ'), GrammarClass.noun);
    expect(grammarClassOf('PRON'), GrammarClass.noun);
    expect(grammarClassOf('REL'), GrammarClass.noun);
    expect(grammarClassOf('DEM'), GrammarClass.noun);
    expect(grammarClassOf('T'), GrammarClass.noun);
    expect(grammarClassOf('V'), GrammarClass.verb);
    expect(grammarClassOf('P'), GrammarClass.particle);
    expect(grammarClassOf('DET'), GrammarClass.particle);
    expect(grammarClassOf('CONJ'), GrammarClass.particle);
    expect(grammarClassOf('NEG'), GrammarClass.particle);
    expect(grammarClassOf('ACC'), GrammarClass.particle);
    expect(grammarClassOf('ZZZ'), GrammarClass.other);
    expect(grammarClassLabel(GrammarClass.noun, 'ar'), 'اسم');
    expect(grammarClassLabel(GrammarClass.verb, 'ar'), 'فعل');
    expect(grammarClassLabel(GrammarClass.particle, 'ar'), 'حرف');
    expect(grammarClassLabel(GrammarClass.noun, 'en'), 'Ism (noun)');
  });

  test('localises grammar terms', () {
    expect(grammarPosLabel('N', 'en'), 'Ism (noun)');
    expect(grammarPosLabel('N', 'ar'), 'اسم');
    expect(grammarCaseLabel('GEN', 'ar'), 'مجرور');
    expect(grammarStateLabel('DEF', 'en'), 'Maʿrifah (definite)');
    expect(grammarMoodLabel('JUS', 'ar'), 'مجزوم');
    expect(grammarTenseLabel('PERF', 'en'), 'Māḍī (perfect)');
  });

  test('bundled corpus covers the whole Quran', () async {
    final data = await GrammarData.load();
    expect(data.length, 77429);
    final marad = data.forWord('2:10', 3)!;
    expect(marad.pos, 'N');
    expect(marad.caseMarker, 'NOM');
    expect(marad.state, 'INDEF');
    expect(marad.root, 'مرض');
    expect(formatRoot(marad.root), 'م-ر-ض');
    expect(data.forWord('2:10', 999), isNull);
  });

  test('splits a word into root letters and attached particles', () {
    final parts = splitWordParts('فيعذبه', 'ASRRRA', 'فيعذبه');
    expect(parts, isNotNull);
    expect(parts!.map((part) => part.kind), [
      WordPartKind.affix,
      WordPartKind.stem,
      WordPartKind.root,
      WordPartKind.affix,
    ]);
    expect(parts.map((part) => part.text).join(), 'فيعذبه');
    expect(parts[0].text, 'ف');
    expect(parts[2].text, 'عذب');
    expect(parts[3].text, 'ه');
  });

  test('colours the Al-Ghashiyah example word', () {
    final parts = splitWordParts('فَيُعَذِّبُهُ', 'ASRRRA', 'فيعذبه');
    expect(parts, isNotNull);
    expect(parts!.map((part) => part.text).join(), 'فَيُعَذِّبُهُ');
    expect(parts.map((part) => part.kind), [
      WordPartKind.affix,
      WordPartKind.stem,
      WordPartKind.root,
      WordPartKind.affix,
    ]);
    expect(parts[2].text, 'عَذِّبُ');
  });

  test('keeps harakat with their base letter', () {
    final parts = splitWordParts('يُعَذِّبُ', 'SRRR', 'يعذب');
    expect(parts, isNotNull);
    expect(parts!.map((part) => part.text).join(), 'يُعَذِّبُ');
    expect(parts[0].kind, WordPartKind.stem);
    expect(parts[1].text, 'عَذِّبُ');
    expect(parts[1].kind, WordPartKind.root);
  });

  test('colours a standalone particle as a single run', () {
    final parts = splitWordParts(
      'مِن',
      'SSS',
      'من',
      standaloneParticle: true,
    );
    expect(parts, hasLength(1));
    expect(parts!.single.kind, WordPartKind.particle);
    expect(parts.single.text, 'مِن');
  });

  test('parses the extended morphology columns and segments', () {
    const raw = '# header\n'
        '2:10:3\tN\tNOM\tINDEF\t\t\tمرض\tمَرَض\tRRR\tمرض\tACT\tII\t'
        'ACT PCPL\t3MS\tSP\tprefix,CONJ,w:CONJ+,1;stem,N,MS GEN,2\n';
    final words = parseGrammarTsv(raw);
    final word = words['2:10:3']!;
    expect(word.voice, 'ACT');
    expect(word.form, 'II');
    expect(word.derivation, 'ACT PCPL');
    expect(word.personGenderNumber, '3MS');
    expect(word.special, 'SP');
    expect(word.segments, hasLength(2));
    expect(word.segments[0].kind, SegmentKind.prefix);
    expect(word.segments[0].pos, 'CONJ');
    expect(word.segments[0].features, ['w:CONJ+']);
    expect(word.segments[0].letterCount, 1);
    expect(word.segments[1].kind, SegmentKind.stem);
    expect(word.segments[1].pos, 'N');
    expect(word.segments[1].features, ['MS', 'GEN']);
    expect(word.segments[1].letterCount, 2);
  });

  test('applies the corpus documented defaults', () {
    const activeImperfect = WordGrammar(
      pos: 'V',
      tense: 'IMPF',
      voice: null,
      mood: null,
    );
    expect(effectiveVoice(activeImperfect), 'ACT');
    expect(effectiveMood(activeImperfect), 'IND');
    const passiveJussive = WordGrammar(
      pos: 'V',
      tense: 'IMPF',
      voice: 'PASS',
      mood: 'JUS',
    );
    expect(effectiveVoice(passiveJussive), 'PASS');
    expect(effectiveMood(passiveJussive), 'JUS');
    const perfect = WordGrammar(pos: 'V', tense: 'PERF');
    expect(effectiveVoice(perfect), 'ACT');
    expect(effectiveMood(perfect), isNull);
  });

  test('bundled QAC records carry full morphology', () async {
    final data = await GrammarData.load();
    final qul = data.forWord('112:1', 1)!;
    expect(qul.pos, 'V');
    expect(qul.tense, 'IMPV');
    expect(qul.root, 'قول');
    expect(qul.lemma, 'قَالَ');
    expect(qul.pattern, 'RR');
    expect(qul.surface, 'قل');
    expect(qul.personGenderNumber, '2MS');
    expect(qul.segments, hasLength(1));
    expect(qul.segments.single.kind, SegmentKind.stem);
    expect(qul.segments.single.features, containsAll(['IMPV', '2MS']));
    expect(effectiveVoice(qul), 'ACT');
    expect(effectiveMood(qul), isNull);

    final bism = data.forWord('1:1', 1)!;
    expect(bism.pos, 'N');
    expect(bism.root, 'سمو');
    expect(bism.pattern, 'ARR');
    expect(bism.surface, 'بسم');
    expect(bism.segments.map((segment) => segment.kind), [
      SegmentKind.prefix,
      SegmentKind.stem,
    ]);

    final faYuhadhdhibuhu = data.forWord('88:24', 1)!;
    expect(faYuhadhdhibuhu.root, 'عذب');
    expect(faYuhadhdhibuhu.pattern, 'ASRRRA');
    expect(faYuhadhdhibuhu.surface, 'فيعذبه');
    expect(faYuhadhdhibuhu.form, 'II');
    expect(faYuhadhdhibuhu.tense, 'IMPF');
    expect(faYuhadhdhibuhu.voice, isNull);
    expect(faYuhadhdhibuhu.segments.map((segment) => segment.kind), [
      SegmentKind.prefix,
      SegmentKind.stem,
      SegmentKind.suffix,
    ]);
    expect(
      faYuhadhdhibuhu.segments.map((segment) => segment.pos),
      ['REM', 'V', 'PRON'],
    );
    expect(effectiveVoice(faYuhadhdhibuhu), 'ACT');
    expect(effectiveMood(faYuhadhdhibuhu), 'IND');
  });

  test('derives the Arabic morphological pattern (wazn)', () async {
    final data = await GrammarData.load();
    expect(morphologicalPattern(data.forWord('112:1', 1)!), 'فَعَلَ');
    expect(morphologicalPattern(data.forWord('2:3', 4)!), 'أَفْعَلَ');
    expect(morphologicalPattern(data.forWord('88:24', 1)!), 'فَعَّلَ');
    expect(morphologicalPattern(data.forWord('2:114', 5)!), 'مَفْعِل');
    expect(morphologicalPattern(data.forWord('1:1', 4)!), 'فَعِيل');
    expect(morphologicalPattern(data.forWord('1:1', 2)!), isNull);
  });

  test('splits a displayed word into its corpus segments', () async {
    final data = await GrammarData.load();
    const displayed = 'فَيُعَذِّبُهُ';
    final grammar = data.forWord('88:24', 1)!;
    final slices = splitWordSegments(displayed, grammar);
    expect(slices, hasLength(3));
    expect(slices.map((slice) => slice.text).join(), displayed);
    expect(slices[0].pattern, 'A');
    expect(slices[1].pattern, 'SRRR');
    expect(slices[1].text, 'يُعَذِّبُ');
    expect(slices[2].text, 'هُ');
    final details = describeSegmentFeatures(grammar.segments[1], 'en');
    expect(details, contains('Muḍāriʿ (imperfect)'));
    expect(details, contains('Maʿlūm (active)'));
    expect(details, contains('Marfūʿ (indicative)'));
    expect(details, contains('Form II'));
    expect(details, contains('Third person masculine singular'));
  });

  test('bundled morphology is internally consistent and fully labelled',
      () async {
    final data = await GrammarData.load();
    expect(data.length, 77429);
    for (final word in data.allWords) {
      expect(word.pattern!.length, word.surface!.length);
      expect(
        word.segments.fold<int>(
          0,
          (total, segment) => total + segment.letterCount,
        ),
        word.surface!.length,
      );
      expect(grammarPosLabel(word.pos, 'en'), isNotNull);
      expect(grammarPosLabel(word.pos, 'ar'), isNotNull);
      for (final segment in word.segments) {
        expect(grammarPosLabel(segment.pos, 'en'), isNotNull);
        expect(grammarPosLabel(segment.pos, 'ar'), isNotNull);
      }
      for (final code in [
        word.caseMarker,
        word.state,
        word.mood,
        word.tense,
        word.voice,
        word.derivation,
      ]) {
        if (code == null) continue;
        final labelled =
            grammarCaseLabel(code, 'en') ??
            grammarStateLabel(code, 'en') ??
            grammarMoodLabel(code, 'en') ??
            grammarTenseLabel(code, 'en') ??
            grammarVoiceLabel(code, 'en') ??
            grammarDerivationLabel(code, 'en');
        expect(labelled, isNotNull, reason: 'unlabelled code $code');
      }
      if (word.form != null) {
        expect(grammarFormLabel(word.form, 'ar'), isNotNull);
      }
      if (word.pos == 'V') {
        expect(morphologicalPattern(word), isNotNull, reason: word.toString());
      }
      if (word.personGenderNumber != null) {
        expect(grammarPgnLabel(word.personGenderNumber, 'en'), isNotNull);
        expect(grammarPgnLabel(word.personGenderNumber, 'ar'), isNotNull);
      }
    }
  });

  test('aligns the corpus spelling with the displayed word', () {
    final parts = splitWordParts('ٱلاخر', 'AARSRR', 'ٱلءاخر');
    expect(parts, isNotNull);
    expect(parts!.map((part) => part.kind), [
      WordPartKind.affix,
      WordPartKind.stem,
      WordPartKind.root,
    ]);
    expect(parts.map((part) => part.text).join(), 'ٱلاخر');
    expect(parts.last.text, 'خر');
  });

}
