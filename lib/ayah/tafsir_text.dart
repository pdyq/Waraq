import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../content/tafsir_html.dart';

final RegExp _arabicChunk = RegExp(
  r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF«»]+'
  r'(?:[ \t]+[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF«»]+)*',
);

/// Renders tafsir HTML as selectable blocks with larger bold headings.
/// Arabic blocks use Amiri and right alignment; inline Arabic inside other
/// languages is rendered in Amiri without changing the paragraph direction.
class TafsirText extends StatelessWidget {
  const TafsirText({
    super.key,
    required this.html,
    this.baseSize = 15.5,
  });

  final String html;
  final double baseSize;

  @override
  Widget build(BuildContext context) {
    final blocks = parseTafsirHtml(html);
    if (blocks.isEmpty) return const SizedBox.shrink();
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < blocks.length; i++)
          Padding(
            padding: EdgeInsets.only(
              top: i > 0 && _isHeading(blocks[i].kind) ? 8 : 0,
              bottom: _isHeading(blocks[i].kind) ? 6 : 10,
            ),
            child: _blockWidget(blocks[i], muted),
          ),
      ],
    );
  }

  bool _isHeading(TafsirBlockKind kind) =>
      kind == TafsirBlockKind.heading1 ||
      kind == TafsirBlockKind.heading2 ||
      kind == TafsirBlockKind.heading3 ||
      kind == TafsirBlockKind.heading4;

  Widget _blockWidget(TafsirBlock block, Color muted) {
    final heading = _isHeading(block.kind);
    final arabicBlock = isArabicDominant(block.text);
    var fontSize = switch (block.kind) {
      TafsirBlockKind.heading1 => baseSize + 5,
      TafsirBlockKind.heading2 => baseSize + 3.5,
      TafsirBlockKind.heading3 => baseSize + 2,
      TafsirBlockKind.heading4 => baseSize + 0.5,
      _ => baseSize,
    };
    if (arabicBlock) fontSize += 1.5;
    final baseStyle = TextStyle(
      fontSize: fontSize,
      height: arabicBlock ? 1.85 : (heading ? 1.35 : 1.65),
      fontFamily: arabicBlock ? kArabicFontFamily : null,
      fontWeight: heading ? FontWeight.w700 : FontWeight.w400,
      fontStyle: block.kind == TafsirBlockKind.quote
          ? FontStyle.italic
          : FontStyle.normal,
      color: block.kind == TafsirBlockKind.quote ? muted : null,
    );
    final spans = <InlineSpan>[];
    if (block.kind == TafsirBlockKind.listItem) {
      spans.add(TextSpan(text: '•  ', style: baseStyle));
    }
    for (final run in block.runs) {
      final style = TextStyle(
        fontWeight: heading || run.bold ? FontWeight.w700 : null,
        fontStyle: run.italic ? FontStyle.italic : null,
      );
      if (arabicBlock) {
        spans.add(TextSpan(text: run.text, style: style));
        continue;
      }
      var cursor = 0;
      for (final match in _arabicChunk.allMatches(run.text)) {
        if (match.start > cursor) {
          spans.add(
            TextSpan(text: run.text.substring(cursor, match.start), style: style),
          );
        }
        spans.add(
          TextSpan(
            text: match.group(0),
            style: style.copyWith(fontFamily: kArabicFontFamily),
          ),
        );
        cursor = match.end;
      }
      if (cursor < run.text.length) {
        spans.add(TextSpan(text: run.text.substring(cursor), style: style));
      }
    }
    final text = SelectableText.rich(
      TextSpan(style: baseStyle, children: spans),
      textDirection: arabicBlock ? TextDirection.rtl : TextDirection.ltr,
      textAlign: arabicBlock ? TextAlign.right : TextAlign.start,
    );
    if (block.kind == TafsirBlockKind.quote ||
        block.kind == TafsirBlockKind.listItem) {
      return Padding(
        padding: EdgeInsets.only(
          left: arabicBlock ? 0 : 8,
          right: arabicBlock ? 8 : 0,
        ),
        child: text,
      );
    }
    return text;
  }
}
