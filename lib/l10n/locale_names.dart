import 'dart:ui' show Locale;

import 'app_localizations.dart';

/// Native display names for UI locales. Add one entry when adding a new
/// `lib/l10n/app_<code>.arb` file; the language picker is generated from
/// `AppLocalizations.supportedLocales`.
const Map<String, String> kLocaleNativeNames = {
  'en': 'English',
  'ar': 'العربية',
  'zh': '中文',
};

/// Locales whose interface translation has not yet been reviewed by a fluent
/// speaker. They are only offered when Experimental UI Translation is on.
const Set<String> kExperimentalUiLocales = {'zh'};

const String kDefaultUiLanguage = 'en';

/// Locale tag used in settings and [kLocaleNativeNames], e.g. `en`, `ar`,
/// `zh_Hant`.
String localeTag(Locale locale) {
  final script = locale.scriptCode;
  if (script == null || script.isEmpty) return locale.languageCode;
  final country = locale.countryCode;
  return country == null || country.isEmpty
      ? '${locale.languageCode}_$script'
      : '${locale.languageCode}_${script}_$country';
}

Locale localeFromTag(String tag) {
  final parts = tag.replaceAll('-', '_').split('_');
  if (parts.length == 1) return Locale(parts[0]);
  if (parts.length == 2) {
    return parts[1].length == 4
        ? Locale.fromSubtags(languageCode: parts[0], scriptCode: parts[1])
        : Locale.fromSubtags(languageCode: parts[0], countryCode: parts[1]);
  }
  return Locale.fromSubtags(
    languageCode: parts[0],
    scriptCode: parts[1],
    countryCode: parts[2],
  );
}

bool isExperimentalUiLanguage(String tag, {required bool enabled}) =>
    kExperimentalUiLocales.contains(tag) && !enabled;

/// Falls back to English for unknown locales and for experimental locales
/// while the Experimental UI Translation setting is off.
String normalizeUiLanguage(
  String tag, {
  required bool includeExperimental,
}) {
  final normalized = tag.replaceAll('-', '_');
  final supported =
      AppLocalizations.supportedLocales.map(localeTag).toSet();
  if (!supported.contains(normalized)) return kDefaultUiLanguage;
  if (isExperimentalUiLanguage(
    normalized,
    enabled: includeExperimental,
  )) {
    return kDefaultUiLanguage;
  }
  return normalized;
}

/// Locale tags offered in the language pickers, in [kLocaleNativeNames] order.
List<String> availableUiLocaleIds({required bool includeExperimental}) {
  final supported =
      AppLocalizations.supportedLocales.map(localeTag).toSet();
  return [
    for (final tag in kLocaleNativeNames.keys)
      if (supported.contains(tag) &&
          !isExperimentalUiLanguage(tag, enabled: includeExperimental))
        tag,
  ];
}

String nativeLanguageName(String tag) =>
    kLocaleNativeNames[tag] ?? tag.toUpperCase();
