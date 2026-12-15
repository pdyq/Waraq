// Builds the per-word morphology table used by the reader from the Quranic
// Arabic Corpus (morphology, version 0.4).
//
// Usage:
//   fvm dart run tool/build_grammar.dart <quranic-corpus-morphology-0.4.txt>
//       [assets/data/quranic_grammar.tsv]
//
// The corpus file is downloaded from https://corpus.quran.com/download/
// (GPL-3.0, © 2011 Kais Dukes). It is not committed to the repository. This
// script rewrites assets/data/quranic_grammar.tsv in place.
//
// Columns (tab separated, one row per word):
//   0  surah:ayah:word
//   1  stem part-of-speech code (N, V, P, …)
//   2  case (NOM, ACC, GEN)
//   3  state (DEF, INDEF)
//   4  mood (IND, SUBJ, JUS)
//   5  aspect (PERF, IMPF, IMPV)
//   6  root (Arabic base letters)
//   7  lemma (Arabic, with diacritics)
//   8  per-letter pattern, one letter per base letter of `surface`:
//      R = root radical, A = attached prefix/suffix, S = other stem letter
//   9  surface (corpus base letters for the word)
//   10 voice (ACT, PASS)
//   11 verb form (I … XII)
//   12 derivation (ACT PCPL, PASS PCPL, VN)
//   13 person/gender/number code (1S, 2MS, 3MP, MS, M, …)
//   14 special group (SP)
//   15 segments separated by ';', each `kind,pos,features,length` where kind
//      is prefix/stem/suffix, features is space-joined raw corpus tags and
//      length is the number of base letters of that segment in `surface`.

import 'dart:io';

const _baseHeaders = [
  '# Quranic Arabic Corpus (morphology, version 0.4)',
  '# Copyright (C) 2011 Kais Dukes — GNU General Public License',
  '# Annotation used with attribution to the Quranic Arabic Corpus, http://corpus.quran.com',
  '# Quranic text underlying the annotation: Tanzil Quran Text (Uthmani 1.0.2),',
  '# Copyright (C) 2008-2009 Tanzil.info, CC BY-ND 3.0 Unported.',
];

const _formatHeader =
    '# Modified work: fields selected/reordered from the corpus and a per-letter '
    'root/affix pattern and segment list added (2026-12-15). Released under GPL-3.0.\n'
    '# Format: surah:ayah:word<TAB>pos<TAB>case<TAB>state<TAB>mood<TAB>aspect'
    '<TAB>root<TAB>lemma<TAB>pattern(R=root, A=affix, S=stem)<TAB>surface'
    '<TAB>voice<TAB>form<TAB>derivation<TAB>pgn<TAB>special<TAB>segments';

class _Segment {
  _Segment({
    required this.index,
    required this.kind,
    required this.letters,
    required this.pos,
    required this.features,
    required this.root,
    required this.lemma,
    required this.special,
    required this.caseMarker,
    required this.state,
    required this.mood,
    required this.aspect,
    required this.voice,
    required this.form,
    required this.derivation,
    required this.pgn,
  });

  final int index;
  final String kind; // prefix, stem, suffix
  final List<String> letters;
  final String pos;
  final List<String> features;
  final List<String> root;
  final String? lemma;
  final String? special;
  final String? caseMarker;
  final String? state;
  final String? mood;
  final String? aspect;
  final String? voice;
  final String? form;
  final String? derivation;
  final String? pgn;

  bool get isAffix => kind != 'stem';
}

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln(
      'usage: dart run tool/build_grammar.dart '
      '<quranic-corpus-morphology-0.4.txt> [assets/data/quranic_grammar.tsv]',
    );
    exitCode = 64;
    return;
  }
  final words = _readMorph(File(args[0]));
  final tsv = File(
    args.length > 1 ? args[1] : 'assets/data/quranic_grammar.tsv',
  );
  final out = <String>[..._baseHeaders, _formatHeader];
  final keys = words.keys.toList()..sort(_compareKeys);
  for (final key in keys) {
    out.add(_row(key, words[key]!));
  }
  await tsv.writeAsString('${out.join('\n')}\n');
  stdout.writeln('wrote ${keys.length} words');
}

int _compareKeys(String a, String b) {
  final left = a.split(':').map(int.parse).toList();
  final right = b.split(':').map(int.parse).toList();
  for (var i = 0; i < 3; i++) {
    final diff = left[i] - right[i];
    if (diff != 0) return diff;
  }
  return 0;
}

Map<String, List<_Segment>> _readMorph(File file) {
  final words = <String, List<_Segment>>{};
  for (final line in file.readAsLinesSync()) {
    if (!line.startsWith('(')) continue;
    final fields = line.split('\t');
    if (fields.length < 4) continue;
    final location = fields[0].substring(1, fields[0].length - 1).split(':');
    if (location.length < 4) continue;
    final key = '${location[0]}:${location[1]}:${location[2]}';
    final index = int.tryParse(location[3]) ?? 0;
    final segment = _parseSegment(index, fields);
    words.putIfAbsent(key, () => <_Segment>[]).add(segment);
  }
  for (final segments in words.values) {
    segments.sort((a, b) => a.index.compareTo(b.index));
  }
  return words;
}

_Segment _parseSegment(int index, List<String> fields) {
  final surface = fields[1];
  final pos = fields[2];
  final tags = fields[3].split('|');
  final marker = tags.first;
  final kind = marker == 'PREFIX'
      ? 'prefix'
      : marker == 'SUFFIX'
      ? 'suffix'
      : 'stem';
  final letters = _letters(surface);
  final features = <String>[];
  final root = <String>[];
  String? lemma;
  String? special;
  String? caseMarker;
  String? state;
  String? mood;
  String? aspect;
  String? voice;
  String? form;
  String? derivation;
  String? pgn;
  var hasPcpl = false;
  for (final tag in tags.skip(1)) {
    if (tag.startsWith('POS:')) continue;
    if (tag.startsWith('LEM:')) {
      lemma = _decode(tag.substring(4), keepDiacritics: true);
      continue;
    }
    if (tag.startsWith('ROOT:')) {
      root.addAll(_letters(tag.substring(5)));
      continue;
    }
    if (tag.startsWith('SP:')) {
      special = _decode(tag.substring(3), keepDiacritics: true);
      continue;
    }
    features.add(tag);
    if (tag == 'PCPL') {
      hasPcpl = true;
    } else if (tag == 'VN') {
      derivation = 'VN';
    } else if (tag.startsWith('MOOD:')) {
      mood = tag.substring(5);
    } else if (tag == 'PERF' || tag == 'IMPF' || tag == 'IMPV') {
      aspect = tag;
    } else if (tag == 'ACT' || tag == 'PASS') {
      voice = tag;
    } else if (tag == 'NOM' || tag == 'ACC' || tag == 'GEN') {
      caseMarker = tag;
    } else if (tag == 'DEF' || tag == 'INDEF') {
      state = tag;
    } else if (RegExp(r'^\([IVX]+\)$').hasMatch(tag)) {
      form = tag.substring(1, tag.length - 1);
    } else if (_pgnPattern.hasMatch(tag)) {
      pgn = tag;
    }
  }
  if (hasPcpl) {
    derivation = voice == 'PASS' ? 'PASS PCPL' : 'ACT PCPL';
  }
  return _Segment(
    index: index,
    kind: kind,
    letters: letters,
    pos: pos,
    features: features,
    root: root,
    lemma: lemma,
    special: special,
    caseMarker: caseMarker,
    state: state,
    mood: mood,
    aspect: aspect,
    voice: voice,
    form: form,
    derivation: derivation,
    pgn: pgn,
  );
}

final _pgnPattern = RegExp(
  r'^(?:[123](?:[MF])?[SDP]|[MF](?:[SDP])?|[SDP])$',
);

String _row(String key, List<_Segment> segments) {
  final firstStem = segments.firstWhere(
    (segment) => !segment.isAffix,
    orElse: () => segments.first,
  );
  final surface = segments.expand((segment) => segment.letters).join();
  final pattern = _pattern(segments);
  if (surface.isEmpty) {
    throw StateError('$key has no surface letters');
  }
  // Every word's stem POS and features are taken from its first stem segment.
  final pos = firstStem.pos;
  final root = firstStem.root.join();
  final lemma = firstStem.lemma ?? '';
  final segmentsField = segments
      .map(
        (segment) =>
            '${segment.kind},${segment.pos},${segment.features.join(' ')},'
            '${segment.letters.length}',
      )
      .join(';');
  return [
    key,
    pos,
    firstStem.caseMarker ?? '',
    firstStem.state ?? '',
    firstStem.mood ?? '',
    firstStem.aspect ?? '',
    root,
    lemma,
    pattern,
    surface,
    firstStem.voice ?? '',
    firstStem.form ?? '',
    firstStem.derivation ?? '',
    firstStem.pgn ?? '',
    firstStem.special ?? '',
    segmentsField,
  ].join('\t');
}

String _pattern(List<_Segment> segments) {
  final stems = segments.where((segment) => !segment.isAffix).toList();
  final stemLetters = <String>[];
  final owners = <int>[];
  for (var s = 0; s < stems.length; s++) {
    for (final letter in stems[s].letters) {
      stemLetters.add(letter);
      owners.add(s);
    }
  }
  final root = stems.isEmpty ? <String>[] : stems.first.root;
  final marked = List<bool>.filled(stemLetters.length, false);
  if (root.isNotEmpty && stemLetters.isNotEmpty) {
    for (final (rootIndex, stemIndex) in _align(root, stemLetters)) {
      marked[stemIndex] = true;
      // Keep rootIndex referenced for clarity in debuggers.
      assert(rootIndex >= 0);
    }
  }
  final buffer = StringBuffer();
  for (final segment in segments) {
    if (segment.isAffix) {
      buffer.write('A' * segment.letters.length);
      continue;
    }
    final s = stems.indexOf(segment);
    for (var i = 0; i < stemLetters.length; i++) {
      if (owners[i] == s) {
        buffer.write(marked[i] ? 'R' : 'S');
      }
    }
  }
  final result = buffer.toString();
  if (result.length != segments.fold<int>(
    0,
    (total, segment) => total + segment.letters.length,
  )) {
    throw StateError('pattern length mismatch');
  }
  return result;
}

/// Weighted longest-common-subsequence between the root radicals and the stem
/// letters. Exact letter matches outrank weak/hamza matches; root radicals that
/// were elided or assimilated in the written word are skipped, so a following
/// radical still lines up (e.g. قُلْ, root ق-و-ل, marks both ق and ل).
List<(int, int)> _align(List<String> root, List<String> stem) {
  final rows = root.length;
  final cols = stem.length;
  final scores = List.generate(
    rows + 1,
    (_) => List<int>.filled(cols + 1, 0),
  );
  for (var i = 1; i <= rows; i++) {
    for (var j = 1; j <= cols; j++) {
      final a = root[i - 1];
      final b = stem[j - 1];
      final weight = a == b ? 2 : (_letterClass(a) == _letterClass(b) ? 1 : 0);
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
    final a = root[i - 1];
    final b = stem[j - 1];
    final weight = a == b ? 2 : (_letterClass(a) == _letterClass(b) ? 1 : 0);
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

/// Weak and hamza letters are interchangeable for surface alignment: the
/// corpus annotates a root's underlying letters, while the written word may
/// show a seat (ي/و/ا/ى) instead.
const _weak = 'اأإآٱءؤئوىي';

String _letterClass(String letter) => _weak.contains(letter) ? 'ا' : letter;

/// Decodes the base letters of a Buckwalter transliteration, dropping
/// diacritics and other marks.
List<String> _letters(String buckwalter) {
  final letters = <String>[];
  for (final rune in buckwalter.runes) {
    final letter = _buckwalter[rune];
    if (letter != null && _isBaseLetter(letter)) letters.add(letter);
  }
  return letters;
}

bool _isBaseLetter(String letter) {
  final code = letter.runes.first;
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

String _decode(String buckwalter, {required bool keepDiacritics}) {
  final buffer = StringBuffer();
  for (final rune in buckwalter.runes) {
    final decoded = _buckwalter[rune];
    if (decoded == null) continue;
    if (!keepDiacritics && !_isBaseLetter(decoded)) continue;
    if (decoded == '\u0640') continue; // tatweel / silent letter marker
    buffer.write(decoded);
  }
  return buffer.toString();
}

const Map<int, String> _buckwalter = {
  0x27: 'ء', // '
  0x7C: 'آ', // |
  0x3E: 'أ', // >
  0x26: 'ؤ', // &
  0x3C: 'إ', // <
  0x7B: 'ٱ', // {
  0x7D: 'ئ', // }
  0x41: 'ا', // A
  0x62: 'ب', // b
  0x70: 'ة', // p
  0x74: 'ت', // t
  0x76: 'ث', // v
  0x6A: 'ج', // j
  0x48: 'ح', // H
  0x78: 'خ', // x
  0x64: 'د', // d
  0x2A: 'ذ', // *
  0x72: 'ر', // r
  0x7A: 'ز', // z
  0x73: 'س', // s
  0x24: 'ش', // \$
  0x53: 'ص', // S
  0x44: 'ض', // D
  0x54: 'ط', // T
  0x5A: 'ظ', // Z
  0x45: 'ع', // E
  0x67: 'غ', // g
  0x5F: 'ـ', // _
  0x66: 'ف', // f
  0x71: 'ق', // q
  0x6B: 'ك', // k
  0x6C: 'ل', // l
  0x6D: 'م', // m
  0x6E: 'ن', // n
  0x68: 'ه', // h
  0x77: 'و', // w
  0x59: 'ى', // Y
  0x79: 'ي', // y
  0x46: 'ً', // F
  0x4E: 'ٌ', // N
  0x4B: 'ٍ', // K
  0x61: 'َ', // a
  0x75: 'ُ', // u
  0x69: 'ِ', // i
  0x7E: 'ّ', // ~
  0x6F: 'ْ', // o
  0x5E: 'ٓ', // ^
  0x23: 'ٔ', // #
  0x60: 'ٰ', // `
  0x3A: 'ۜ', // :
  0x40: '۟', // @
  0x22: '۠', // "
  0x5B: 'ۢ', // [
  0x3B: 'ۣ', // ;
  0x2C: 'ۥ', // ,
  0x2E: 'ۦ', // .
  0x21: 'ۨ', // !
  0x2D: '۪', // -
  0x2B: '۫', // +
  0x25: '۬', // %
  0x5D: 'ۭ', // ]
};
