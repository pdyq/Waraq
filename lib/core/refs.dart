import 'package:flutter/foundation.dart';

@immutable
class AyahRef implements Comparable<AyahRef> {
  const AyahRef(this.surah, this.ayah);

  final int surah;
  final int ayah;

  factory AyahRef.parse(String key) {
    final parts = key.split(':');
    if (parts.length != 2) {
      throw FormatException('Expected surah:ayah, got "$key"');
    }
    final surah = int.tryParse(parts[0]);
    final ayah = int.tryParse(parts[1]);
    if (surah == null || ayah == null) {
      throw FormatException('Expected surah:ayah, got "$key"');
    }
    return AyahRef(surah, ayah);
  }

  String get key => '$surah:$ayah';

  static String? tryKey(String? value) {
    if (value == null) return null;
    try {
      return AyahRef.parse(value).key;
    } on FormatException {
      return null;
    }
  }

  @override
  int compareTo(AyahRef other) {
    if (surah != other.surah) return surah.compareTo(other.surah);
    return ayah.compareTo(other.ayah);
  }

  @override
  bool operator ==(Object other) =>
      other is AyahRef && other.surah == surah && other.ayah == ayah;

  @override
  int get hashCode => Object.hash(surah, ayah);

  @override
  String toString() => key;
}

@immutable
class SurahRef {
  const SurahRef({
    required this.number,
    required this.nameArabic,
    required this.nameLatin,
    required this.ayahCount,
    required this.startPage,
    required this.endPage,
  });

  final int number;
  final String nameArabic;
  final String nameLatin;
  final int ayahCount;
  final int startPage;
  final int endPage;

  @override
  bool operator ==(Object other) => other is SurahRef && other.number == number;

  @override
  int get hashCode => number;

  @override
  String toString() => '$number. $nameLatin';
}

@immutable
class JuzRef {
  const JuzRef({required this.number, required this.startPage});

  final int number;
  final int startPage;

  @override
  bool operator ==(Object other) => other is JuzRef && other.number == number;

  @override
  int get hashCode => number;

  @override
  String toString() => 'Juz $number';
}
