import 'package:flutter/material.dart';

import '../content/tafsir_html.dart';

/// Renders tafsir HTML as selectable blocks with larger bold headings.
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
      crossAxisAlignment: CrossAxisAlignment.start,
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
    final fontSize = switch (block.kind) {
      TafsirBlockKind.heading1 => baseSize + 5,
      TafsirBlockKind.heading2 => baseSize + 3.5,
      TafsirBlockKind.heading3 => baseSize + 2,
      TafsirBlockKind.heading4 => baseSize + 0.5,
      _ => baseSize,
    };
    final baseStyle = TextStyle(
      fontSize: fontSize,
      height: heading ? 1.35 : 1.65,
      fontWeight: heading ? FontWeight.w700 : FontWeight.w400,
      fontStyle: block.kind == TafsirBlockKind.quote
          ? FontStyle.italic
          : FontStyle.normal,
      color: block.kind == TafsirBlockKind.quote ? muted : null,
    );
    final spans = <InlineSpan>[];
    if (block.kind == TafsirBlockKind.listItem) {
      spans.add(const TextSpan(text: '•  '));
    }
    for (final run in block.runs) {
      spans.add(
        TextSpan(
          text: run.text,
          style: TextStyle(
            fontWeight: heading || run.bold ? FontWeight.w700 : null,
            fontStyle: run.italic ? FontStyle.italic : null,
          ),
        ),
      );
    }
    final text = SelectableText.rich(
      TextSpan(style: baseStyle, children: spans),
      textAlign: TextAlign.start,
    );
    if (block.kind == TafsirBlockKind.quote ||
        block.kind == TafsirBlockKind.listItem) {
      return Padding(
        padding: const EdgeInsets.only(left: 8),
        child: text,
      );
    }
    return text;
  }
}
