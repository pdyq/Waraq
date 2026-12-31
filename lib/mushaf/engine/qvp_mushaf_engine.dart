import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:qvp_flutter/qvp_flutter.dart';

import '../../content/tajweed.dart';
import '../../core/refs.dart';
import '../zoom_normalize.dart';
import 'mushaf_engine.dart';

/// Hold time before a highlight-mode drag starts. Much shorter than the
/// default 500 ms long-press so selecting words feels immediate.
const Duration _kHighlightDragDelay = Duration(milliseconds: 140);

class QvpMushafEngine implements MushafEngine {
  QvpEngine? _engine;
  QvpAtlas? _atlasHandle;
  late final MushafAtlas _atlas = _QvpAtlas(this);
  final Map<int, _QvpPageHandle> _pages = {};
  final Map<String, int> _wordPages = {};

  @override
  MushafAtlas get atlas => _atlas;

  @override
  Future<void> init() async {
    if (_engine != null) return;
    final engine = QvpEngine.open();
    final atlasData = await rootBundle.load('assets/qvp/atlas.qva');
    _atlasHandle = engine.loadAtlas(atlasData.buffer.asUint8List());
    _engine = engine;
  }

  @override
  Future<MushafPageHandle> loadPage(int page) async {
    final cached = _pages[page];
    if (cached != null) return cached;
    await init();
    final name = page.toString().padLeft(3, '0');
    final bytes = await _pageBytes(page);
    final qvpPage = _engine!.loadPage(bytes);
    try {
      final layer = await rootBundle.load('assets/qvp/letters/$name.qvl');
      qvpPage.attachLetters(layer.buffer.asUint8List());
    } on Object {
      // Pages still render without their letter layer; tajweed needs it.
    }
    var qpcWords = const <String, String>{};
    try {
      final raw = await rootBundle.loadString('assets/qvp/qpc/$name.json');
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        qpcWords = {
          for (final entry in decoded.entries)
            entry.key.toString(): entry.value.toString(),
        };
      }
    } on Object {
      // Without the QPC forms the page simply stays uncoloured.
    }
    final handle = _QvpPageHandle(
      pageNumber: page,
      page: qvpPage,
      qpcWords: qpcWords,
    );
    _pages[page] = handle;
    return handle;
  }

  @override
  Future<int> pageOfWord(AyahRef ayah, int word) async {
    final key = '${ayah.key}:$word';
    final cached = _wordPages[key];
    if (cached != null) return cached;
    final first = atlas.pageOfAyah(ayah);
    var page = first;
    while (page <= 604) {
      final handle = await loadPage(page);
      if (handle.containsWord(ayah, word)) {
        _wordPages[key] = page;
        return page;
      }
      if (page > first && !handle.ayahsOnPage.contains(ayah)) break;
      page++;
    }
    _wordPages[key] = first;
    return first;
  }

  @override
  Future<void> prefetch(Iterable<int> pages) async {
    for (final page in pages) {
      if (!_pages.containsKey(page)) {
        await loadPage(page);
      }
    }
  }

  Future<Uint8List> _pageBytes(int page) async {
    final name = page.toString().padLeft(3, '0');
    final data = await rootBundle.load('assets/qvp/pages/$name.qvp');
    return data.buffer.asUint8List();
  }

  @override
  void dispose() {
    for (final page in _pages.values) {
      page.dispose();
    }
    _pages.clear();
    _atlasHandle?.free();
    _atlasHandle = null;
    _engine?.dispose();
    _engine = null;
  }
}

class _QvpAtlas implements MushafAtlas {
  _QvpAtlas(this.engine);

  final QvpMushafEngine engine;

  QvpAtlas get _atlas =>
      engine._atlasHandle ??
      (throw StateError('MushafAtlas used before load()'));

  @override
  Future<void> load() => engine.init();

  @override
  int pageOfAyah(AyahRef ayah) =>
      _atlas.pageOf(ayah.surah, ayah.ayah) ??
      (throw StateError('Ayah ${ayah.key} is not in the atlas'));

  @override
  int pageOfSurah(int surah) {
    if (surah < 1 || surah > 114) {
      throw RangeError.range(surah, 1, 114, 'surah');
    }
    return _atlas.pageOfSurah(surah) ??
        (throw StateError('Surah $surah is not in the atlas'));
  }

  @override
  List<int> pagesOfSurah(int surah) {
    final start = pageOfSurah(surah);
    final end = surah == 114 ? 604 : pageOfSurah(surah + 1) - 1;
    return [for (var page = start; page <= end; page++) page];
  }

  @override
  List<int> pagesOfJuz(int juz) {
    if (juz < 1 || juz > 30) {
      throw RangeError.range(juz, 1, 30, 'juz');
    }
    return _atlas.pagesOfJuz(juz) ?? const [];
  }

  @override
  int juzOfPage(int page) {
    final start = _atlas.pageRange(page)?.first;
    if (start != null) {
      final juz = _atlas.juzOf(start.$1, start.$2);
      if (juz != null) return juz;
    }
    return 1;
  }
}

class _QvpPageHandle implements MushafPageHandle {
  _QvpPageHandle({
    required this.pageNumber,
    required this.page,
    required this.qpcWords,
  }) {
    controller.addListener(_onViewChanged);
  }

  @override
  final int pageNumber;
  final QvpPage page;
  final Map<String, String> qpcWords;
  final List<int> _highlights = [];
  final List<int> _userHighlights = [];
  final List<int> _tajweedStyles = [];
  late final Map<String, int> _wordIndexByKey = {
    for (final word in page.words) word.wordKey: word.index,
  };
  List<AyahRef>? _ayahs;
  QvpViewController? _controller;
  bool _normalizeScheduled = false;
  bool _stretchWidth = false;
  final ValueNotifier<double> _stretchX = ValueNotifier<double>(1);
  double _padTop = 50;
  double _padBottom = 50;

  QvpViewController get controller => _controller ??= QvpViewController();

  void _scheduleNormalize() {
    if (_normalizeScheduled) return;
    _normalizeScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _normalizeScheduled = false;
      _normalizeScale();
    });
  }

  void _onViewChanged() => _scheduleNormalize();

  void _normalizeScale() {
    if (page.isDisposed) return;
    final layout = page.currentLayout;
    if (layout == null) return;
    final ctl = controller;
    final viewport = ctl.viewport;
    if (viewport.isEmpty) return;

    // The printed line step tracks the glyph size, so holding the rendered step
    // at a fixed share of the page width gives every page the same type size —
    // including the 8-line opening pages, whose glyphs are ~20% smaller than the
    // 15-line pages. Ink fitting alone blew those pages up to fill the width.
    final ink = _inkBounds();
    if (ink == null) return;

    // The opening pages share one 8-line type size; their slight line-step
    // difference is leading, not glyph size, so normalize them together.
    final step = page.nLines <= 8 ? 28.7 : page.lineSpacing;
    // Rendered line step as a share of the slot's width: independent of how the
    // engine happened to fit the page on this screen, so every page and every
    // device gets the same type size.
    const targetStepPerWidth = 0.104;
    final glyphScale = step > 0 && layout.scale > 0
        ? (viewport.width * targetStepPerWidth) / (layout.scale * step)
        : (viewport.width * 0.95) / ink.words.width;
    final widthFit = (viewport.width * 0.95) / ink.words.width;
    final availHeight =
        (viewport.height - _padTop - _padBottom).clamp(1.0, double.infinity);
    // Height-limit against a canonical 15-line page, not this page's own ink.
    // Otherwise an 8-line opening page stays large while a dense 15-line page
    // shrinks on short landscape spreads, making facing pages disagree.
    final canonicalHeight = 15.5 * viewport.width * targetStepPerWidth;
    final heightRatio =
        canonicalHeight > 0 ? availHeight / canonicalHeight : 1.0;
    var scale = glyphScale < widthFit ? glyphScale : widthFit;
    if (heightRatio < 1) scale *= heightRatio;
    if (!scale.isFinite || scale <= 0) return;

    // The `*View` boxes are in the layout's viewport space; the controller maps
    // them to the widget with `offset + scale * layout`. Centre the ink in the
    // area left between the reserved top and bottom bands so the chrome never
    // sits on top of the page, even on height-limited screens like the iPad.
    final view = (
      scale: scale,
      offsetX: viewport.width / 2 - scale * ink.all.centerX,
      offsetY: _padTop + availHeight / 2 - scale * ink.all.centerY,
    );

    // Re-assert after any engine fit or relayout. The engine resets the view to
    // its own fit when the slot size or layout changes, without notifying, so a
    // one-shot "already normalized" flag would leave that page small.
    var stretchX = 1.0;
    if (_stretchWidth && ink.words.width > 0 && view.scale > 0) {
      final renderedWidth = ink.words.width * view.scale;
      final targetWidth = viewport.width * 0.95;
      if (renderedWidth > 0) {
        stretchX = (targetWidth / renderedWidth).clamp(1.0, 1.3);
      }
    }
    if ((_stretchX.value - stretchX).abs() > 0.001) {
      _stretchX.value = stretchX;
    }

    final settled =
        (ctl.scale - view.scale).abs() < 0.001 &&
        (ctl.offsetX - view.offsetX).abs() < 0.5 &&
        (ctl.offsetY - view.offsetY).abs() < 0.5;
    if (settled) return;

    ctl.set(scale: view.scale, offsetX: view.offsetX, offsetY: view.offsetY);
  }

  /// The union of the ayah-word boxes and the surah-name banners, in layout px.
  /// [words] is the words alone, the block the zoom clamp must keep whole.
  ({InkBounds all, InkBounds words})? _inkBounds() {
    InkBounds? words;
    InkBounds? all;
    InkBounds grow(InkBounds? current, InkBounds box) =>
        current == null ? box : current.union(box);
    void addBox(double x0, double y0, double x1, double y1, {required bool word}) {
      if (x1 <= x0 || y1 <= y0) return;
      final box = InkBounds(left: x0, top: y0, right: x1, bottom: y1);
      all = grow(all, box);
      if (word) words = grow(words, box);
    }

    for (var i = 0; i < page.words.length; i++) {
      final word = page.wordBoundsView(i);
      addBox(word.x0, word.y0, word.x1, word.y1, word: true);
    }
    for (final header in page.surahHeadersView()) {
      addBox(header.x0, header.y0, header.x1, header.y1, word: false);
    }
    final a = all;
    return a == null ? null : (all: a, words: words ?? a);
  }

  @override
  bool get isReady => !page.isDisposed;

  @override
  List<AyahRef> get ayahsOnPage {
    return _ayahs ??= [
      for (final ayah in _uniqueAyahs()) AyahRef(ayah.$1, ayah.$2),
    ];
  }

  @override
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
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _padTop = spec.padTop;
        _padBottom = spec.padBottom;
        _stretchWidth = spec.stretchWidth;
        _scheduleNormalize();
        final pageContent = QvpPageView(
          page: page,
          controller: controller,
          layout: QvpViewLayout(
            padTop: spec.padTop,
            padBottom: spec.padBottom,
            padSide: spec.padSide,
            lineSpacing: 1,
            fillHeight: spec.fillHeight,
            surahFrames: false,
          ),
          paper: spec.paper,
          defaultInk: spec.ink,
          paperShadow: false,
          selectionEnabled: false,
          panZoomEnabled: false,
          onWordTap: (word, hit) {
            final ayahHit = _ayahHitOf(hit.wordKey, hit.word);
            if (ayahHit != null) {
              if (highlightMode) {
                onHighlightTap?.call(ayahHit);
              } else {
                onAyahTap?.call(ayahHit);
              }
            } else if (!highlightMode) {
              onTap?.call();
            }
          },
          onDecorationTap: (decoration, hit) {
            if (!highlightMode) onTap?.call();
          },
          onEmptyTap: () {
            if (!highlightMode) onTap?.call();
          },
        );
        final Widget pageView;
        if (highlightMode) {
          pageView = RawGestureDetector(
            behavior: HitTestBehavior.translucent,
            gestures: {
              LongPressGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                      LongPressGestureRecognizer>(
                () => LongPressGestureRecognizer(
                  duration: _kHighlightDragDelay,
                ),
                (instance) {
                  instance.onLongPressStart = (details) {
                    final hit = hitTest(details.localPosition);
                    if (hit == null) return;
                    HapticFeedback.mediumImpact();
                    onHighlightDragStart?.call(hit);
                  };
                  instance.onLongPressMoveUpdate = (details) {
                    final hit = hitTest(details.localPosition);
                    if (hit != null) onHighlightDragUpdate?.call(hit);
                  };
                  instance.onLongPressEnd =
                      (_) => onHighlightDragEnd?.call();
                  instance.onLongPressCancel =
                      () => onHighlightDragEnd?.call();
                },
              ),
            },
            child: pageContent,
          );
        } else {
          pageView = GestureDetector(
            behavior: HitTestBehavior.translucent,
            onLongPressStart: (details) {
              final hit = hitTest(details.localPosition);
              if (hit == null) return;
              HapticFeedback.mediumImpact();
              onAyahLongPress?.call(hit);
            },
            child: pageContent,
          );
        }
        return ValueListenableBuilder<double>(
          valueListenable: _stretchX,
          child: pageView,
          builder: (context, stretchX, child) => Transform(
            alignment: Alignment.center,
            transform: Matrix4.diagonal3Values(stretchX, 1, 1),
            child: child,
          ),
        );
      },
    );
  }

  @override
  AyahHit? hitTest(Offset localPosition) {
    if (page.isDisposed) return null;
    // Widget coordinates must be mapped through the controller into viewport
    // space, exactly as QvpPageView does for taps. The normalized scale/offset
    // otherwise makes the hits drift away from the rendered words.
    final Offset view;
    try {
      view = controller.toView(localPosition);
    } on StateError {
      return null;
    }
    final hit = page.hitTestView(view.dx, view.dy);
    return _ayahHitOf(hit?.wordKey, hit?.word);
  }

  AyahHit? _ayahHitOf(String? wordKey, int? wordIndex) {
    if (wordKey == null) return null;
    final key = AyahRef.tryKey(_ayahKeyOf(wordKey));
    if (key == null) return null;
    final parts = wordKey.split(':');
    final ayahWord = parts.length >= 3 ? int.tryParse(parts[2]) : null;
    return AyahHit(
      ayah: AyahRef.parse(key),
      wordIndex: wordIndex,
      ayahWord: ayahWord,
    );
  }

  @override
  void highlight(AyahRef ayah, {String color = '#C9A227', int ms = 200}) {
    clearHighlights();
    // Recolour the glyphs themselves; no band behind the words.
    final handle = page.highlight(
      T.ayah(ayah.surah, ayah.ayah),
      QvpHighlightStyle(mode: 'ink', ink: color, ms: ms),
    );
    _highlights.add(handle);
  }

  QvpWordInfo? _wordInfo(AyahRef ayah, int word) {
    if (page.isDisposed) return null;
    for (final info in page.words) {
      if (info.surah == ayah.surah &&
          info.ayah == ayah.ayah &&
          info.word == word) {
        return info;
      }
    }
    return null;
  }

  @override
  bool containsWord(AyahRef ayah, int word) => _wordInfo(ayah, word) != null;

  @override
  void highlightWord(
    AyahRef ayah,
    int word, {
    String color = '#C9A227',
    int ms = 200,
  }) {
    clearHighlights();
    final info = _wordInfo(ayah, word);
    if (info == null) return;
    final handle = page.highlight(
      T.word(info.index),
      QvpHighlightStyle(mode: 'ink', ink: color, ms: ms),
    );
    _highlights.add(handle);
  }

  @override
  void clearHighlights() {
    for (final handle in _highlights) {
      page.removeHighlight(handle);
    }
    _highlights.clear();
  }

  static int _compareWordPos(int s1, int a1, int w1, int s2, int a2, int w2) {
    if (s1 != s2) return s1.compareTo(s2);
    if (a1 != a2) return a1.compareTo(a2);
    return w1.compareTo(w2);
  }

  @override
  void setUserHighlights(List<MushafUserHighlight> highlights) {
    if (page.isDisposed) return;
    for (final handle in _userHighlights) {
      page.removeHighlight(handle);
    }
    _userHighlights.clear();
    if (highlights.isEmpty) return;
    for (final highlight in highlights) {
      final indices = <int>[];
      for (final info in page.words) {
        final afterStart = _compareWordPos(
              info.surah,
              info.ayah,
              info.word,
              highlight.ayah.surah,
              highlight.ayah.ayah,
              highlight.startWord,
            ) >=
            0;
        final beforeEnd = _compareWordPos(
              info.surah,
              info.ayah,
              info.word,
              highlight.endAyah.surah,
              highlight.endAyah.ayah,
              highlight.endWord,
            ) <=
            0;
        if (afterStart && beforeEnd) {
          indices.add(info.index);
        }
      }
      if (indices.isEmpty) continue;
      final handle = page.highlight(
        T.words(indices),
        QvpHighlightStyle(
          mode: 'band',
          height: 'ink',
          band: highlight.bandHex,
          ink: '#00000000',
          padX: 1.8,
          padY: 2.6,
          radius: 2.6,
          ms: 0,
        ),
      );
      _userHighlights.add(handle);
    }
  }

  @override
  void applyTajweed(
    Map<String, String> markupByWord,
    Map<String, Color> ruleColors,
  ) {
    if (page.isDisposed) return;
    _clearTajweedStyles();
    if (markupByWord.isEmpty) return;
    final spans = alignTajweedPage(
      markupByWord: markupByWord,
      qpcByWord: qpcWords,
    );
    if (spans.isEmpty) return;
    page.batch(() {
      for (final span in spans) {
        final group = tajweedRuleGroup(span.rule);
        if (group == null) continue;
        final color = ruleColors[group];
        if (color == null) continue;
        final word = _wordIndexByKey[span.wordKey];
        if (word == null) continue;
        final handle = page.style(
          Sel.wordChars(word, span.from, span.to),
          color,
          layer: QvpLayer.base,
        );
        if (handle != 0) _tajweedStyles.add(handle);
      }
    });
  }

  void _clearTajweedStyles() {
    if (_tajweedStyles.isEmpty) return;
    final handles = List<int>.of(_tajweedStyles);
    _tajweedStyles.clear();
    page.batch(() {
      for (final handle in handles) {
        page.removeStyle(handle);
      }
    });
  }

  @override
  void clearTajweed() {
    if (page.isDisposed) return;
    _clearTajweedStyles();
  }

  @override
  void dispose() {
    _highlights.clear();
    _controller?.removeListener(_onViewChanged);
    _stretchX.dispose();
    page.dispose();
  }

  Iterable<(int, int)> _uniqueAyahs() sync* {
    final seen = <String>{};
    for (final ayah in page.ayahs) {
      final key = '${ayah.surah}:${ayah.ayah}';
      if (seen.add(key)) yield (ayah.surah, ayah.ayah);
    }
  }

  static String _ayahKeyOf(String wordKey) {
    final parts = wordKey.split(':');
    return parts.length >= 2 ? '${parts[0]}:${parts[1]}' : wordKey;
  }
}
