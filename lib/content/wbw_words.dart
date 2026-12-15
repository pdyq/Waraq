import 'models.dart';

final RegExp _ayahMarkerPattern = RegExp(
  r'^[\u0660-\u0669\u06F0-\u06F9\u06DD\u06DE\u06E9\s]+$',
);

/// Whether a word from the QF word list is really the ayah-number glyph rather
/// than a word of the verse.
bool isAyahMarkerWord(WordGloss word) {
  final arabic = (word.arabic ?? '').trim();
  return arabic.isNotEmpty && _ayahMarkerPattern.hasMatch(arabic);
}

/// The words that should become boxes in the word-by-word grid: the QF list
/// ends with the ayah number, which is not a word.
List<WordGloss> wordBoxes(List<WordGloss> words) => [
      for (final word in words)
        if (!isAyahMarkerWord(word)) word,
    ];

const Set<int> _waqfMarks = {
  0x06D6, // small high sad-lam-alef
  0x06D7, // small high three dots
  0x06D8, // small high meem isolated form
  0x06D9, // small high lam-alef
  0x06DA, // small high jeem
  0x06DB, // small high three dots (waqf)
  0x06DD, // end of ayah
  0x06DE, // start of rub el hizb
  0x06E9, // place of sajdah
};

/// Pause and recitation signs are page furniture, not part of a word. In the
/// isolated word boxes they read as stray glyphs, so drop them; spaces left
/// behind are collapsed.
String stripWaqfMarks(String text) {
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    if (!_waqfMarks.contains(rune)) {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}
