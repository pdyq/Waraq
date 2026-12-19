import 'package:flutter/widgets.dart';

import '../core/quran_meta.dart';
import '../l10n/app_localizations.dart';
import 'numerals.dart';

bool isArabicUi(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar';

String surahDisplayName(BuildContext context, int surah) {
  final meta = surahMeta(surah);
  return isArabicUi(context) ? meta.arabic : meta.latin;
}

/// "Surah Al-Fatihah · 1:1" in either UI language. The name and reference are
/// isolated so the separator stays put in right-to-left layouts.
String surahAyahMessage(BuildContext context, int chapter, int ayah) {
  final l10n = AppLocalizations.of(context);
  final ref = localizeNumerals(context, '$chapter:$ayah');
  return l10n.surahAyahMessage(
    '\u2068${surahDisplayName(context, chapter)}\u2069',
    '\u2068$ref\u2069',
  );
}

/// "Al-Fatihah · 1:1" without the "Surah" word.
String surahAyahLabel(BuildContext context, int chapter, int ayah) {
  final l10n = AppLocalizations.of(context);
  final name = surahDisplayName(context, chapter);
  final ref = localizeNumerals(context, '$chapter:$ayah');
  return l10n.surahAyahLabel('\u2068$name\u2069', '\u2068$ref\u2069');
}
