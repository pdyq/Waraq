import 'package:flutter/foundation.dart';

@immutable
class Edition {
  const Edition({
    required this.id,
    required this.name,
    required this.language,
    this.author,
  });

  final int id;
  final String name;
  final String language;
  final String? author;

  @override
  bool operator ==(Object other) => other is Edition && other.id == id;

  @override
  int get hashCode => id;

  @override
  String toString() => '$name ($language)';
}

@immutable
class Reciter {
  const Reciter({required this.id, required this.name, this.style});

  final int id;
  final String name;
  final String? style;

  @override
  bool operator ==(Object other) => other is Reciter && other.id == id;

  @override
  int get hashCode => id;

  @override
  String toString() => name;
}

@immutable
class VerseTranslation {
  const VerseTranslation({
    required this.edition,
    required this.text,
    this.footNotes = const [],
  });

  final int edition;
  final String text;
  final List<String> footNotes;
}

@immutable
class VerseTafsir {
  const VerseTafsir({
    required this.edition,
    required this.text,
    this.groupFrom,
    this.groupTo,
  });

  final int edition;
  final String text;
  final String? groupFrom;
  final String? groupTo;

  bool get isGrouped => groupFrom != null && groupTo != groupFrom;
}

@immutable
class WordGloss {
  const WordGloss({
    required this.position,
    this.arabic,
    this.transliteration,
    this.gloss,
    this.audioUrl,
  });

  final int position;
  final String? arabic;
  final String? transliteration;
  final String? gloss;
  final String? audioUrl;
}

@immutable
class AyahContent {
  const AyahContent({
    required this.key,
    this.translations = const [],
    this.tafsir,
    this.words = const [],
    this.tajweed,
  });

  final String key;
  final List<VerseTranslation> translations;
  final VerseTafsir? tafsir;
  final List<WordGloss> words;

  /// Uthmani text with QF's `<tajweed class=...>` tags, when available.
  final String? tajweed;

  bool get isEmpty =>
      translations.isEmpty && tafsir == null && words.isEmpty && tajweed == null;
}

@immutable
class ChapterAudio {
  const ChapterAudio({
    required this.reciter,
    required this.chapter,
    required this.url,
    this.duration,
    this.segments = const [],
  });

  final int reciter;
  final int chapter;
  final String url;
  final Duration? duration;
  final List<AudioSegment> segments;
}

@immutable
class AudioSegment {
  const AudioSegment({
    required this.ayah,
    required this.startMs,
    required this.endMs,
    this.words = const [],
  });

  final int ayah;
  final int startMs;
  final int endMs;
  final List<WordSegment> words;
}

@immutable
class WordSegment {
  const WordSegment({
    required this.position,
    required this.startMs,
    required this.endMs,
  });

  final int position;
  final int startMs;
  final int endMs;
}

class ContentUnavailable implements Exception {
  const ContentUnavailable(this.message);

  final String message;

  @override
  String toString() => 'ContentUnavailable: $message';
}
