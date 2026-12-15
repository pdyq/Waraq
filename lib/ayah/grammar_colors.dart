import 'package:flutter/material.dart';

import '../content/grammar.dart';

const _lightPalette = <GrammarClass, Color>{
  GrammarClass.noun: Color(0xFF8A6A16),
  GrammarClass.verb: Color(0xFF1E6D68),
  GrammarClass.particle: Color(0xFF6B57A8),
};

const _darkPalette = <GrammarClass, Color>{
  GrammarClass.noun: Color(0xFFE2B65E),
  GrammarClass.verb: Color(0xFF86D4CB),
  GrammarClass.particle: Color(0xFFC4B4F4),
};

/// The tint for a word based on its part of speech, or null when the word
/// should keep the default foreground colour.
Color? grammarColorOf(BuildContext context, String? pos) =>
    grammarClassColorOf(context, grammarClassOf(pos));

Color? grammarClassColorOf(BuildContext context, GrammarClass wordClass) {
  if (wordClass == GrammarClass.other) return null;
  final dark = Theme.of(context).brightness == Brightness.dark;
  return (dark ? _darkPalette : _lightPalette)[wordClass];
}

/// A distinct accent for root letters, so the root stands apart from the
/// part-of-speech colour.
Color grammarRootColorOf(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return dark ? const Color(0xFFEF9C8A) : const Color(0xFFA23B2A);
}

/// The tint for grammatical prefixes and suffixes attached to a word, e.g. the
/// ف and ه of فَيُعَذِّبُهُ. Deliberately different from the root accent.
Color grammarAffixColorOf(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return dark ? const Color(0xFFC4B4F4) : const Color(0xFF6B57A8);
}
