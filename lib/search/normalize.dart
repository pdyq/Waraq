final RegExp _ayahReferencePattern =
    RegExp(r'^\s*(\d{1,3})\s*[:：]\s*(\d{1,3})\s*$');

/// Parses an explicit surah:ayah reference such as `2:255`.
({int surah, int ayah})? parseAyahReference(String input) {
  final match = _ayahReferencePattern.firstMatch(input);
  if (match == null) return null;
  final surah = int.parse(match.group(1)!);
  final ayah = int.parse(match.group(2)!);
  if (surah < 1 || surah > 114 || ayah < 1) return null;
  return (surah: surah, ayah: ayah);
}

const String _diacritics =
    '\u0610\u0611\u0612\u0613\u0614\u0615\u0616\u0617\u0618\u0619\u061A'
    '\u064B\u064C\u064D\u064E\u064F\u0650\u0651\u0652\u0653\u0654\u0655'
    '\u0656\u0657\u0658\u0659\u065A\u065B\u065C\u065D\u065E\u065F'
    '\u0670\u06D6\u06D7\u06D8\u06D9\u06DA\u06DB\u06DC\u06DD\u06DE'
    '\u06DF\u06E0\u06E1\u06E2\u06E3\u06E4\u06E5\u06E6\u06E7\u06E8'
    '\u06E9\u06EA\u06EB\u06EC\u06ED';

const String _ayatMarks = '\u06DD\u06DE\u06E9';

final RegExp _diacriticPattern = RegExp('[$_diacritics]');
final RegExp _markPattern = RegExp('[$_ayatMarks]');
final RegExp _punctuationPattern = RegExp(r'[^\p{L}\p{N}\s]', unicode: true);
final RegExp _spacePattern = RegExp(r'\s+');

String normalizeArabic(String input) {
  var text = input;
  text = text.replaceAll(_diacriticPattern, '');
  text = text.replaceAll(_markPattern, '');
  text = text.replaceAll('\u0640', '');
  text = text.replaceAll(RegExp('[\u0623\u0625\u0622\u0671]'), '\u0627');
  text = text.replaceAll('\u0649', '\u064A');
  text = text.replaceAll('\u0626', '\u064A');
  text = text.replaceAll('\u0624', '\u0648');
  text = text.replaceAll('\u0629', '\u0647');
  text = text.replaceAll(_punctuationPattern, ' ');
  text = text.replaceAll(_spacePattern, ' ').trim();
  return text;
}

List<String> searchTokens(String input) {
  final normalized = normalizeArabic(input);
  if (normalized.isEmpty) return const [];
  return normalized
      .split(' ')
      .where((token) => token.isNotEmpty)
      .take(8)
      .toList(growable: false);
}

String ftsQuery(String input) {
  final tokens = searchTokens(input);
  if (tokens.isEmpty) return '';
  return tokens
      .map((token) => '"${token.replaceAll('"', '""')}"*')
      .join(' ');
}
