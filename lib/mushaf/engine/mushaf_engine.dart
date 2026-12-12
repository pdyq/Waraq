import 'package:flutter/widgets.dart';

import '../../core/refs.dart';

@immutable
class MushafViewSpec {
  const MushafViewSpec({
    this.padTop = 24,
    this.padBottom = 24,
    this.padSide = 16,
    this.fillHeight = true,
    this.paper = const Color(0xFFFFFDF7),
    this.ink = '#231F20',
  });

  final double padTop;
  final double padBottom;
  final double padSide;
  final bool fillHeight;
  final Color paper;
  final String ink;

  MushafViewSpec copyWith({
    double? padTop,
    double? padBottom,
    double? padSide,
    bool? fillHeight,
    Color? paper,
    String? ink,
  }) {
    return MushafViewSpec(
      padTop: padTop ?? this.padTop,
      padBottom: padBottom ?? this.padBottom,
      padSide: padSide ?? this.padSide,
      fillHeight: fillHeight ?? this.fillHeight,
      paper: paper ?? this.paper,
      ink: ink ?? this.ink,
    );
  }
}

@immutable
class AyahHit {
  const AyahHit({required this.ayah, this.wordIndex, this.bounds});

  final AyahRef ayah;
  final int? wordIndex;
  final Rect? bounds;

  @override
  String toString() => 'AyahHit(${ayah.key}, word: $wordIndex)';
}

typedef AyahHitCallback = void Function(AyahHit hit);

abstract class MushafPageHandle {
  int get pageNumber;
  List<AyahRef> get ayahsOnPage;
  bool get isReady;

  Widget buildView({
    required MushafViewSpec spec,
    AyahHitCallback? onAyahLongPress,
    VoidCallback? onTap,
  });

  AyahHit? hitTest(Offset localPosition);

  void highlight(AyahRef ayah, {String color = '#D4A94E', int ms = 200});

  void clearHighlights();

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

  Future<void> prefetch(Iterable<int> pages);

  void dispose();
}
