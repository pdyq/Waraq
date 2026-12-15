import 'models.dart';

/// A stable grouping key for [Edition.language]: the API mixes "Arabic" and
/// "arabic", so compare and group on the lower-cased name.
String languageKey(String language) {
  final trimmed = language.trim().toLowerCase();
  return trimmed.isEmpty ? 'unknown' : trimmed;
}

/// Editions sorted by language, then by name, so a two-step picker groups
/// languages together.
List<Edition> sortedEditions(Iterable<Edition> editions) {
  final sorted = [...editions];
  sorted.sort((a, b) {
    final language = languageKey(a.language).compareTo(languageKey(b.language));
    return language != 0 ? language : a.name.compareTo(b.name);
  });
  return sorted;
}

/// The distinct language keys in [sortedEditions] order.
List<String> editionLanguages(List<Edition> editions) {
  final languages = <String>[];
  for (final edition in editions) {
    final key = languageKey(edition.language);
    if (languages.isEmpty || languages.last != key) {
      languages.add(key);
    }
  }
  return languages;
}

/// The edition with [id], or null when the catalogue does not have it.
Edition? editionById(List<Edition> editions, int id) {
  for (final edition in editions) {
    if (edition.id == id) return edition;
  }
  return null;
}

/// "english" -> "English"; leaves an already-capitalised value alone.
String languageLabel(String language) {
  final key = languageKey(language);
  return key[0].toUpperCase() + key.substring(1);
}
