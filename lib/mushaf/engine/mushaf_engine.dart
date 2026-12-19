import 'package:flutter/widgets.dart';

import '../../core/refs.dart';

@immutable
class MushafViewSpec {
  const MushafViewSpec({
    this.padTop = 24,
    this.padBottom = 24,
    this.padSide = 16,
    this.fillHeight = true,
    this.stretchWidth = false,
    this.paper = const Color(0xFFFFFDF7),
    this.ink = '#231F20',
  });

  final double padTop;
  final double padBottom;
  final double padSide;
  final bool fillHeight;

  /// When true, a height-limited page is stretched horizontally toward 95%
  /// of its slot, capped at 1.3x (used for the landscape spread).
  final bool stretchWidth;
  final Color paper;
  final String ink;

  MushafViewSpec copyWith({
    double? padTop,
    double? padBottom,
    double? padSide,
    bool? fillHeight,
    bool? stretchWidth,
    Color? paper,
    String? ink,
  }) {
    return MushafViewSpec(
      padTop: padTop ?? this.padTop,
      padBottom: padBottom ?? this.padBottom,
      padSide: padSide ?? this.padSide,
      fillHeight: fillHeight ?? this.fillHeight,
      stretchWidth: stretchWidth ?? this.stretchWidth,
      paper: paper ?? this.paper,
      ink: ink ?? this.ink,
    );
  }
}

@immutable
class AyahHit {
  const AyahHit({
    required this.ayah,
    this.wordIndex,
    this.ayahWord,
    this.bounds,
  });

  final AyahRef ayah;

  /// Page-local word index from QVP's hit result.
  final int? wordIndex;

  /// 1-based word position inside the ayah (used for highlights).
  final int? ayahWord;
  final Rect? bounds;

  @override
  String toString() => 'AyahHit(${ayah.key}, word: $ayahWord)';
}

/// One persisted user highlight span to draw on a page.
@immutable
class MushafUserHighlight {
  const MushafUserHighlight({
    required this.id,
    required this.ayah,
    required this.startWord,
    required this.endAyah,
    required this.endWord,
    required this.bandHex,
  });

  final int id;
  final AyahRef ayah;
  final int startWord;
  final AyahRef endAyah;
  final int endWord;
  final String bandHex;
}

typedef AyahHitCallback = void Function(AyahHit hit);

abstract class MushafPageHandle {
  int get pageNumber;
  List<AyahRef> get ayahsOnPage;
  bool get isReady;

  Widget buildView({
    required MushafViewSpec spec,
    AyahHitCallback? onAyahLongPress,
    AyahHitCallback? onAyahTap,
    VoidCallback? onTap,
    bool highlightMode = false,
    AyahHitCallback? onHighlightTap,
    AyahHitCallback? onHighlightDragStart,
    AyahHitCallback? onHighlightDragUpdate,
    VoidCallback? onHighlightDragEnd,
  });

  AyahHit? hitTest(Offset localPosition);

  void highlight(AyahRef ayah, {String color = '#C9A227', int ms = 200});

  void highlightWord(
    AyahRef ayah,
    int word, {
    String color = '#C9A227',
    int ms = 200,
  });

  bool containsWord(AyahRef ayah, int word);

  void clearHighlights();

  /// Persistent user highlights (bands behind words). These are kept separate
  /// from the transient reading/playback highlight.
  void setUserHighlights(List<MushafUserHighlight> highlights);

  /// Colours the page's words from QF per-word tajweed mark-up. [ruleColors]
  /// maps [tajweedRuleGroup] names to colours for the active paper palette.
  void applyTajweed(
    Map<String, String> markupByWord,
    Map<String, Color> ruleColors,
  );

  void clearTajweed();

  void dispose();
}

abstract class MushafAtlas {
  Future<void> load();

  int pageOfAyah(AyahRef ayah);

  int pageOfSurah(int surah);

  List<int> pagesOfSurah(int surah);

  List<int> pagesOfJuz(int juz);

  int juzOfPage(int page);
}

abstract class MushafEngine {
  Future<void> init();

  MushafAtlas get atlas;

  Future<MushafPageHandle> loadPage(int page);

  /// The page that actually prints [word] of [ayah]. An ayah can run over a
  /// page break, so this can differ from the ayah's first page.
  Future<int> pageOfWord(AyahRef ayah, int word);

  Future<void> prefetch(Iterable<int> pages);

  void dispose();
}
