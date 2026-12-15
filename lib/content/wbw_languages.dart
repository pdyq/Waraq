/// Word-by-word gloss languages offered by the Quran Foundation catalogue,
/// mapped from their language names to the code the verses endpoint accepts.
const Map<String, String> _wbwCodes = {
  'english': 'en',
  'urdu': 'ur',
  'indonesian': 'id',
  'bengali': 'bn',
  'persian': 'fa',
  'sindhi': 'sd',
  'chinese': 'zh',
  'french': 'fr',
  'turkish': 'tr',
  'albanian': 'sq',
  'divehi, dhivehi, maldivian': 'dv',
  'tamil': 'ta',
  'ingush': 'inh',
  'malayalam': 'ml',
  'hindi': 'hi',
};

String wbwLanguageCode(String languageName) =>
    _wbwCodes[languageName.trim().toLowerCase()] ?? 'en';

class WbwLanguage {
  const WbwLanguage(this.code, this.label);

  final String code;
  final String label;
}

/// The languages with word-by-word glosses, in the catalogue's order.
const List<WbwLanguage> kWbwLanguages = [
  WbwLanguage('en', 'English'),
  WbwLanguage('ur', 'Urdu'),
  WbwLanguage('id', 'Indonesian'),
  WbwLanguage('bn', 'Bengali'),
  WbwLanguage('fa', 'Persian'),
  WbwLanguage('sd', 'Sindhi'),
  WbwLanguage('zh', 'Chinese'),
  WbwLanguage('fr', 'French'),
  WbwLanguage('tr', 'Turkish'),
  WbwLanguage('sq', 'Albanian'),
  WbwLanguage('dv', 'Divehi'),
  WbwLanguage('ta', 'Tamil'),
  WbwLanguage('inh', 'Ingush'),
  WbwLanguage('ml', 'Malayalam'),
  WbwLanguage('hi', 'Hindi'),
];

String wbwLanguageLabel(String code) {
  for (final language in kWbwLanguages) {
    if (language.code == code) return language.label;
  }
  return kWbwLanguages.first.label;
}
