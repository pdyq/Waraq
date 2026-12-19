import 'dart:ui' show Locale;

import 'app_localizations.dart';

/// Native display names for UI locales, in picker order. Add one entry when
/// adding a locale; keys are BCP 47 tags such as `en`, `ar`, `zh-Hant`.
const Map<String, String> kLocaleNativeNames = {
  'en': 'English',
  'ar': 'العربية',
  'zh-Hant': '中文',
};

/// Locales whose interface translation has not yet been reviewed by a fluent
/// speaker. They are only offered when Experimental UI Translation is on; the
/// setting and its switches stay hidden while this set is empty.
const Set<String> kExperimentalUiLocales = <String>{};

const String kDefaultUiLanguage = 'en';

/// Canonical BCP 47 form of a locale tag: lowercase language, Titlecase
/// script, UPPERCASE region, joined with hyphens. Accepts underscores too.
String _canonicalLocaleTag(String tag) {
  final parts = tag
      .replaceAll('_', '-')
      .split('-')
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '';
  final out = StringBuffer(parts.first.toLowerCase());
  for (final part in parts.skip(1)) {
    if (part.length == 4) {
      out
        ..write('-')
        ..write(part[0].toUpperCase())
        ..write(part.substring(1).toLowerCase());
    } else if (part.length == 2) {
      out
        ..write('-')
        ..write(part.toUpperCase());
    } else {
      out
        ..write('-')
        ..write(part.toLowerCase());
    }
  }
  return out.toString();
}

/// BCP 47 tag used in settings and [kLocaleNativeNames], e.g. `en`, `ar`,
/// `zh-Hant`.
String localeTag(Locale locale) {
  final parts = <String>[
    locale.languageCode,
    if ((locale.scriptCode ?? '').isNotEmpty) locale.scriptCode!,
    if ((locale.countryCode ?? '').isNotEmpty) locale.countryCode!,
  ];
  return _canonicalLocaleTag(parts.join('-'));
}

Locale localeFromTag(String tag) {
  final parts = _canonicalLocaleTag(tag).split('-');
  if (parts.length == 1) return Locale(parts[0]);
  bool isScript(String part) => part.length == 4;
  String? script;
  String? country;
  for (final part in parts.skip(1)) {
    if (isScript(part)) {
      script = part;
    } else {
      country = part;
    }
  }
  return Locale.fromSubtags(
    languageCode: parts[0],
    scriptCode: script,
    countryCode: country,
  );
}

bool isExperimentalUiLanguage(String tag, {required bool enabled}) =>
    kExperimentalUiLocales.contains(_canonicalLocaleTag(tag)) && !enabled;

/// Falls back to English for unknown locales and for experimental locales
/// while the Experimental UI Translation setting is off. A bare language tag
/// such as `zh` resolves to its only registered script locale (`zh-Hant`).
String normalizeUiLanguage(
  String tag, {
  required bool includeExperimental,
}) {
  var canonical = _canonicalLocaleTag(tag);
  if (!kLocaleNativeNames.containsKey(canonical)) {
    final matches = kLocaleNativeNames.keys
        .where((key) => key.startsWith('$canonical-'))
        .toList();
    if (matches.length != 1) return kDefaultUiLanguage;
    canonical = matches.single;
  }
  final supported =
      AppLocalizations.supportedLocales.map(localeTag).toSet();
  if (!supported.contains(canonical)) return kDefaultUiLanguage;
  if (isExperimentalUiLanguage(canonical, enabled: includeExperimental)) {
    return kDefaultUiLanguage;
  }
  return canonical;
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
