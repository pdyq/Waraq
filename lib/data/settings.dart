import 'dart:convert';

import 'package:flutter/foundation.dart';

enum PaperTheme { paper, sepia, night }

@immutable
class WaraqSettings {
  const WaraqSettings({
    this.alwaysShowPageNumber = false,
    this.theme = PaperTheme.paper,
    this.translationEdition = 131,
    this.tafsirEditionByLanguage = const {'ar': 91, 'en': 169},
    this.wordByWordEdition = 60,
    this.reciter = 7,
    this.showGrammarPlaceholder = false,
    this.uiLanguage = 'en',
  });

  final bool alwaysShowPageNumber;
  final PaperTheme theme;
  final int translationEdition;
  final Map<String, int> tafsirEditionByLanguage;
  final int wordByWordEdition;
  final int reciter;
  final bool showGrammarPlaceholder;
  final String uiLanguage;

  int tafsirEditionFor(String language) {
    return tafsirEditionByLanguage[language] ??
        tafsirEditionByLanguage['en'] ??
        169;
  }

  WaraqSettings copyWith({
    bool? alwaysShowPageNumber,
    PaperTheme? theme,
    int? translationEdition,
    Map<String, int>? tafsirEditionByLanguage,
    int? wordByWordEdition,
    int? reciter,
    bool? showGrammarPlaceholder,
    String? uiLanguage,
  }) {
    return WaraqSettings(
      alwaysShowPageNumber: alwaysShowPageNumber ?? this.alwaysShowPageNumber,
      theme: theme ?? this.theme,
      translationEdition: translationEdition ?? this.translationEdition,
      tafsirEditionByLanguage:
          tafsirEditionByLanguage ?? this.tafsirEditionByLanguage,
      wordByWordEdition: wordByWordEdition ?? this.wordByWordEdition,
      reciter: reciter ?? this.reciter,
      showGrammarPlaceholder:
          showGrammarPlaceholder ?? this.showGrammarPlaceholder,
      uiLanguage: uiLanguage ?? this.uiLanguage,
    );
  }

  Map<String, Object?> toJson() => {
        'alwaysShowPageNumber': alwaysShowPageNumber,
        'theme': theme.name,
        'translationEdition': translationEdition,
        'tafsirEditionByLanguage': tafsirEditionByLanguage,
        'wordByWordEdition': wordByWordEdition,
        'reciter': reciter,
        'showGrammarPlaceholder': showGrammarPlaceholder,
        'uiLanguage': uiLanguage,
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
      translationEdition:
          json['translationEdition'] as int? ?? fallback.translationEdition,
      tafsirEditionByLanguage: rawTafsir is Map
          ? {
              for (final entry in rawTafsir.entries)
                entry.key.toString(): (entry.value as num).toInt(),
            }
          : fallback.tafsirEditionByLanguage,
      wordByWordEdition:
          json['wordByWordEdition'] as int? ?? fallback.wordByWordEdition,
      reciter: json['reciter'] as int? ?? fallback.reciter,
      showGrammarPlaceholder: json['showGrammarPlaceholder'] as bool? ??
          fallback.showGrammarPlaceholder,
      uiLanguage: json['uiLanguage'] as String? ?? fallback.uiLanguage,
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
}
