import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'quran_text.dart';

/// One colourable span of an ayah, in UTF-16 offsets into [TajweedAyah.text].
@immutable
class TajweedSpan {
  const TajweedSpan({
    required this.start,
    required this.end,
    required this.rule,
  });

  final int start;
  final int end;
  final String rule;

  @override
  String toString() => 'TajweedSpan($start..$end, $rule)';
}

@immutable
class TajweedAyah {
  const TajweedAyah({required this.text, required this.spans});

  final String text;
  final List<TajweedSpan> spans;
}

/// A tajweed rule resolved to inclusive QPC code-point offsets in one QVP word.
@immutable
class TajweedQpcSpan {
  const TajweedQpcSpan({
    required this.wordKey,
    required this.rule,
    required this.from,
    required this.to,
  });

  final String wordKey;
  final String rule;
  final int from;
  final int to;

  @override
  String toString() => 'TajweedQpcSpan($wordKey, $rule, $from..$to)';
}

/// Groups the QF tajweed rule classes into the handful of colours readers
/// recognise from printed tajweed mushafs.
String? tajweedRuleGroup(String rule) {
  if (rule.startsWith('madda')) return 'madda';
  if (rule.startsWith('idgham')) return 'idgham';
  if (rule.startsWith('ikhafa')) return 'ikhafa';
  if (rule.startsWith('laam')) return 'laam';
  return switch (rule) {
    'ghunnah' => 'ghunnah',
    'qalaqah' || 'qalqalah' => 'qalaqah',
    'iqlab' => 'iqlab',
    'ham_wasl' => 'ham_wasl',
    'slnt' || 'silent' => 'silent',
    _ => null,
  };
}

final RegExp _tagPattern = RegExp(r'<[^>]*>');
final RegExp _classPattern = RegExp(r'''class=["']?([A-Za-z0-9_-]+)''');
final RegExp _entityPattern = RegExp(r'&(amp|lt|gt|quot|#39|apos);');

String _decodeEntities(String value) {
  return value.replaceAllMapped(_entityPattern, (match) {
    return switch (match.group(1)) {
      'amp' => '&',
      'lt' => '<',
      'gt' => '>',
      'quot' => '"',
      '#39' || 'apos' => "'",
      _ => match.group(0)!,
    };
  });
}

/// Parses Quran.com / QF tajweed markup (`<tajweed class=...>`, `<rule
/// class=...>` and the trailing `<span class=end>` ayah number) into plain
/// text with coloured rule spans. The text is normalised to the KFGQPC font's
/// codepoints so the bundled Uthmanic Hafs font renders every mark correctly.
/// Returns null when there is no usable mark-up.
TajweedAyah? parseTajweedMarkup(String? markup) {
  if (markup == null || markup.trim().isEmpty) return null;
  final buffer = StringBuffer();
  final rawSpans = <(int, int, String)>[];
  final stack = <(String, int)>[];
  var skipEnd = 0;
  var cursor = 0;

  void append(String text) {
    if (skipEnd > 0 || text.isEmpty) return;
    buffer.write(_decodeEntities(text));
  }

  for (final match in _tagPattern.allMatches(markup)) {
    append(markup.substring(cursor, match.start));
    final tag = match.group(0)!;
    final closing = tag.startsWith('</');
    final className = _classPattern.firstMatch(tag)?.group(1);
    if (!closing) {
      if (className == 'end') {
        skipEnd++;
      } else if (className != null) {
        stack.add((className, buffer.length));
      }
    } else {
      if (skipEnd > 0 && tag.contains('span')) {
        skipEnd--;
      } else if (stack.isNotEmpty) {
        final (rule, start) = stack.removeLast();
        if (buffer.length > start) {
          rawSpans.add((start, buffer.length, rule));
        }
      }
    }
    cursor = match.end;
  }
  append(markup.substring(cursor));

  final raw = buffer.toString();
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final offset = raw.indexOf(trimmed);
  final end = offset + trimmed.length;
  // Normalisation is a 1:1 code-point substitution, so span offsets survive.
  final text = normalizeQuranText(trimmed);
  final spans = <TajweedSpan>[];
  for (final (start, spanEnd, rule) in rawSpans) {
    final from = start < offset ? offset : start;
    final to = spanEnd > end ? end : spanEnd;
    if (to > from) {
      spans.add(TajweedSpan(start: from - offset, end: to - offset, rule: rule));
    }
  }
  return TajweedAyah(text: text, spans: spans);
}

/// Resolves the rule spans of one QF word against the QVP page's QPC form for
/// the same word. QF mark-up text differs slightly from QPC (extra tatweel,
/// zero-width joiners, ى/ي and tanween variants), so the two strings are
/// aligned before mapping the spans.
List<TajweedQpcSpan> alignTajweedWord(
  String wordKey,
  String? markup,
  String qpc,
) {
  final parsed = parseTajweedMarkup(markup);
  if (parsed == null || parsed.spans.isEmpty || qpc.isEmpty) return const [];
  final map = _alignOffsets(parsed.text, qpc);
  if (map.isEmpty) return const [];
  final result = <TajweedQpcSpan>[];
  for (final span in parsed.spans) {
    int? from;
    int? to;
    for (var i = span.start; i < span.end && i < map.length; i++) {
      final mapped = map[i];
      if (mapped == null) continue;
      from = from == null ? mapped : math.min(from, mapped);
      to = to == null ? mapped : math.max(to, mapped);
    }
    if (from != null && to != null) {
      result.add(
        TajweedQpcSpan(wordKey: wordKey, rule: span.rule, from: from, to: to),
      );
    }
  }
  return result;
}

/// Aligns a page's worth of words. [qpcByWord] maps `surah:ayah:word` to the
/// word's QPC form from the page sidecar.
List<TajweedQpcSpan> alignTajweedPage({
  required Map<String, String> markupByWord,
  required Map<String, String> qpcByWord,
}) {
  final out = <TajweedQpcSpan>[];
  for (final entry in markupByWord.entries) {
    final qpc = qpcByWord[entry.key];
    if (qpc == null || qpc.isEmpty) continue;
    out.addAll(alignTajweedWord(entry.key, entry.value, qpc));
  }
  return out;
}

({bool base, String key})? _kindOf(int code) {
  if (_ignoredCodes.contains(code)) return null;
  final mark = _markAliases[code];
  if (mark != null) return (base: false, key: mark);
  if (_isMarkCode(code)) {
    return (base: false, key: 'm${code.toRadixString(16)}');
  }
  final base = _baseAliases[code] ?? code;
  return (base: true, key: 'b${base.toRadixString(16)}');
}

List<int?> _alignOffsets(String markup, String qpc) {
  final aIdx = <int>[];
  final aKind = <({bool base, String key})>[];
  for (var i = 0; i < markup.length; i++) {
    final kind = _kindOf(markup.codeUnitAt(i));
    if (kind != null) {
      aIdx.add(i);
      aKind.add(kind);
    }
  }
  final bIdx = <int>[];
  final bKind = <({bool base, String key})>[];
  for (var i = 0; i < qpc.length; i++) {
    final kind = _kindOf(qpc.codeUnitAt(i));
    if (kind != null) {
      bIdx.add(i);
      bKind.add(kind);
    }
  }
  final n = aKind.length;
  final m = bKind.length;
  if (n == 0 || m == 0) return const [];
  const neg = -1000000;
  final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, neg));
  final back = List.generate(
    n + 1,
    (_) => List<int>.filled(m + 1, 0), // 1 diag, 2 up, 3 left
  );
  dp[0][0] = 0;
  for (var i = 0; i <= n; i++) {
    for (var j = 0; j <= m; j++) {
      if (i == 0 && j == 0) continue;
      var best = neg;
      var dir = 0;
      if (i > 0 && j > 0) {
        final x = aKind[i - 1];
        final y = bKind[j - 1];
        if (x.key == y.key) {
          final score = dp[i - 1][j - 1] + (x.base ? 4 : 3);
          if (score > best) {
            best = score;
            dir = 1;
          }
        }
      }
      if (i > 0) {
        final score = dp[i - 1][j] - 2;
        if (score > best) {
          best = score;
          dir = 2;
        }
      }
      if (j > 0) {
        final score = dp[i][j - 1] - 2;
        if (score > best) {
          best = score;
          dir = 3;
        }
      }
      dp[i][j] = best;
      back[i][j] = dir;
    }
  }
  final map = List<int?>.filled(markup.length, null);
  var i = n;
  var j = m;
  while (i > 0 || j > 0) {
    final dir = back[i][j];
    if (dir == 1) {
      map[aIdx[i - 1]] = bIdx[j - 1];
      i--;
      j--;
    } else if (dir == 2) {
      i--;
    } else if (dir == 3) {
      j--;
    } else {
      break;
    }
  }
  return map;
}

const Set<int> _ignoredCodes = {0x0640, 0x200C, 0x200D, 0x06DE};

const Map<int, String> _markAliases = {
  0x0652: 'sukun',
  0x06E1: 'sukun',
  0x06DF: 'sifr',
  0x06E0: 'sifr',
  0x06EA: 'sifr',
  0x06EB: 'sifr',
  0x06EC: 'sifr',
  0x06E2: 'iqlab_meem',
  0x064B: 'fathatan',
  0x08F0: 'fathatan',
  0x064C: 'dammatan',
  0x08F1: 'dammatan',
  0x064D: 'kasratan',
  0x08F2: 'kasratan',
};

const Map<int, int> _baseAliases = {
  0x0649: 0x064A, // alef maksura -> ya
  0x0626: 0x064A, // ya with hamza -> ya
  0x0622: 0x0627,
  0x0623: 0x0627,
  0x0625: 0x0627,
  0x0671: 0x0627,
};

bool _isMarkCode(int code) {
  for (final (start, end) in _markRanges) {
    if (code >= start && code <= end) return true;
  }
  return false;
}

const List<(int, int)> _markRanges = [
  (0x0610, 0x061A),
  (0x064B, 0x065F),
  (0x0670, 0x0670),
  (0x06D6, 0x06DC),
  (0x06DF, 0x06E4),
  (0x06E7, 0x06E8),
  (0x06EA, 0x06ED),
  (0x08D3, 0x08FF),
];
