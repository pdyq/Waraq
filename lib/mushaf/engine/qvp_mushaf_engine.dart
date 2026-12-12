import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:qvp_flutter/qvp_flutter.dart';

import '../../core/refs.dart';
import '../zoom_normalize.dart';
import 'mushaf_engine.dart';

class QvpMushafEngine implements MushafEngine {
  QvpEngine? _engine;
  QvpAtlas? _atlasHandle;
  late final MushafAtlas _atlas = _QvpAtlas(this);
  final Map<int, _QvpPageHandle> _pages = {};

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
    final bytes = await _pageBytes(page);
    final handle = _QvpPageHandle(
      pageNumber: page,
      page: _engine!.loadPage(bytes),
    );
    _pages[page] = handle;
    return handle;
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
  _QvpPageHandle({required this.pageNumber, required this.page});

  @override
  final int pageNumber;
  final QvpPage page;
  final List<int> _highlights = [];
  List<AyahRef>? _ayahs;
  QvpViewController? _controller;
  bool _scaleNormalized = false;

  QvpViewController get controller => _controller ??= QvpViewController();

  void _normalizeScale() {
    if (page.isDisposed) return;
    final layout = page.currentLayout;
    if (layout == null) {
      _scaleNormalized = false;
      return;
    }
    final ctl = controller;
    var minX = double.infinity;
    var maxX = -double.infinity;
    for (final word in page.words) {
      minX = math.min(minX, word.x0);
      maxX = math.max(maxX, word.x1);
    }
    final inkWidth = maxX > minX ? (maxX - minX) * layout.scale : 0.0;
    final factor = normalizeZoomFactor(
      lineSpacing: layout.lineSpacing,
      inkWidth: inkWidth,
      viewportWidth: ctl.viewport.width,
    );
    if (factor <= 1) return;
    final centerY = (layout.slots.first.$1 + layout.slots.last.$2) / 2;
    ctl.zoomBy(factor, around: Offset(ctl.viewport.width / 2, centerY));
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
    VoidCallback? onTap,
  }) {
    if (!_scaleNormalized) {
      _scaleNormalized = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _normalizeScale());
    }
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPressStart: (details) {
        final hit = hitTest(details.localPosition);
        if (hit != null) onAyahLongPress?.call(hit);
      },
      child: QvpPageView(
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
        onWordTap: (word, hit) => onTap?.call(),
        onDecorationTap: (decoration, hit) => onTap?.call(),
        onEmptyTap: () => onTap?.call(),
      ),
    );
  }

  @override
  AyahHit? hitTest(Offset localPosition) {
    final hit = page.hitTestView(localPosition.dx, localPosition.dy);
    final wordKey = hit?.wordKey;
    if (wordKey == null) return null;
    final key = AyahRef.tryKey(_ayahKeyOf(wordKey));
    if (key == null) return null;
    return AyahHit(ayah: AyahRef.parse(key), wordIndex: hit?.word);
  }

  @override
  void highlight(AyahRef ayah, {String color = '#D4A94E', int ms = 200}) {
    clearHighlights();
    final handle = page.highlight(
      T.ayah(ayah.surah, ayah.ayah),
      QvpHighlightStyle(mode: 'both', band: _bandColor(color), ms: ms),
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

  @override
  void dispose() {
    _highlights.clear();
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

  static String _bandColor(String color) {
    final hex = color.startsWith('#') ? color.substring(1) : color;
    if (hex.length == 6) return '#${hex}33';
    return color;
  }
}
