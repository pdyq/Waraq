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
      final keys = _keys(arb).toSet();
      if (keys.isEmpty && locale.contains('_')) {
        // A script/region ARB may be only a registration stub; its generated
        // class inherits the full base-language ARB.
        final base = locale.split('_').first;
        expect(
          File('lib/l10n/app_$base.arb').existsSync(),
          isTrue,
          reason: '$name needs app_$base.arb as fallback',
        );
        continue;
      }
      expect(keys, templateKeys, reason: '$name keys');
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

  test('every offered locale has a native name and a supported ARB', () {
    final supported = AppLocalizations.supportedLocales.map(localeTag).toSet();
    for (final tag in kLocaleNativeNames.keys) {
      expect(supported, contains(tag), reason: tag);
    }
    // A bare language base such as `zh` may exist for Flutter's fallback even
    // when only a script locale like `zh-Hant` is offered.
    for (final tag in supported) {
      if (kLocaleNativeNames.containsKey(tag)) continue;
      final backing =
          kLocaleNativeNames.keys.where((key) => key.startsWith('$tag-'));
      expect(backing, isNotEmpty, reason: 'unregistered supported locale $tag');
    }
    expect(kExperimentalUiLocales.difference(supported), isEmpty);
    expect(kLocaleNativeNames.keys.toList(), ['en', 'ar', 'zh-Hant']);
    expect(kLocaleNativeNames['zh-Hant'], '中文');
  });

  test('zh-Hant is a regular locale and tags canonicalize to BCP 47', () {
    expect(kExperimentalUiLocales, isNot(contains('zh-Hant')));
    expect(
      availableUiLocaleIds(includeExperimental: false),
      ['en', 'ar', 'zh-Hant'],
    );
    expect(
      availableUiLocaleIds(includeExperimental: true),
      ['en', 'ar', 'zh-Hant'],
    );
    for (final tag in ['zh-Hant', 'zh-hant', 'zh_Hant', 'zh']) {
      expect(
        normalizeUiLanguage(tag, includeExperimental: false),
        'zh-Hant',
        reason: tag,
      );
    }
    expect(normalizeUiLanguage('en', includeExperimental: false), 'en');
    expect(normalizeUiLanguage('fr', includeExperimental: false), 'en');
    expect(localeTag(localeFromTag('zh-Hant')), 'zh-Hant');
    expect(localeTag(localeFromTag('zh_hant')), 'zh-Hant');
  });
}
