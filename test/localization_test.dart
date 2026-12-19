import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/l10n/app_localizations.dart';
import 'package:waraq/l10n/locale_names.dart';

final _placeholder = RegExp(r'\{[A-Za-z0-9_]+\}');

Map<String, Object?> _arb(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;

Iterable<String> _keys(Map<String, Object?> arb) =>
    arb.keys.where((key) => !key.startsWith('@'));

void main() {
  test('every ARB has the same keys and placeholders as the template', () {
    final template = _arb('lib/l10n/app_en.arb');
    final templateKeys = _keys(template).toSet();
    final files = Directory('lib/l10n')
        .listSync()
        .whereType<File>()
        .map((file) => file.uri.pathSegments.last)
        .where((name) => name.startsWith('app_') && name.endsWith('.arb'))
        .toList();

    expect(files, contains('app_en.arb'));
    for (final name in files) {
      final locale = name.substring('app_'.length, name.length - '.arb'.length);
      final arb = _arb('lib/l10n/$name');
      expect(arb['@@locale'], locale, reason: name);
      expect(_keys(arb).toSet(), templateKeys, reason: '$name keys');
      for (final key in templateKeys) {
        final expected = _placeholder
            .allMatches('${template[key]}')
            .map((match) => match.group(0))
            .toList()
          ..sort();
        final actual = _placeholder
            .allMatches('${arb[key]}')
            .map((match) => match.group(0))
            .toList()
          ..sort();
        expect(actual, expected, reason: '$name $key placeholders');
      }
    }
  });

  test('every ARB is registered with a native name and supported locale', () {
    final supported = AppLocalizations.supportedLocales.map(localeTag).toSet();
    for (final tag in supported) {
      expect(kLocaleNativeNames, contains(tag), reason: tag);
    }
    for (final tag in kLocaleNativeNames.keys) {
      expect(supported, contains(tag), reason: tag);
    }
    expect(kExperimentalUiLocales.difference(supported), isEmpty);
    expect(kLocaleNativeNames.keys, contains('zh'));
    expect(kLocaleNativeNames['zh'], '中文');
  });

  test('experimental locales are hidden until the setting is on', () {
    expect(
      availableUiLocaleIds(includeExperimental: false),
      isNot(contains('zh')),
    );
    expect(
      availableUiLocaleIds(includeExperimental: true),
      contains('zh'),
    );
    expect(normalizeUiLanguage('zh', includeExperimental: false), 'en');
    expect(normalizeUiLanguage('zh', includeExperimental: true), 'zh');
    expect(normalizeUiLanguage('zh_Hant', includeExperimental: true), 'en');
    expect(localeTag(localeFromTag('zh')), 'zh');
  });
}
