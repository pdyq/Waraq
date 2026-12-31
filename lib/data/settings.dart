import 'dart:convert';

import 'package:flutter/foundation.dart';

enum PaperTheme { paper, sepia, evening, night }

enum AutoSyncInterval { day, week, month, never }

enum NumeralStyle { western, eastern }

enum AppIconChoice { sunset, daylight, evening, midnight }

extension AutoSyncIntervalX on AutoSyncInterval {
  /// How old the last sync must be before automatic sync runs.
  Duration? get maxAge => switch (this) {
        AutoSyncInterval.day => const Duration(days: 1),
        AutoSyncInterval.week => const Duration(days: 7),
        AutoSyncInterval.month => const Duration(days: 30),
        AutoSyncInterval.never => null,
      };
}

@immutable
class WaraqSettings {
  const WaraqSettings({
    this.alwaysShowPageNumber = false,
    this.theme = PaperTheme.paper,
    this.appIcon = AppIconChoice.sunset,
    this.translationEdition = 20,
    this.tafsirEditionByLanguage = const {'ar': 91, 'en': 169},
    this.wordByWordEdition = 59,
    this.wordsLanguage = 'en',
    this.showTransliteration = true,
    this.reciter = 7,
    this.showGrammarPlaceholder = false,
    this.uiLanguage = 'en',
    this.numeralStyle = NumeralStyle.western,
    this.gestureHintsSeen = false,
    this.tajweedColors = true,
    this.tajweedMushaf = true,
    this.tajweedAyahView = true,
    this.allowStretching = true,
    this.autoSyncInterval = AutoSyncInterval.week,
    this.keepScreenOn = false,
    this.fancyPageTurn = false,
    this.experimentalUiTranslation = false,
    this.secondTranslationEdition,
    this.playbackSpeed = 1.0,
    this.highlightColor = 'yellow',
  });

  final bool alwaysShowPageNumber;
  final PaperTheme theme;
  final AppIconChoice appIcon;
  final int translationEdition;
  final Map<String, int> tafsirEditionByLanguage;
  final int wordByWordEdition;
  final String wordsLanguage;
  final bool showTransliteration;
  final int reciter;
  final bool showGrammarPlaceholder;
  final String uiLanguage;
  final NumeralStyle numeralStyle;
  final bool gestureHintsSeen;
  final bool tajweedColors;
  final bool tajweedMushaf;
  final bool tajweedAyahView;
  final bool allowStretching;
  final AutoSyncInterval autoSyncInterval;
  final bool keepScreenOn;

  /// Page-curl turn with a real book spread on tablets. Off by default.
  final bool fancyPageTurn;

  /// Show AI-translated interface languages that have not been reviewed.
  final bool experimentalUiTranslation;

  /// Optional second translation shown under the primary one in the ayah sheet.
  final int? secondTranslationEdition;
  final double playbackSpeed;
  final String highlightColor;

  int tafsirEditionFor(String language) {
    return tafsirEditionByLanguage[language] ??
        tafsirEditionByLanguage['en'] ??
        169;
  }

  WaraqSettings copyWith({
    bool? alwaysShowPageNumber,
    PaperTheme? theme,
    AppIconChoice? appIcon,
    int? translationEdition,
    Map<String, int>? tafsirEditionByLanguage,
    int? wordByWordEdition,
    String? wordsLanguage,
    bool? showTransliteration,
    int? reciter,
    bool? showGrammarPlaceholder,
    String? uiLanguage,
    NumeralStyle? numeralStyle,
    bool? gestureHintsSeen,
    bool? tajweedColors,
    bool? tajweedMushaf,
    bool? tajweedAyahView,
    bool? allowStretching,
    AutoSyncInterval? autoSyncInterval,
    int? secondTranslationEdition,
    bool? keepScreenOn,
    bool? fancyPageTurn,
    bool? experimentalUiTranslation,
    double? playbackSpeed,
    String? highlightColor,
  }) {
    return WaraqSettings(
      alwaysShowPageNumber: alwaysShowPageNumber ?? this.alwaysShowPageNumber,
      theme: theme ?? this.theme,
      appIcon: appIcon ?? this.appIcon,
      translationEdition: translationEdition ?? this.translationEdition,
      tafsirEditionByLanguage:
          tafsirEditionByLanguage ?? this.tafsirEditionByLanguage,
      wordByWordEdition: wordByWordEdition ?? this.wordByWordEdition,
      wordsLanguage: wordsLanguage ?? this.wordsLanguage,
      showTransliteration: showTransliteration ?? this.showTransliteration,
      reciter: reciter ?? this.reciter,
      showGrammarPlaceholder:
          showGrammarPlaceholder ?? this.showGrammarPlaceholder,
      uiLanguage: uiLanguage ?? this.uiLanguage,
      numeralStyle: numeralStyle ?? this.numeralStyle,
      gestureHintsSeen: gestureHintsSeen ?? this.gestureHintsSeen,
      tajweedColors: tajweedColors ?? this.tajweedColors,
      tajweedMushaf: tajweedMushaf ?? this.tajweedMushaf,
      tajweedAyahView: tajweedAyahView ?? this.tajweedAyahView,
      allowStretching: allowStretching ?? this.allowStretching,
      autoSyncInterval: autoSyncInterval ?? this.autoSyncInterval,
      keepScreenOn: keepScreenOn ?? this.keepScreenOn,
      fancyPageTurn: fancyPageTurn ?? this.fancyPageTurn,
      experimentalUiTranslation:
          experimentalUiTranslation ?? this.experimentalUiTranslation,
      secondTranslationEdition:
          secondTranslationEdition ?? this.secondTranslationEdition,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      highlightColor: highlightColor ?? this.highlightColor,
    );
  }

  WaraqSettings withSecondTranslationEdition(int? edition) {
    return WaraqSettings(
      alwaysShowPageNumber: alwaysShowPageNumber,
      theme: theme,
      appIcon: appIcon,
      translationEdition: translationEdition,
      tafsirEditionByLanguage: tafsirEditionByLanguage,
      wordByWordEdition: wordByWordEdition,
      wordsLanguage: wordsLanguage,
      showTransliteration: showTransliteration,
      reciter: reciter,
      showGrammarPlaceholder: showGrammarPlaceholder,
      uiLanguage: uiLanguage,
      numeralStyle: numeralStyle,
      gestureHintsSeen: gestureHintsSeen,
      tajweedColors: tajweedColors,
      tajweedMushaf: tajweedMushaf,
      tajweedAyahView: tajweedAyahView,
      allowStretching: allowStretching,
      autoSyncInterval: autoSyncInterval,
      keepScreenOn: keepScreenOn,
      fancyPageTurn: fancyPageTurn,
      experimentalUiTranslation: experimentalUiTranslation,
      secondTranslationEdition: edition,
      playbackSpeed: playbackSpeed,
      highlightColor: highlightColor,
    );
  }

  /// Turning the master on when both views are off enables both, and turning
  /// both views off turns the master off, so the master always reflects them.
  WaraqSettings withTajweedColors(bool value) {
    if (value && !tajweedMushaf && !tajweedAyahView) {
      return copyWith(
        tajweedColors: true,
        tajweedMushaf: true,
        tajweedAyahView: true,
      );
    }
    return copyWith(tajweedColors: value);
  }

  WaraqSettings withTajweedMushaf(bool value) {
    final next = copyWith(tajweedMushaf: value);
    return next.copyWith(
      tajweedColors: next.tajweedMushaf || next.tajweedAyahView,
    );
  }

  WaraqSettings withTajweedAyahView(bool value) {
    final next = copyWith(tajweedAyahView: value);
    return next.copyWith(
      tajweedColors: next.tajweedMushaf || next.tajweedAyahView,
    );
  }

  Map<String, Object?> toJson() => {
        'alwaysShowPageNumber': alwaysShowPageNumber,
        'theme': theme.name,
        'appIcon': appIcon.name,
        'translationEdition': translationEdition,
        'tafsirEditionByLanguage': tafsirEditionByLanguage,
        'wordByWordEdition': wordByWordEdition,
        'wordsLanguage': wordsLanguage,
        'showTransliteration': showTransliteration,
        'reciter': reciter,
        'showGrammarPlaceholder': showGrammarPlaceholder,
        'uiLanguage': uiLanguage,
        'numeralStyle': numeralStyle.name,
        'gestureHintsSeen': gestureHintsSeen,
        'tajweedColors': tajweedColors,
        'tajweedMushaf': tajweedMushaf,
        'tajweedAyahView': tajweedAyahView,
        'allowStretching': allowStretching,
        'autoSyncInterval': autoSyncInterval.name,
        'keepScreenOn': keepScreenOn,
        'fancyPageTurn': fancyPageTurn,
        'experimentalUiTranslation': experimentalUiTranslation,
        'secondTranslationEdition': secondTranslationEdition,
        'playbackSpeed': playbackSpeed,
        'highlightColor': highlightColor,
      };

  factory WaraqSettings.fromJson(Map<String, Object?> json) {
    const fallback = WaraqSettings();
    final rawTafsir = json['tafsirEditionByLanguage'];
    return WaraqSettings(
      alwaysShowPageNumber: json['alwaysShowPageNumber'] as bool? ??
          fallback.alwaysShowPageNumber,
      theme: PaperTheme.values.firstWhere(
        (value) => value.name == json['theme'],
        orElse: () => fallback.theme,
      ),
      appIcon: AppIconChoice.values.firstWhere(
        (value) => value.name == json['appIcon'],
        orElse: () => fallback.appIcon,
      ),
      translationEdition: _migrateTranslation(
        json['translationEdition'] as int? ?? fallback.translationEdition,
      ),
      tafsirEditionByLanguage: rawTafsir is Map
          ? {
              for (final entry in rawTafsir.entries)
                entry.key.toString(): (entry.value as num).toInt(),
            }
          : fallback.tafsirEditionByLanguage,
      wordByWordEdition:
          json['wordByWordEdition'] as int? ?? fallback.wordByWordEdition,
      wordsLanguage:
          json['wordsLanguage'] as String? ?? fallback.wordsLanguage,
      showTransliteration: json['showTransliteration'] as bool? ??
          fallback.showTransliteration,
      reciter: json['reciter'] as int? ?? fallback.reciter,
      showGrammarPlaceholder: json['showGrammarPlaceholder'] as bool? ??
          fallback.showGrammarPlaceholder,
      uiLanguage: json['uiLanguage'] as String? ?? fallback.uiLanguage,
      numeralStyle: NumeralStyle.values.firstWhere(
        (value) => value.name == json['numeralStyle'],
        orElse: () => fallback.numeralStyle,
      ),
      gestureHintsSeen: json['gestureHintsSeen'] as bool? ??
          fallback.gestureHintsSeen,
      tajweedColors: json['tajweedColors'] as bool? ?? fallback.tajweedColors,
      tajweedMushaf: json['tajweedMushaf'] as bool? ?? fallback.tajweedMushaf,
      tajweedAyahView: json['tajweedAyahView'] as bool? ??
          fallback.tajweedAyahView,
      allowStretching: json['allowStretching'] as bool? ??
          fallback.allowStretching,
      autoSyncInterval: AutoSyncInterval.values.firstWhere(
        (value) => value.name == json['autoSyncInterval'],
        orElse: () => fallback.autoSyncInterval,
      ),
      keepScreenOn: json['keepScreenOn'] as bool? ?? fallback.keepScreenOn,
      fancyPageTurn: json['fancyPageTurn'] as bool? ?? fallback.fancyPageTurn,
      experimentalUiTranslation: json['experimentalUiTranslation'] as bool? ??
          fallback.experimentalUiTranslation,
      secondTranslationEdition: (json['secondTranslationEdition'] as num?)?.toInt(),
      playbackSpeed: (json['playbackSpeed'] as num?)?.toDouble() ??
          fallback.playbackSpeed,
      highlightColor:
          json['highlightColor'] as String? ?? fallback.highlightColor,
    );
  }

  String encode() => jsonEncode(toJson());

  factory WaraqSettings.decode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) return const WaraqSettings();
      return WaraqSettings.fromJson(decoded);
    } on FormatException {
      return const WaraqSettings();
    }
  }

  static int _migrateTranslation(int edition) => edition == 131 ? 20 : edition;
}
