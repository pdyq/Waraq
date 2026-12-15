/// The bundled KFGQPC Hafs font is built for a specific Quranic text standard,
/// not for ordinary Unicode Arabic. Rendering the Uthmani source text as-is
/// gives wrong marks: an MSA sukoon circle instead of the Quranic head-of-kha,
/// placeholder/rounded-zero glyphs for the small zeros, a low meem that lands
/// inside the word, and no glyphs at all for the "open" tanween marks.
///
/// This maps the source text onto the codepoints the font expects, following
/// the font's published convention:
///
///   U+0652 -> U+06E1   sukoon -> Quranic sukoon
///   U+06DF -> U+06E0   sifr round -> hollow zero
///   U+06EA -> U+06E0   imalah -> hollow zero
///   U+06EB -> U+06E0   ishmam -> hollow zero
///   U+06EC -> U+06E0   tashil -> hollow zero
///   U+06ED -> U+06E2   low meem -> iqlab meem
///   U+0672 -> U+0670   wavy-hamza alef used as dagger alif -> dagger alif
///   U+08F0 -> U+064B   open fathatan -> fathatan
///   U+08F1 -> U+064C   open dammatan -> dammatan
///   U+08F2 -> U+064D   open kasratan -> kasratan
///
/// U+064D kasratan is already correct and is left alone.
String normalizeQuranText(String text) {
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    buffer.writeCharCode(_replacements[rune] ?? rune);
  }
  return buffer.toString();
}

const Map<int, int> _replacements = {
  0x0652: 0x06E1,
  0x06DF: 0x06E0,
  0x06EA: 0x06E0,
  0x06EB: 0x06E0,
  0x06EC: 0x06E0,
  0x06ED: 0x06E2,
  0x0672: 0x0670,
  0x08F0: 0x064B,
  0x08F1: 0x064C,
  0x08F2: 0x064D,
};
