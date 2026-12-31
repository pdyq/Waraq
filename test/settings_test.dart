import 'package:flutter_test/flutter_test.dart';
import 'package:waraq/data/settings.dart';

void main() {
  group('defaults', () {
    test('match the plan', () {
      const settings = WaraqSettings();
      expect(settings.translationEdition, 20);
      expect(settings.tafsirEditionFor('ar'), 91);
      expect(settings.tafsirEditionFor('en'), 169);
      expect(settings.reciter, 7);
      expect(settings.wordByWordEdition, 59);
      expect(settings.wordsLanguage, 'en');
      expect(settings.showTransliteration, isTrue);
      expect(settings.alwaysShowPageNumber, isFalse);
      expect(settings.theme, PaperTheme.paper);
      expect(settings.appIcon, AppIconChoice.sunset);
      expect(settings.gestureHintsSeen, isFalse);
      expect(settings.tajweedColors, isTrue);
      expect(settings.tajweedMushaf, isTrue);
      expect(settings.tajweedAyahView, isTrue);
      expect(settings.allowStretching, isTrue);
      expect(settings.autoSyncInterval, AutoSyncInterval.week);
      expect(settings.fancyPageTurn, isFalse);
      expect(settings.numeralStyle, NumeralStyle.western);
      expect(settings.experimentalUiTranslation, isFalse);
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
        appIcon: AppIconChoice.midnight,
        translationEdition: 20,
        tafsirEditionByLanguage: {'ar': 91, 'en': 168, 'ur': 160},
        wordByWordEdition: 60,
        showTransliteration: false,
        reciter: 5,
        showGrammarPlaceholder: true,
        uiLanguage: 'ar',
        numeralStyle: NumeralStyle.eastern,
        gestureHintsSeen: true,
        tajweedColors: true,
        tajweedMushaf: false,
        tajweedAyahView: false,
        allowStretching: false,
        autoSyncInterval: AutoSyncInterval.month,
        keepScreenOn: true,
        fancyPageTurn: true,
        experimentalUiTranslation: true,
        secondTranslationEdition: 85,
        playbackSpeed: 1.25,
        highlightColor: 'red',
      );
      final decoded = WaraqSettings.decode(original.encode());
      expect(decoded.alwaysShowPageNumber, isTrue);
      expect(decoded.theme, PaperTheme.night);
      expect(decoded.appIcon, AppIconChoice.midnight);
      expect(decoded.translationEdition, 20);
      expect(decoded.tafsirEditionByLanguage['ur'], 160);
      expect(decoded.showTransliteration, isFalse);
      expect(decoded.reciter, 5);
      expect(decoded.showGrammarPlaceholder, isTrue);
      expect(decoded.uiLanguage, 'ar');
      expect(decoded.numeralStyle, NumeralStyle.eastern);
      expect(decoded.gestureHintsSeen, isTrue);
      expect(decoded.tajweedColors, isTrue);
      expect(decoded.tajweedMushaf, isFalse);
      expect(decoded.tajweedAyahView, isFalse);
      expect(decoded.allowStretching, isFalse);
      expect(decoded.autoSyncInterval, AutoSyncInterval.month);
      expect(decoded.keepScreenOn, isTrue);
      expect(decoded.fancyPageTurn, isTrue);
      expect(decoded.experimentalUiTranslation, isTrue);
      expect(decoded.secondTranslationEdition, 85);
      expect(decoded.playbackSpeed, 1.25);
      expect(decoded.highlightColor, 'red');
      expect(original.withSecondTranslationEdition(null).secondTranslationEdition, isNull);
    });

    test('round trips the evening theme', () {
      const original = WaraqSettings(theme: PaperTheme.evening);
      expect(WaraqSettings.decode(original.encode()).theme, PaperTheme.evening);
    });

    test('bad input falls back to defaults', () {
      expect(WaraqSettings.decode('not json').translationEdition, 20);
      expect(
        WaraqSettings.decode('{"theme":"nonsense"}').theme,
        PaperTheme.paper,
      );
      expect(
        WaraqSettings.decode('{"appIcon":"nonsense"}').appIcon,
        AppIconChoice.sunset,
      );
    });

    test('retired translation 131 migrates to 20', () {
      expect(
        WaraqSettings.decode('{"translationEdition":131}').translationEdition,
        20,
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

  test('master tajweed switch follows the two view switches', () {
    const base = WaraqSettings();
    final mushafOff = base.withTajweedMushaf(false);
    expect(mushafOff.tajweedColors, isTrue);
    expect(mushafOff.tajweedAyahView, isTrue);
    final bothOff = mushafOff.withTajweedAyahView(false);
    expect(bothOff.tajweedColors, isFalse);
    final backOn = bothOff.withTajweedColors(true);
    expect(backOn.tajweedColors, isTrue);
    expect(backOn.tajweedMushaf, isTrue);
    expect(backOn.tajweedAyahView, isTrue);
    final ayahOn = bothOff.withTajweedAyahView(true);
    expect(ayahOn.tajweedColors, isTrue);
    expect(ayahOn.tajweedMushaf, isFalse);
  });
}
