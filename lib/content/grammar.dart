import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Morphological annotation of a single Quranic word from the Quranic Arabic
/// Corpus (version 0.4), reduced to the fields the reader shows. The data is
/// licensed GPL-3.0 and is used with attribution; see README and About.
@immutable
class WordGrammar {
  const WordGrammar({
    this.pos,
    this.caseMarker,
    this.state,
    this.mood,
    this.tense,
    this.root,
    this.lemma,
    this.pattern,
    this.surface,
    this.voice,
    this.form,
    this.derivation,
    this.personGenderNumber,
    this.special,
    this.segments = const [],
  });

  /// Quranic Arabic Corpus part-of-speech code (N, V, P, PN, …).
  final String? pos;

  /// NOM, ACC or GEN.
  final String? caseMarker;

  /// DEF or INDEF.
  final String? state;

  /// IND, SUBJ or JUS for verbs.
  final String? mood;

  /// PERF, IMPF or IMPV for verbs.
  final String? tense;

  /// Arabic root letters, e.g. مرض.
  final String? root;

  /// Arabic lemma as annotated by the corpus.
  final String? lemma;

  /// One letter per base letter of the corpus' surface form: `R` for a root
  /// letter, `A` for a grammatical prefix/suffix and `S` for the rest of the
  /// stem (e.g. the derivational letters of a verb form).
  final String? pattern;

  /// The corpus' own base letters for the word, used to align [pattern] with
  /// the text the reader shows.
  final String? surface;

  /// ACT or PASS.
  final String? voice;

  /// Verb form I … XII.
  final String? form;

  /// ACT PCPL, PASS PCPL or VN.
  final String? derivation;

  /// Person/gender/number code (1S, 2MS, 3MP, MS, M, …).
  final String? personGenderNumber;

  /// The corpus' special group tag (SP), e.g. إنّ.
  final String? special;

  /// The word broken into the corpus' own prefix/stem/suffix segments.
  final List<WordSegment> segments;

  bool get isEmpty =>
      pos == null && caseMarker == null && state == null && mood == null &&
      tense == null && root == null && lemma == null && pattern == null &&
      voice == null && form == null && derivation == null &&
      personGenderNumber == null && segments.isEmpty;

  @override
  String toString() => 'WordGrammar($pos, $caseMarker, $state)';
}

/// A morphological segment: an attached prefix, a stem or a suffix.
enum SegmentKind { prefix, stem, suffix }

@immutable
class WordSegment {
  const WordSegment({
    required this.kind,
    required this.pos,
    required this.features,
    required this.letterCount,
  });

  final SegmentKind kind;
  final String pos;
  final List<String> features;
  final int letterCount;
}

/// A segment paired with the matching slice of the displayed Arabic word.
@immutable
class WordSegmentSlice {
  const WordSegmentSlice({
    required this.segment,
    required this.text,
    required this.pattern,
    required this.surface,
  });

  final WordSegment segment;
  final String text;
  final String pattern;
  final String surface;
}

/// The bundled corpus, keyed by `surah:ayah:word`.
class GrammarData {
  GrammarData._(this._words);

  final Map<String, WordGrammar> _words;

  WordGrammar? forWord(String ayahKey, int position) =>
      _words['$ayahKey:$position'];

  int get length => _words.length;

  Iterable<WordGrammar> get allWords => _words.values;

  static Future<GrammarData> load() async {
    final raw = await rootBundle.loadString(
      'assets/data/quranic_grammar.tsv',
    );
    return GrammarData._(await compute(parseGrammarTsv, raw));
  }
}

/// Formats root letters the way students of Arabic write them: ك-ت-ب.
String? formatRoot(String? root) {
  if (root == null || root.isEmpty) return null;
  return root.runes.map(String.fromCharCode).join('-');
}

/// Arabic morphological templates (أوزان) for the derived verb forms II–XII.
const Map<String, String> _verbFormPatterns = {
  'II': 'فَعَّلَ',
  'III': 'فَاعَلَ',
  'IV': 'أَفْعَلَ',
  'V': 'تَفَعَّلَ',
  'VI': 'تَفَاعَلَ',
  'VII': 'اِنْفَعَلَ',
  'VIII': 'اِفْتَعَلَ',
  'IX': 'اِفْعَلَّ',
  'X': 'اِسْتَفْعَلَ',
  'XI': 'اِفْعَالَّ',
  'XII': 'اِفْعَوْعَلَ',
};

const Map<String, String> _activeParticiplePatterns = {
  '': 'فَاعِل',
  'II': 'مُفَعِّل',
  'III': 'مُفَاعِل',
  'IV': 'مُفْعِل',
  'V': 'مُتَفَعِّل',
  'VI': 'مُتَفَاعِل',
  'VII': 'مُنْفَعِل',
  'VIII': 'مُفْتَعِل',
  'IX': 'مُفْعَلّ',
  'X': 'مُسْتَفْعِل',
};

const Map<String, String> _passiveParticiplePatterns = {
  '': 'مَفْعُول',
  'II': 'مُفَعَّل',
  'III': 'مُفَاعَل',
  'IV': 'مُفْعَل',
  'V': 'مُتَفَعَّل',
  'VI': 'مُتَفَاعَل',
  'VII': 'مُنْفَعَل',
  'VIII': 'مُفْتَعَل',
  'IX': 'مُفْعَلّ',
  'X': 'مُسْتَفْعَل',
};

const Map<String, String> _verbalNounPatterns = {
  'IV': 'إِفْعَال',
  'V': 'تَفَعُّل',
  'VI': 'تَفَاعُل',
  'VII': 'اِنْفِعَال',
  'VIII': 'اِفْتِعَال',
  'IX': 'اِفْعِلَال',
  'X': 'اِسْتِفْعَال',
};

/// The Arabic morphological template (وزن) the word is built on: فَعَلَ for
/// the verb قَالَ, أَفْعَلَ for form IV, and مَفْعِل for the noun مَسْجِد.
/// Returns null when the corpus gives no root or lemma to derive it from.
String? morphologicalPattern(WordGrammar grammar) {
  final root = grammar.root;
  final lemma = grammar.lemma;
  if (root == null || lemma == null) return null;
  final wordClass = grammarClassOf(grammar.pos);
  if (wordClass == GrammarClass.verb) {
    final form = grammar.form;
    if (form != null) {
      return _verbFormPatterns[form] ?? _literalPattern(root, lemma);
    }
    final literal = _literalPattern(root, lemma);
    if (literal != null && _isFormIPast(literal, root)) return literal;
    return root.length >= 4 ? 'فَعْلَلَ' : 'فَعَلَ';
  }
  final form = grammar.form ?? '';
  if (grammar.derivation == 'ACT PCPL') {
    return _activeParticiplePatterns[form] ?? _literalPattern(root, lemma);
  }
  if (grammar.derivation == 'PASS PCPL') {
    return _passiveParticiplePatterns[form] ?? _literalPattern(root, lemma);
  }
  if (grammar.derivation == 'VN') {
    final canonical = _verbalNounPatterns[form];
    if (canonical != null) return canonical;
  }
  return _literalPattern(root, lemma);
}

bool _isFormIPast(String pattern, String root) {
  final letters = [
    for (final code in pattern.codeUnits)
      if (isArabicBaseLetter(code)) String.fromCharCode(code),
  ];
  if (root.length >= 4) return letters.join() == 'فعلل';
  return letters.join() == 'فعل' || letters.join() == 'فع';
}

/// Writes ف ع ل in place of the root radicals of [lemma], keeping affixes and
/// the vowels the word actually carries.
String? _literalPattern(String root, String lemma) {
  if (lemma.startsWith('ٱل')) return null;
  final rawGroups = _letterGroups(lemma);
  if (rawGroups.isEmpty) return null;
  final groups = [
    for (final group in rawGroups) (letter: group.letter, text: group.text),
  ];
  final first = groups.first;
  if (first.text.startsWith('${first.letter}\u0651') &&
      !(root.length >= 2 && root[0] == root[1])) {
    groups[0] = (
      letter: first.letter,
      text: first.text.replaceFirst('\u0651', ''),
    );
  }
  final letters = [for (final group in groups) group.letter];
  final pairs = _align(root, letters);
  final radicalOf = <int, int>{};
  final usedRoot = <int>{};
  for (final (rootIndex, letterIndex) in pairs) {
    var index = rootIndex;
    for (var k = 0; k < rootIndex; k++) {
      if (root[k] == root[rootIndex] && !usedRoot.contains(k)) {
        index = k;
        break;
      }
    }
    usedRoot.add(index);
    radicalOf[letterIndex] = index;
  }
  const radicals = ['ف', 'ع', 'ل', 'ل'];
  final out = StringBuffer();
  String? previousVowel;
  for (var i = 0; i < groups.length; i++) {
    final group = groups[i];
    final index = group.text.indexOf(group.letter);
    final before = index > 0 ? group.text.substring(0, index) : '';
    final marks = index >= 0
        ? group.text.substring(index + group.letter.length)
        : '';
    final radical = radicalOf[i];
    if (radical == null) {
      out.write(group.text);
      previousVowel = _lastShortVowel(marks) ?? previousVowel;
      continue;
    }
    final replacement = radicals[radical];
    final hasMark = marks.codeUnits.any(
      (code) => code >= 0x064B && code <= 0x0652,
    );
    final longVowel = 'اوىي'.contains(group.letter);
    if (longVowel && !hasMark && previousVowel != null) {
      out.write('$before$replacement$previousVowel');
    } else {
      out.write('$before$replacement$marks');
    }
    previousVowel = _lastShortVowel(marks) ?? previousVowel;
  }
  return out.toString();
}

String? _lastShortVowel(String marks) {
  String? vowel;
  for (final code in marks.codeUnits) {
    if (code == 0x064E) {
      vowel = '\u064E';
    } else if (code == 0x064F) {
      vowel = '\u064F';
    } else if (code == 0x0650) {
      vowel = '\u0650';
    }
  }
  return vowel;
}

/// Parses the packaged TSV in a background isolate.
@visibleForTesting
Map<String, WordGrammar> parseGrammarTsv(String raw) {
  final words = <String, WordGrammar>{};
  for (final line in raw.split('\n')) {
    if (line.isEmpty || line.codeUnitAt(0) == 0x23) continue; // '#'
    final fields = line.split('\t');
    if (fields.length < 8) continue;
    words[fields[0]] = WordGrammar(
      pos: _value(fields[1]),
      caseMarker: _value(fields[2]),
      state: _value(fields[3]),
      mood: _value(fields[4]),
      tense: _value(fields[5]),
      root: _value(fields[6]),
      lemma: _value(fields[7]),
      pattern: fields.length > 8 ? _value(fields[8]) : null,
      surface: fields.length > 9 ? _value(fields[9]) : null,
      voice: fields.length > 10 ? _value(fields[10]) : null,
      form: fields.length > 11 ? _value(fields[11]) : null,
      derivation: fields.length > 12 ? _value(fields[12]) : null,
      personGenderNumber: fields.length > 13 ? _value(fields[13]) : null,
      special: fields.length > 14 ? _value(fields[14]) : null,
      segments: fields.length > 15 ? _parseSegments(fields[15]) : const [],
    );
  }
  return words;
}

List<WordSegment> _parseSegments(String raw) {
  if (raw.isEmpty) return const [];
  final segments = <WordSegment>[];
  for (final item in raw.split(';')) {
    if (item.isEmpty) continue;
    final fields = item.split(',');
    if (fields.length < 4) continue;
    final kind = switch (fields[0]) {
      'prefix' => SegmentKind.prefix,
      'suffix' => SegmentKind.suffix,
      _ => SegmentKind.stem,
    };
    final featureRaw = fields[2].trim();
    segments.add(
      WordSegment(
        kind: kind,
        pos: fields[1],
        features: featureRaw.isEmpty ? const [] : featureRaw.split(' '),
        letterCount: int.tryParse(fields[3]) ?? 0,
      ),
    );
  }
  return segments;
}

String? _value(String raw) {
  final trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// The three word classes of classical Arabic grammar: اسم (noun), فعل (verb)
/// and حرف (particle). The corpus' finer part-of-speech codes map onto these.
enum GrammarClass { noun, verb, particle, other }

GrammarClass grammarClassOf(String? pos) {
  switch (pos) {
    // اسم — nouns, including adjectives, pronouns, adverbs of time/place and
    // verbal nouns (اسم فعل).
    case 'N':
    case 'PN':
    case 'ADJ':
    case 'PRON':
    case 'REL':
    case 'DEM':
    case 'T':
    case 'LOC':
    case 'IMPN':
      return GrammarClass.noun;
    // فعل.
    case 'V':
      return GrammarClass.verb;
    // حرف — prepositions, conjunctions, determiners and the various
    // particles of negation, condition, interrogation, emphasis and so on.
    case 'P':
    case 'DET':
    case 'CONJ':
    case 'RES':
    case 'NEG':
    case 'INTG':
    case 'COND':
    case 'VOC':
    case 'ANS':
    case 'INC':
    case 'EXP':
    case 'SUR':
    case 'SUB':
    case 'ACC':
    case 'CERT':
    case 'PRO':
    case 'RET':
    case 'EXL':
    case 'AMD':
    case 'INT':
    case 'FUT':
    case 'EXH':
    case 'AVR':
    case 'SUP':
    case 'EMPH':
    case 'IMPV':
    case 'PRP':
    case 'CAUS':
    case 'CIRC':
    case 'COM':
    case 'EQ':
    case 'PREV':
    case 'REM':
    case 'RSLT':
      return GrammarClass.particle;
    default:
      return GrammarClass.other;
  }
}

/// True when the word is a bare particle with no root letters, e.g. مِن, and
/// should be shown entirely in the particle colour.
bool isStandaloneParticle(WordGrammar? grammar) =>
    grammar != null &&
    grammarClassOf(grammar.pos) == GrammarClass.particle &&
    !(grammar.pattern?.contains('R') ?? false);

/// The classical names of the three word classes.
String grammarClassLabel(GrammarClass wordClass, String language) {
  switch (wordClass) {
    case GrammarClass.noun:
      return language == 'ar' ? 'اسم' : 'Ism (noun)';
    case GrammarClass.verb:
      return language == 'ar' ? 'فعل' : 'Fiʿl (verb)';
    case GrammarClass.particle:
      return language == 'ar' ? 'حرف' : 'Ḥarf (particle)';
    case GrammarClass.other:
      return language == 'ar' ? 'أخرى' : 'Other';
  }
}

/// The role a run of letters plays inside a word.
enum WordPartKind { root, affix, stem, particle }

@immutable
class WordPart {
  const WordPart(this.kind, this.text);

  final WordPartKind kind;
  final String text;

  @override
  String toString() => 'WordPart($kind, $text)';
}

/// Splits [arabic] into runs sharing a morphological role, using the corpus
/// [pattern] (one `R`/`A`/`S` per base letter of the corpus [surface] form).
/// Returns null when the pattern cannot be aligned with the displayed text,
/// in which case the word should keep a single colour.
List<WordPart>? splitWordParts(
  String arabic,
  String? pattern,
  String? surface, {
  bool standaloneParticle = false,
}) {
  if (arabic.isEmpty) return null;
  if (standaloneParticle) {
    return [WordPart(WordPartKind.particle, arabic)];
  }
  if (pattern == null || surface == null) return null;
  if (pattern.length != surface.length) return null;
  final groups = _letterGroups(arabic);
  if (groups.isEmpty) return null;
  final letters = [for (final group in groups) group.letter];
  final classes = List<String>.filled(groups.length, 'S');
  if (letters.join() == surface) {
    for (var i = 0; i < groups.length; i++) {
      classes[i] = pattern[i];
    }
  } else {
    for (final (surfaceIndex, letterIndex) in _align(surface, letters)) {
      classes[letterIndex] = pattern[surfaceIndex];
    }
  }
  final parts = <WordPart>[];
  for (var i = 0; i < groups.length; i++) {
    final kind = _kindOf(classes[i]);
    if (parts.isNotEmpty && parts.last.kind == kind) {
      parts[parts.length - 1] = WordPart(
        kind,
        parts.last.text + groups[i].text,
      );
    } else {
      parts.add(WordPart(kind, groups[i].text));
    }
  }
  return parts;
}

WordPartKind _kindOf(String code) {
  switch (code) {
    case 'R':
      return WordPartKind.root;
    case 'A':
      return WordPartKind.affix;
    default:
      return WordPartKind.stem;
  }
}

/// Voice with the Quranic Arabic Corpus' documented default: verbs are active
/// unless tagged PASS.
String? effectiveVoice(WordGrammar grammar) {
  if (grammar.pos == 'V') return grammar.voice ?? 'ACT';
  return grammar.voice;
}

/// Mood with the corpus' documented default: imperfect verbs are indicative
/// unless tagged SUBJ or JUS. Perfect and imperative verbs have no mood.
String? effectiveMood(WordGrammar grammar) {
  if (grammar.tense != 'IMPF') return null;
  return grammar.mood ?? 'IND';
}

/// Splits the displayed [arabic] word into slices matching the corpus segments
/// of [grammar], keeping each segment's piece of the pattern and surface.
List<WordSegmentSlice> splitWordSegments(
  String arabic,
  WordGrammar grammar,
) {
  final surface = grammar.surface;
  final pattern = grammar.pattern;
  final segments = grammar.segments;
  if (arabic.isEmpty ||
      surface == null ||
      pattern == null ||
      segments.isEmpty ||
      surface.length != pattern.length) {
    return const [];
  }
  final segmentOfSurface = <int>[];
  for (var i = 0; i < segments.length; i++) {
    for (var k = 0; k < segments[i].letterCount; k++) {
      segmentOfSurface.add(i);
    }
  }
  if (segmentOfSurface.length != surface.length) return const [];
  final groups = _letterGroups(arabic);
  if (groups.isEmpty) return const [];
  final letters = [for (final group in groups) group.letter];
  final segmentOfGroup = List<int?>.filled(groups.length, null);
  if (letters.length == surface.length && letters.join() == surface) {
    for (var i = 0; i < groups.length; i++) {
      segmentOfGroup[i] = segmentOfSurface[i];
    }
  } else {
    for (final (surfaceIndex, letterIndex) in _align(surface, letters)) {
      segmentOfGroup[letterIndex] = segmentOfSurface[surfaceIndex];
    }
    int? last;
    for (var i = 0; i < segmentOfGroup.length; i++) {
      if (segmentOfGroup[i] != null) {
        last = segmentOfGroup[i];
      } else if (last != null) {
        segmentOfGroup[i] = last;
      }
    }
    int? next;
    for (var i = segmentOfGroup.length - 1; i >= 0; i--) {
      if (segmentOfGroup[i] != null) {
        next = segmentOfGroup[i];
      } else if (next != null) {
        segmentOfGroup[i] = next;
      }
    }
  }
  final texts = List<StringBuffer>.generate(
    segments.length,
    (_) => StringBuffer(),
  );
  for (var i = 0; i < groups.length; i++) {
    final index = segmentOfGroup[i] ?? 0;
    texts[index].write(groups[i].text);
  }
  final slices = <WordSegmentSlice>[];
  var offset = 0;
  for (var i = 0; i < segments.length; i++) {
    final count = segments[i].letterCount;
    final end = offset + count;
    if (end > surface.length) break;
    slices.add(
      WordSegmentSlice(
        segment: segments[i],
        text: texts[i].toString(),
        pattern: pattern.substring(offset, end),
        surface: surface.substring(offset, end),
      ),
    );
    offset = end;
  }
  return slices;
}

/// Localised grammatical descriptors for one segment's corpus features.
/// The segment's part of speech is handled separately by the caller.
List<String> describeSegmentFeatures(WordSegment segment, String language) {
  final out = <String>[];
  String? aspect;
  String? mood;
  String? voice;
  String? form;
  String? derivation;
  String? caseMarker;
  String? state;
  String? pgn;
  var hasPcpl = false;
  for (final token in segment.features) {
    if (token == 'PERF' || token == 'IMPF' || token == 'IMPV') {
      aspect = token;
    } else if (token.startsWith('MOOD:')) {
      mood = token.substring(5);
    } else if (token == 'NOM' || token == 'ACC' || token == 'GEN') {
      caseMarker = token;
    } else if (token == 'DEF' || token == 'INDEF') {
      state = token;
    } else if (token == 'ACT' || token == 'PASS') {
      voice = token;
    } else if (_formPattern.hasMatch(token)) {
      form = token.substring(1, token.length - 1);
    } else if (token == 'PCPL') {
      hasPcpl = true;
    } else if (token == 'VN') {
      derivation = 'VN';
    } else if (_pgnTokenPattern.hasMatch(token)) {
      pgn = token;
    } else if (token.startsWith('PRON:')) {
      pgn = token.substring(5);
    } else if (token == '+n:EMPH') {
      out.add(_tokenLabels['+n:EMPH']![language] ?? 'Emphatic nūn');
    } else if (token == '+VOC') {
      out.add(_tokenLabels['+VOC']![language] ?? 'Vocative suffix');
    }
  }
  if (hasPcpl) {
    derivation = voice == 'PASS' ? 'PASS PCPL' : 'ACT PCPL';
  }
  if (aspect != null) {
    final label = grammarTenseLabel(aspect, language);
    if (label != null) out.add(label);
  }
  if (segment.pos == 'V') {
    final effective = voice ?? 'ACT';
    final label = grammarVoiceLabel(effective, language);
    if (label != null) out.add(label);
  } else if (voice != null) {
    final label = grammarVoiceLabel(voice, language);
    if (label != null) out.add(label);
  }
  if (aspect == 'IMPF') {
    final label = grammarMoodLabel(mood ?? 'IND', language);
    if (label != null) out.add(label);
  } else if (mood != null) {
    final label = grammarMoodLabel(mood, language);
    if (label != null) out.add(label);
  }
  if (form != null) {
    final label = grammarFormLabel(form, language);
    if (label != null) out.add(label);
  }
  if (derivation != null) {
    final label = grammarDerivationLabel(derivation, language);
    if (label != null) out.add(label);
  }
  if (caseMarker != null) {
    final label = grammarCaseLabel(caseMarker, language);
    if (label != null) out.add(label);
  }
  if (state != null) {
    final label = grammarStateLabel(state, language);
    if (label != null) out.add(label);
  }
  if (pgn != null) {
    final label = grammarPgnLabel(pgn, language);
    if (label != null) out.add(label);
  }
  return out;
}

final _formPattern = RegExp(r'^\([IVX]+\)$');
final _pgnTokenPattern = RegExp(
  r'^(?:[123](?:[MF])?[SDP]|[MF](?:[SDP])?|[SDP])$',
);

const Map<String, Map<String, String>> _tokenLabels = {
  '+n:EMPH': {'en': 'Emphatic nūn', 'ar': 'نون التوكيد'},
  '+VOC': {'en': 'Vocative suffix', 'ar': 'لاحقة النداء'},
};

class _LetterGroup {
  const _LetterGroup(this.letter, this.text);

  final String letter;
  final String text;
}

/// Groups each base letter with the marks that follow it.
List<_LetterGroup> _letterGroups(String text) {
  final groups = <_LetterGroup>[];
  var i = 0;
  while (i < text.length && !isArabicBaseLetter(text.codeUnitAt(i))) {
    i++;
  }
  final leading = text.substring(0, i);
  while (i < text.length) {
    final start = i;
    i++;
    while (i < text.length && !isArabicBaseLetter(text.codeUnitAt(i))) {
      i++;
    }
    final letter = text.substring(start, start + 1);
    final tail = text.substring(start, i);
    groups.add(_LetterGroup(letter, groups.isEmpty ? '$leading$tail' : tail));
  }
  return groups;
}

/// True for the letters of the Arabic script, false for harakat, waqf marks,
/// tatweel and other combining marks.
bool isArabicBaseLetter(int code) {
  if (code >= 0x0621 && code <= 0x063A) return true;
  if (code >= 0x0641 && code <= 0x064A) return true;
  if (code >= 0x066E && code <= 0x066F) return true;
  if (code >= 0x0671 && code <= 0x06D3) return true;
  if (code >= 0x06EE && code <= 0x06EF) return true;
  if (code >= 0x06FA && code <= 0x06FC) return true;
  if (code == 0x06FF) return true;
  if (code >= 0x0750 && code <= 0x077F) return true;
  if (code >= 0x08A0 && code <= 0x08B4) return true;
  if (code >= 0x08B6 && code <= 0x08BD) return true;
  return false;
}

/// Weak and hamza letters are freely interchangeable when matching the
/// corpus' underlying spelling against the written word.
const _weakLetters = 'اأإآٱءؤئوىي';

String _letterClass(String letter) =>
    _weakLetters.contains(letter) ? 'ا' : letter;

/// Weighted longest-common-subsequence: exact letter matches outrank weak
/// letter matches, so a written seat is not consumed by an unwritten hamza.
List<(int, int)> _align(String surface, List<String> displayed) {
  final rows = surface.length;
  final cols = displayed.length;
  final scores = List.generate(
    rows + 1,
    (_) => List<int>.filled(cols + 1, 0),
  );
  for (var i = 1; i <= rows; i++) {
    for (var j = 1; j <= cols; j++) {
      final a = surface[i - 1];
      final b = displayed[j - 1];
      final weight = a == b
          ? 2
          : (_letterClass(a) == _letterClass(b) ? 1 : 0);
      var best = scores[i - 1][j];
      if (scores[i][j - 1] > best) best = scores[i][j - 1];
      if (weight > 0 && scores[i - 1][j - 1] + weight > best) {
        best = scores[i - 1][j - 1] + weight;
      }
      scores[i][j] = best;
    }
  }
  final pairs = <(int, int)>[];
  var i = rows;
  var j = cols;
  while (i > 0 && j > 0) {
    final a = surface[i - 1];
    final b = displayed[j - 1];
    final weight = a == b
        ? 2
        : (_letterClass(a) == _letterClass(b) ? 1 : 0);
    if (weight > 0 && scores[i][j] == scores[i - 1][j - 1] + weight) {
      pairs.add((i - 1, j - 1));
      i--;
      j--;
    } else if (scores[i - 1][j] >= scores[i][j - 1]) {
      i--;
    } else {
      j--;
    }
  }
  return pairs.reversed.toList();
}

/// Human labels for the corpus codes, in the two app languages. The corpus
/// itself is English-only, so the Arabic names come from classical grammar
/// terminology rather than the raw codes.
const Map<String, Map<String, String>> _posLabels = {
  'N': {'en': 'Ism (noun)', 'ar': 'اسم'},
  'PN': {'en': 'Proper noun', 'ar': 'اسم علم'},
  'ADJ': {'en': 'Adjective', 'ar': 'صفة'},
  'IMPN': {'en': 'Imperative verbal noun', 'ar': 'اسم فعل أمر'},
  'PRON': {'en': 'Pronoun', 'ar': 'ضمير'},
  'DEM': {'en': 'Demonstrative pronoun', 'ar': 'اسم إشارة'},
  'REL': {'en': 'Relative pronoun', 'ar': 'اسم موصول'},
  'T': {'en': 'Time adverb', 'ar': 'ظرف زمان'},
  'LOC': {'en': 'Place adverb', 'ar': 'ظرف مكان'},
  'V': {'en': 'Fiʿl (verb)', 'ar': 'فعل'},
  'P': {'en': 'Preposition', 'ar': 'حرف جر'},
  'DET': {'en': 'Determiner', 'ar': 'أداة تعريف'},
  'EMPH': {'en': 'Emphatic particle', 'ar': 'لام التوكيد'},
  'IMPV': {'en': 'Imperative particle', 'ar': 'لام الأمر'},
  'PRP': {'en': 'Purpose particle', 'ar': 'لام التعليل'},
  'CONJ': {'en': 'Conjunction', 'ar': 'حرف عطف'},
  'SUB': {'en': 'Subordinating conjunction', 'ar': 'حرف مصدري'},
  'ACC': {'en': 'Accusative particle', 'ar': 'حرف نصب'},
  'AMD': {'en': 'Amendment particle', 'ar': 'حرف استدراك'},
  'ANS': {'en': 'Answer particle', 'ar': 'حرف جواب'},
  'AVR': {'en': 'Aversion particle', 'ar': 'حرف ردع'},
  'CAUS': {'en': 'Particle of cause', 'ar': 'حرف سببية'},
  'CERT': {'en': 'Particle of certainty', 'ar': 'حرف تحقيق'},
  'CIRC': {'en': 'Circumstantial particle', 'ar': 'حرف حال'},
  'COM': {'en': 'Comitative particle', 'ar': 'واو المعية'},
  'COND': {'en': 'Conditional particle', 'ar': 'حرف شرط'},
  'EQ': {'en': 'Equalization particle', 'ar': 'حرف تسوية'},
  'EXH': {'en': 'Exhortation particle', 'ar': 'حرف تحضيض'},
  'EXL': {'en': 'Explanation particle', 'ar': 'حرف تفصيل'},
  'EXP': {'en': 'Exceptive particle', 'ar': 'أداة استثناء'},
  'FUT': {'en': 'Future particle', 'ar': 'حرف استقبال'},
  'INC': {'en': 'Inceptive particle', 'ar': 'حرف ابتداء'},
  'INT': {'en': 'Particle of interpretation', 'ar': 'حرف تفسير'},
  'INTG': {'en': 'Interrogative particle', 'ar': 'حرف استفهام'},
  'NEG': {'en': 'Negative particle', 'ar': 'حرف نفي'},
  'PREV': {'en': 'Preventive particle', 'ar': 'حرف كاف'},
  'PRO': {'en': 'Prohibition particle', 'ar': 'حرف نهي'},
  'REM': {'en': 'Resumption particle', 'ar': 'حرف استئناف'},
  'RES': {'en': 'Restriction particle', 'ar': 'أداة حصر'},
  'RET': {'en': 'Retraction particle', 'ar': 'حرف إضراب'},
  'RSLT': {'en': 'Result particle', 'ar': 'حرف واقع في جواب الشرط'},
  'SUP': {'en': 'Supplemental particle', 'ar': 'حرف زائد'},
  'SUR': {'en': 'Surprise particle', 'ar': 'حرف فجاءة'},
  'VOC': {'en': 'Vocative particle', 'ar': 'حرف نداء'},
  'INL': {'en': 'Quranic initials', 'ar': 'حروف مقطعة'},
};

const Map<String, Map<String, String>> _caseLabels = {
  'NOM': {'en': 'Marfūʿ (nominative)', 'ar': 'مرفوع'},
  'ACC': {'en': 'Manṣūb (accusative)', 'ar': 'منصوب'},
  'GEN': {'en': 'Majrūr (genitive)', 'ar': 'مجرور'},
};

const Map<String, Map<String, String>> _stateLabels = {
  'DEF': {'en': 'Maʿrifah (definite)', 'ar': 'معرفة'},
  'INDEF': {'en': 'Nakirah (indefinite)', 'ar': 'نكرة'},
};

const Map<String, Map<String, String>> _moodLabels = {
  'IND': {'en': 'Marfūʿ (indicative)', 'ar': 'مرفوع'},
  'SUBJ': {'en': 'Manṣūb (subjunctive)', 'ar': 'منصوب'},
  'JUS': {'en': 'Majzūm (jussive)', 'ar': 'مجزوم'},
};

const Map<String, Map<String, String>> _tenseLabels = {
  'PERF': {'en': 'Māḍī (perfect)', 'ar': 'ماضٍ'},
  'IMPF': {'en': 'Muḍāriʿ (imperfect)', 'ar': 'مضارع'},
  'IMPV': {'en': 'Amr (imperative)', 'ar': 'أمر'},
};

const Map<String, Map<String, String>> _voiceLabels = {
  'ACT': {'en': 'Maʿlūm (active)', 'ar': 'مبني للمعلوم'},
  'PASS': {'en': 'Majhūl (passive)', 'ar': 'مبني للمجهول'},
};

const Map<String, Map<String, String>> _derivationLabels = {
  'ACT PCPL': {'en': 'Ism fāʿil (active participle)', 'ar': 'اسم الفاعل'},
  'PASS PCPL': {'en': 'Ism mafʿūl (passive participle)', 'ar': 'اسم المفعول'},
  'VN': {'en': 'Maṣdar (verbal noun)', 'ar': 'المصدر'},
};

const Map<String, Map<String, String>> _formLabels = {
  'I': {'en': 'Form I', 'ar': 'الصيغة الأولى'},
  'II': {'en': 'Form II', 'ar': 'الصيغة الثانية'},
  'III': {'en': 'Form III', 'ar': 'الصيغة الثالثة'},
  'IV': {'en': 'Form IV', 'ar': 'الصيغة الرابعة'},
  'V': {'en': 'Form V', 'ar': 'الصيغة الخامسة'},
  'VI': {'en': 'Form VI', 'ar': 'الصيغة السادسة'},
  'VII': {'en': 'Form VII', 'ar': 'الصيغة السابعة'},
  'VIII': {'en': 'Form VIII', 'ar': 'الصيغة الثامنة'},
  'IX': {'en': 'Form IX', 'ar': 'الصيغة التاسعة'},
  'X': {'en': 'Form X', 'ar': 'الصيغة العاشرة'},
  'XI': {'en': 'Form XI', 'ar': 'الصيغة الحادية عشرة'},
  'XII': {'en': 'Form XII', 'ar': 'الصيغة الثانية عشرة'},
};

const Map<String, Map<String, String>> _pgnLabels = {
  '1S': {'en': 'First person singular', 'ar': 'المتكلم المفرد'},
  '1P': {'en': 'First person plural', 'ar': 'المتكلم الجمع'},
  '2D': {'en': 'Second person dual', 'ar': 'المخاطب المثنى'},
  '2MD': {'en': 'Second person masculine dual', 'ar': 'المخاطب المثنى المذكر'},
  '2FD': {'en': 'Second person feminine dual', 'ar': 'المخاطبة المثنى المؤنثة'},
  '2MP': {'en': 'Second person masculine plural', 'ar': 'المخاطب جمع المذكر'},
  '2FP': {'en': 'Second person feminine plural', 'ar': 'المخاطبات جمع المؤنث'},
  '2MS': {'en': 'Second person masculine singular', 'ar': 'المخاطب المفرد المذكر'},
  '2FS': {'en': 'Second person feminine singular', 'ar': 'المخاطبة المفردة المؤنثة'},
  '3D': {'en': 'Third person dual', 'ar': 'الغائب المثنى'},
  '3MD': {'en': 'Third person masculine dual', 'ar': 'الغائب المثنى المذكر'},
  '3FD': {'en': 'Third person feminine dual', 'ar': 'الغائبة المثنى المؤنثة'},
  '3MP': {'en': 'Third person masculine plural', 'ar': 'الغائب جمع المذكر'},
  '3FP': {'en': 'Third person feminine plural', 'ar': 'الغائبات جمع المؤنث'},
  '3MS': {'en': 'Third person masculine singular', 'ar': 'الغائب المفرد المذكر'},
  '3FS': {'en': 'Third person feminine singular', 'ar': 'الغائبة المفردة المؤنثة'},
  'M': {'en': 'Masculine', 'ar': 'مذكر'},
  'F': {'en': 'Feminine', 'ar': 'مؤنث'},
  'MS': {'en': 'Masculine singular', 'ar': 'مفرد مذكر'},
  'MD': {'en': 'Masculine dual', 'ar': 'مثنى مذكر'},
  'MP': {'en': 'Masculine plural', 'ar': 'جمع مذكر'},
  'FS': {'en': 'Feminine singular', 'ar': 'مفرد مؤنث'},
  'FD': {'en': 'Feminine dual', 'ar': 'مثنى مؤنث'},
  'FP': {'en': 'Feminine plural', 'ar': 'جمع مؤنث'},
  'P': {'en': 'Plural', 'ar': 'جمع'},
};

String? grammarPosLabel(String? code, String language) =>
    _label(_posLabels, code, language);

String? grammarCaseLabel(String? code, String language) =>
    _label(_caseLabels, code, language);

String? grammarStateLabel(String? code, String language) =>
    _label(_stateLabels, code, language);

String? grammarMoodLabel(String? code, String language) =>
    _label(_moodLabels, code, language);

String? grammarTenseLabel(String? code, String language) =>
    _label(_tenseLabels, code, language);

String? grammarVoiceLabel(String? code, String language) =>
    _label(_voiceLabels, code, language);

String? grammarDerivationLabel(String? code, String language) =>
    _label(_derivationLabels, code, language);

String? grammarFormLabel(String? code, String language) =>
    _label(_formLabels, code, language);

String? grammarPgnLabel(String? code, String language) =>
    _label(_pgnLabels, code, language);

String? _label(
  Map<String, Map<String, String>> labels,
  String? code,
  String language,
) {
  if (code == null) return null;
  final entry = labels[code];
  if (entry == null) return code;
  return entry[language] ?? entry['en'];
}
