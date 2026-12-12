import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/data/settings.dart';

void main() {
  group('defaults', () {
    test('match the plan', () {
      const settings = WaraqSettings();
      expect(settings.translationEdition, 131);
      expect(settings.tafsirEditionFor('ar'), 91);
      expect(settings.tafsirEditionFor('en'), 169);
      expect(settings.reciter, 7);
      expect(settings.alwaysShowPageNumber, isFalse);
      expect(settings.theme, PaperTheme.paper);
    });

    test('unknown languages fall back to the english tafsir', () {
      const settings = WaraqSettings();
      expect(settings.tafsirEditionFor('ur'), 169);
    });
  });

  group('json', () {
    test('round trips every field', () {
      const original = WaraqSettings(
        alwaysShowPageNumber: true,
        theme: PaperTheme.night,
        translationEdition: 20,
        tafsirEditionByLanguage: {'ar': 91, 'en': 168, 'ur': 160},
        wordByWordEdition: 60,
        reciter: 5,
        showGrammarPlaceholder: true,
        uiLanguage: 'ar',
      );
      final decoded = WaraqSettings.decode(original.encode());
      expect(decoded.alwaysShowPageNumber, isTrue);
      expect(decoded.theme, PaperTheme.night);
      expect(decoded.translationEdition, 20);
      expect(decoded.tafsirEditionByLanguage['ur'], 160);
      expect(decoded.reciter, 5);
      expect(decoded.showGrammarPlaceholder, isTrue);
      expect(decoded.uiLanguage, 'ar');
    });

    test('bad input falls back to defaults', () {
      expect(WaraqSettings.decode('not json').translationEdition, 131);
      expect(
        WaraqSettings.decode('{"theme":"nonsense"}').theme,
        PaperTheme.paper,
      );
    });
  });

  test('copyWith only replaces given fields', () {
    const original = WaraqSettings();
    final updated = original.copyWith(reciter: 2, uiLanguage: 'ar');
    expect(updated.reciter, 2);
    expect(updated.uiLanguage, 'ar');
    expect(updated.translationEdition, original.translationEdition);
    expect(updated.tafsirEditionByLanguage, original.tafsirEditionByLanguage);
  });
}
