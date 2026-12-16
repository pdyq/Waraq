import 'package:flutter/foundation.dart';

enum TafsirBlockKind { paragraph, heading1, heading2, heading3, heading4, listItem, quote }

@immutable
class TafsirRun {
  const TafsirRun(this.text, {this.bold = false, this.italic = false});

  final String text;
  final bool bold;
  final bool italic;
}

@immutable
class TafsirBlock {
  const TafsirBlock({required this.kind, required this.runs});

  final TafsirBlockKind kind;
  final List<TafsirRun> runs;

  String get text => runs.map((run) => run.text).join();
}

/// Parses the small HTML subset Quran Foundation tafsir editions use into
/// blocks, preserving headings (h1-h6), paragraphs, list items, quotes and
/// inline bold/italic emphasis.
List<TafsirBlock> parseTafsirHtml(String html) {
  final blocks = <TafsirBlock>[];
  final runs = <TafsirRun>[];
  var bold = 0;
  var italic = 0;
  var kind = TafsirBlockKind.paragraph;
  var skipping = 0;

  void appendText(String raw) {
    if (skipping > 0 || raw.isEmpty) return;
    final text = _decodeEntities(raw);
    if (text.isEmpty) return;
    runs.add(TafsirRun(text, bold: bold > 0, italic: italic > 0));
  }

  void flush() {
    final normalized = _normalizeRuns(runs);
    runs.clear();
    if (normalized.isEmpty) return;
    blocks.add(TafsirBlock(kind: kind, runs: normalized));
  }

  final tagPattern = RegExp(r'<[^>]*>');
  var cursor = 0;
  for (final match in tagPattern.allMatches(html)) {
    appendText(html.substring(cursor, match.start));
    final tag = match.group(0)!;
    final lower = tag.toLowerCase();
    if (lower.startsWith('<!--') || lower.startsWith('<!')) {
      cursor = match.end;
      continue;
    }
    final closing = lower.startsWith('</');
    final name = RegExp(r'^</?\s*([a-z0-9]+)')
        .firstMatch(lower)
        ?.group(1) ??
        '';
    if (!closing) {
      if (name == 'script' || name == 'style') {
        skipping++;
      } else if (name == 'br') {
        appendText('\n');
      } else if (name == 'p' || name == 'div') {
        flush();
        kind = TafsirBlockKind.paragraph;
      } else if (name == 'li') {
        flush();
        kind = TafsirBlockKind.listItem;
      } else if (name == 'blockquote') {
        flush();
        kind = TafsirBlockKind.quote;
      } else if (RegExp(r'^h[1-6]$').hasMatch(name)) {
        flush();
        kind = switch (name) {
          'h1' => TafsirBlockKind.heading1,
          'h2' => TafsirBlockKind.heading2,
          'h3' => TafsirBlockKind.heading3,
          _ => TafsirBlockKind.heading4,
        };
      } else if (name == 'b' || name == 'strong') {
        bold++;
      } else if (name == 'i' || name == 'em') {
        italic++;
      }
    } else {
      if (name == 'script' || name == 'style') {
        if (skipping > 0) skipping--;
      } else if (name == 'b' || name == 'strong') {
        if (bold > 0) bold--;
      } else if (name == 'i' || name == 'em') {
        if (italic > 0) italic--;
      } else if (name == 'p' ||
          name == 'div' ||
          name == 'li' ||
          name == 'blockquote' ||
          RegExp(r'^h[1-6]$').hasMatch(name)) {
        flush();
        kind = TafsirBlockKind.paragraph;
      }
    }
    cursor = match.end;
  }
  appendText(html.substring(cursor));
  flush();
  return blocks;
}

List<TafsirRun> _normalizeRuns(List<TafsirRun> input) {
  final out = <TafsirRun>[];
  for (final run in input) {
    var text = run.text
        .replaceAll('\u00a0', ' ')
        .replaceAll(RegExp(r'[ \t\r]+'), ' ');
    // Collapse multiple spaces but keep newline breaks from <br>.
    text = text.replaceAll(RegExp(r' {2,}'), ' ');
    if (text.isEmpty) continue;
    if (out.isNotEmpty &&
        out.last.bold == run.bold &&
        out.last.italic == run.italic) {
      final last = out.removeLast();
      out.add(TafsirRun(last.text + text, bold: run.bold, italic: run.italic));
    } else {
      out.add(TafsirRun(text, bold: run.bold, italic: run.italic));
    }
  }
  // Collapse a space that straddles two styled runs.
  var previousEndedWithSpace = false;
  for (var i = 0; i < out.length; i++) {
    var text = out[i].text;
    if (previousEndedWithSpace) {
      text = text.replaceFirst(RegExp(r'^ +'), '');
    }
    if (text.isEmpty) {
      out.removeAt(i);
      i--;
      continue;
    }
    out[i] = TafsirRun(text, bold: out[i].bold, italic: out[i].italic);
    previousEndedWithSpace = text.endsWith(' ');
  }
  while (out.isNotEmpty && out.first.text.trim().isEmpty) {
    out.removeAt(0);
  }
  while (out.isNotEmpty && out.last.text.trim().isEmpty) {
    out.removeLast();
  }
  if (out.isEmpty) return const [];
  final first = out.first;
  out[0] = TafsirRun(
    first.text.replaceFirst(RegExp(r'^\s+'), ''),
    bold: first.bold,
    italic: first.italic,
  );
  final last = out.last;
  out[out.length - 1] = TafsirRun(
    last.text.replaceFirst(RegExp(r'\s+$'), ''),
    bold: last.bold,
    italic: last.italic,
  );
  return out.where((run) => run.text.isNotEmpty).toList(growable: false);
}

String _decodeEntities(String input) {
  return input
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
        final code = int.tryParse(m.group(1) ?? '');
        return code == null ? m.group(0)! : String.fromCharCode(code);
      })
      .replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
        final code = int.tryParse(m.group(1) ?? '', radix: 16);
        return code == null ? m.group(0)! : String.fromCharCode(code);
      });
}


final RegExp _arabicLetter = RegExp(r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]');
final RegExp _latinLetter = RegExp(r'[A-Za-z]');

/// True when a block reads as Arabic (used to pick Amiri and RTL alignment).
bool isArabicDominant(String text) {
  final arabic = _arabicLetter.allMatches(text).length;
  if (arabic == 0) return false;
  final latin = _latinLetter.allMatches(text).length;
  return arabic >= latin;
}
