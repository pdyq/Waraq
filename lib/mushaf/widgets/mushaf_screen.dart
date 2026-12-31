import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'
    show ValueListenable, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:page_turn_animation/page_turn_animation.dart';

import '../../app/adaptive.dart';
import '../../app/app_icons.dart';
import '../../app/labels.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../audio/playback_range.dart';
import '../../audio/player_sheet.dart';
import '../../ayah/ayah_sheet.dart';
import '../../core/refs.dart';
import '../../data/highlights.dart';
import '../../data/settings.dart';
import '../../l10n/app_localizations.dart';
import '../engine/mushaf_engine.dart';
import '../spread_math.dart';
import 'chrome_overlay.dart';
import 'highlight_mode.dart';
import 'mushaf_page_slot.dart';

class MushafScreen extends ConsumerStatefulWidget {
  const MushafScreen({super.key});

  @override
  ConsumerState<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends ConsumerState<MushafScreen> {
  PageController? _pageController;
  bool? _pageControllerSpreadMode;
  PageTurnController? _turnController;
  bool? _turnSpreadMode;
  bool? _spreadMode;
  ChromeBarExtents? _barExtents;
  int _followSeq = 0;
  bool _guideStarted = false;
  bool _scrubberOpen = false;
  bool _prefetchedInitial = false;
  final Set<String> _prefetchedAyahs = {};
  final List<String> _prefetchQueue = [];
  bool _prefetchingAyahs = false;
  int? _jumpTarget;

  // Highlight drag state.
  AyahRef? _dragStartAyah;
  int? _dragStartWord;
  AyahRef? _dragEndAyah;
  int? _dragEndWord;
  int? _dragPage;
  bool _highlightHintShown = false;
  List<HighlightSpan>? _highlightSnapshot;

  // Immersive pinch state.
  final Map<int, Offset> _pointers = {};
  double? _pinchStartSpan;
  bool _pinchTriggered = false;
  bool _pinchActive = false;
  final ValueNotifier<bool> _pinchLock = ValueNotifier<bool>(false);
  int? _pinchStartPage;
  bool _systemUiHidden = false;

  // Hifz veil peek state.
  bool _veilPeeking = false;
  Timer? _tapTimer;
  bool _fancyTurning = false;
  bool _scrollSettling = false;
  bool _lastImmersiveActive = false;
  double? _lastPadTop;
  double? _lastPadBottom;
  bool? _frozenImmersiveActive;
  double? _frozenPadTop;
  double? _frozenPadBottom;
  int _tapSeq = 0;
  final Map<int, Offset> _pointerStarts = {};

  /// Breathing room between the text block and the chrome bars.
  static const double _chromeClearance = 8;

  @override
  void dispose() {
    _followSeq++;
    _tapTimer?.cancel();
    _pinchLock.dispose();
    _applySystemUi(false);
    super.dispose();
  }

  /// Single tap toggles chrome (after the double-tap window); a second tap
  /// within that window toggles immersive reading instead.
  void _registerPageTap() {
    _tapSeq++;
    if (_tapTimer != null) {
      _tapTimer!.cancel();
      _tapTimer = null;
      _toggleImmersiveByTap();
      return;
    }
    _tapTimer = Timer(const Duration(milliseconds: 200), () {
      _tapTimer = null;
      if (!mounted) return;
      if (ref.read(readerProvider).highlightMode) return;
      ref.read(readerProvider.notifier).toggleChrome();
    });
  }

  void _toggleImmersiveByTap() {
    final state = ref.read(readerProvider);
    if (state.highlightMode) return;
    HapticFeedback.mediumImpact();
    if (state.immersive && !state.chromeVisible) {
      ref.read(readerProvider.notifier).setImmersive(false);
    } else {
      ref.read(readerProvider.notifier).enterImmersive();
    }
  }

  Future<void> _applySystemUi(bool hidden) async {
    if (_systemUiHidden == hidden) return;
    _systemUiHidden = hidden;
    try {
      if (hidden) {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      } else {
        await SystemChrome.setEnabledSystemUIMode(
          SystemUiMode.manual,
          overlays: SystemUiOverlay.values,
        );
      }
    } on Object {
      // The platform may not support a mode; keep the page usable.
    }
  }

  void _onPointerDown(PointerDownEvent event) {
    _pointers[event.pointer] = event.localPosition;
    _pointerStarts[event.pointer] = event.localPosition;
    if (_pointers.length == 2) {
      final points = _pointers.values.toList(growable: false);
      _pinchStartSpan = (points[0] - points[1]).distance;
      _pinchTriggered = false;
      final reader = ref.read(readerProvider);
      final canPinch = !reader.highlightMode &&
          ref.read(rangePickProvider) == null;
      if (canPinch) {
        _pinchStartPage = reader.page;
        _pinchActive = true;
        // Stop the PageView from sliding under the two fingers while pinching.
        _pinchLock.value = true;
      }
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_pointers.containsKey(event.pointer)) return;
    _pointers[event.pointer] = event.localPosition;
    final startSpan = _pinchStartSpan;
    if (_pointers.length < 2 || startSpan == null || startSpan < 10 || _pinchTriggered) {
      return;
    }
    final reader = ref.read(readerProvider);
    if (reader.highlightMode ||
        ref.read(rangePickProvider) != null) {
      return;
    }
    final points = _pointers.values.take(2).toList(growable: false);
    final span = (points[0] - points[1]).distance;
    final ratio = span / startSpan;
    if (ratio >= 1.28 && !(reader.immersive && !reader.chromeVisible)) {
      _pinchTriggered = true;
      HapticFeedback.mediumImpact();
      // Pinch-out works with chrome on too: hide chrome and system bars.
      ref.read(readerProvider.notifier).enterImmersive();
    } else if (ratio <= 0.78 && reader.immersive) {
      _pinchTriggered = true;
      HapticFeedback.mediumImpact();
      ref.read(readerProvider.notifier).setImmersive(false);
    }
  }

  void _finishPointer(int pointer) {
    _pointers.remove(pointer);
    _pointerStarts.remove(pointer);
    if (_pointers.length >= 2) return;
    _pinchStartSpan = null;
    _pinchTriggered = false;
    if (!_pinchActive) return;
    _pinchActive = false;
    _pinchLock.value = false;
    final saved = _pinchStartPage;
    _pinchStartPage = null;
    if (saved == null) return;
    if (_isOffPage(saved)) _jumpToPageInstant(saved);
  }

  bool get _layoutFrozen => _fancyTurning || _scrollSettling;

  void _freezeLayout() {
    _frozenImmersiveActive = _lastImmersiveActive;
    _frozenPadTop = _lastPadTop;
    _frozenPadBottom = _lastPadBottom;
  }

  void _unfreezeLayout() {
    _frozenImmersiveActive = null;
    _frozenPadTop = null;
    _frozenPadBottom = null;
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void _onPointerUp(PointerUpEvent event) {
    final start = _pointerStarts[event.pointer];
    final settlingPageTurn =
        _fancyTurning && ref.read(settingsProvider).fancyPageTurn;
    if (start != null &&
        (settlingPageTurn || _scrollSettling) &&
        !_pinchActive &&
        _pointers.length == 1 &&
        (event.localPosition - start).distance <= 14 &&
        !ref.read(readerProvider).highlightMode) {
      // While a page turn or swipe settle owns the gesture, the page's own tap
      // handler cannot receive this tap. Queue it for the end of the frame so
      // it toggles chrome without double-firing if the page handled it.
      final seq = _tapSeq;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _tapSeq != seq) return;
        _registerPageTap();
      });
    }
    _finishPointer(event.pointer);
  }

  bool _isOffPage(int page) {
    final spread = _spreadMode == true;
    if (ref.read(settingsProvider).fancyPageTurn) {
      final controller = _turnController;
      return controller != null && controller.page != page - 1;
    }
    final controller = _pageController;
    if (controller == null || !controller.hasClients) return false;
    return (controller.page?.round() ?? controller.initialPage) !=
        _pageIndexFor(page, fancy: false, spread: spread);
  }

  void _onHighlightTap(AyahHit hit, int page) {
    final word = hit.ayahWord;
    if (word == null) return;
    final removed = ref.read(highlightsProvider.notifier).toggleWord(
          page: page,
          ayah: hit.ayah,
          word: word,
          color: activeHighlightColor(ref),
        );
    HapticFeedback.selectionClick();
    if (removed) HapticFeedback.lightImpact();
  }

  void _onHighlightDragStart(AyahHit hit, int page) {
    final word = hit.ayahWord;
    if (word == null) return;
    setState(() {
      _dragPage = page;
      _dragStartAyah = hit.ayah;
      _dragStartWord = word;
      _dragEndAyah = hit.ayah;
      _dragEndWord = word;
    });
    HapticFeedback.selectionClick();
  }

  void _onHighlightDragUpdate(AyahHit hit, int page) {
    if (_dragStartAyah == null) return;
    final word = hit.ayahWord;
    if (word == null) return;
    if (hit.ayah == _dragEndAyah && word == _dragEndWord) return;
    setState(() {
      _dragEndAyah = hit.ayah;
      _dragEndWord = word;
    });
    HapticFeedback.selectionClick();
  }

  void _onHighlightDragEnd(int page) {
    final startAyah = _dragStartAyah;
    final startWord = _dragStartWord;
    final endAyah = _dragEndAyah;
    final endWord = _dragEndWord;
    if (startAyah == null ||
        startWord == null ||
        endAyah == null ||
        endWord == null) {
      return;
    }
    ref.read(highlightsProvider.notifier).paintRange(
          page: _dragPage ?? page,
          startAyah: startAyah,
          startWord: startWord,
          endAyah: endAyah,
          endWord: endWord,
          color: activeHighlightColor(ref),
        );
    HapticFeedback.mediumImpact();
    setState(_clearDragState);
  }

  void _clearDragState() {
    _dragPage = null;
    _dragStartAyah = null;
    _dragStartWord = null;
    _dragEndAyah = null;
    _dragEndWord = null;
  }

  /// Green tick: keep the edits (already live) and leave highlight mode.
  void _saveHighlightMode() {
    setState(_clearDragState);
    _highlightSnapshot = null;
    ref.read(readerProvider.notifier).exitHighlightMode();
  }

  /// Red X: discard every edit made since entering highlight mode.
  void _cancelHighlightMode() {
    final snapshot = _highlightSnapshot;
    _highlightSnapshot = null;
    setState(_clearDragState);
    if (snapshot != null) {
      ref.read(highlightsProvider.notifier).restore(snapshot);
    }
    ref.read(readerProvider.notifier).exitHighlightMode();
  }

  List<HighlightSpan> _withDragPreview(
    List<HighlightSpan> saved,
    HighlightColor color,
  ) {
    final startAyah = _dragStartAyah;
    final endAyah = _dragEndAyah;
    final startWord = _dragStartWord;
    final endWord = _dragEndWord;
    if (startAyah == null ||
        endAyah == null ||
        startWord == null ||
        endWord == null) {
      return saved;
    }
    final range = normalizeHighlightSpan(
      startSurah: startAyah.surah,
      startAyah: startAyah.ayah,
      startWord: startWord,
      endSurah: endAyah.surah,
      endAyah: endAyah.ayah,
      endWord: endWord,
    );
    final preview = HighlightSpan(
      id: -1,
      page: _dragPage ?? ref.read(readerProvider).page,
      surah: range.surah,
      ayah: range.ayah,
      startWord: range.startWord,
      endSurah: range.endSurah,
      endAyah: range.endAyah,
      endWord: range.endWord,
      color: color,
      createdAt: 0,
    );
    return [
      for (final highlight in saved)
        if (!highlight.overlapsWords(
          range.surah,
          range.ayah,
          range.startWord,
          range.endSurah,
          range.endAyah,
          range.endWord,
        ))
          highlight,
      preview,
    ];
  }

  void _disengageFollow() {
    if (ref.read(playbackPositionProvider).valueOrNull == null) return;
    _followSeq++;
    if (ref.read(followPlaybackProvider)) {
      ref.read(followPlaybackProvider.notifier).state = false;
    }
  }

  Future<void> _followPlayback(PlaybackPosition position) async {
    final seq = ++_followSeq;
    final engine = ref.read(mushafEngineProvider);
    final int page;
    try {
      final word = position.word;
      page = word == null
          ? engine.atlas.pageOfAyah(position.ayah)
          : await engine.pageOfWord(position.ayah, word);
    } on StateError {
      return;
    }
    if (!mounted || seq != _followSeq) return;
    if (!ref.read(followPlaybackProvider)) return;
    final reader = ref.read(readerProvider);
    final spread = _spreadMode == true;
    final current = spread ? spreadIndexForPage(reader.page) : reader.page;
    final target = spread ? spreadIndexForPage(page) : page;
    if (target == current) return;
    ref.read(readerProvider.notifier).setPage(page);
    final fancy = ref.read(settingsProvider).fancyPageTurn;
    final index = _pageIndexFor(page, fancy: fancy, spread: spread);
    if (fancy) {
      _turnController?.jumpToPage(index);
    } else {
      final controller = _pageController;
      if (controller != null && controller.hasClients) {
        controller.jumpToPage(index);
      }
    }
  }

  /// Index the active turn view uses for [page]: a zero-based page for the
  /// fancy per-page view, or a spread index for the swipe view.
  int _pageIndexFor(int page, {required bool fancy, required bool spread}) {
    if (fancy) return page.clamp(1, kMadaniPageCount) - 1;
    return spread
        ? spreadIndexForPage(page)
        : page.clamp(1, kMadaniPageCount) - 1;
  }

  PageController _pageControllerFor(bool spreadMode, int page) {
    final existing = _pageController;
    if (existing != null && _pageControllerSpreadMode == spreadMode) {
      _spreadMode = spreadMode;
      return existing;
    }
    final controller = PageController(
      initialPage: _pageIndexFor(page, fancy: false, spread: spreadMode),
    );
    _pageController = controller;
    _pageControllerSpreadMode = spreadMode;
    _spreadMode = spreadMode;
    if (existing != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => existing.dispose());
    }
    return controller;
  }

  PageTurnController _turnControllerFor(bool spreadMode, int page) {
    final existing = _turnController;
    if (existing != null && _turnSpreadMode == spreadMode) {
      _spreadMode = spreadMode;
      return existing;
    }
    final controller = PageTurnController(initialPage: page - 1);
    _turnController = controller;
    _turnSpreadMode = spreadMode;
    _spreadMode = spreadMode;
    if (existing != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => existing.dispose());
    }
    return controller;
  }

  Future<void> _animateToPage(int page) async {
    final spread = _spreadMode == true;
    final fancy = ref.read(settingsProvider).fancyPageTurn;
    final index = _pageIndexFor(page, fancy: fancy, spread: spread);
    _jumpTarget = page;
    try {
      if (fancy) {
        final controller = _turnController;
        if (controller == null || !controller.isAttached) return;
        if (reduceMotionOf(context)) {
          controller.jumpToPage(index);
          return;
        }
        await controller.animateToPage(index);
      } else {
        final controller = _pageController;
        if (controller == null || !controller.hasClients) return;
        if (reduceMotionOf(context)) {
          controller.jumpToPage(index);
          return;
        }
        await controller.animateToPage(
          index,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
    } on StateError {
      // The view was not ready; the reader page is already updated.
    } finally {
      if (_jumpTarget == page) _jumpTarget = null;
    }
  }

  /// Jumps without a turn animation (chrome jumps, search/bookmark jumps).
  void _jumpToPageInstant(int page) {
    final spread = _spreadMode == true;
    final fancy = ref.read(settingsProvider).fancyPageTurn;
    final index = _pageIndexFor(page, fancy: fancy, spread: spread);
    _jumpTarget = page;
    try {
      if (fancy) {
        final controller = _turnController;
        if (controller == null || !controller.isAttached) return;
        controller.jumpToPage(index);
      } else {
        final controller = _pageController;
        if (controller == null || !controller.hasClients) return;
        controller.jumpToPage(index);
      }
    } on StateError {
      // The view was not ready; the reader page is already updated.
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_jumpTarget == page) _jumpTarget = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ready = ref.watch(mushafReadyProvider);
    final reader = ref.watch(readerProvider);
    final settings = ref.watch(settingsProvider);
    final rangePick = ref.watch(rangePickProvider);
    final savedHighlights = ref.watch(highlightsProvider);
    final activeHighlight = HighlightColorX.parse(settings.highlightColor);
    final highlights = _withDragPreview(savedHighlights, activeHighlight);
    final hideText = ref.watch(hideTextWhilePlayingProvider);
    final audioActive = ref.watch(playbackPositionProvider).valueOrNull != null;
    final l10n = AppLocalizations.of(context);
    final palette = paletteFor(settings.theme);
    final immersiveActive = reader.immersive && !reader.chromeVisible;
    final layoutImmersive = _layoutFrozen && _frozenImmersiveActive != null
        ? _frozenImmersiveActive!
        : immersiveActive;
    final topInset = immersiveActive ? 0.0 : MediaQuery.paddingOf(context).top;
    final media = MediaQuery.paddingOf(context);

    ref.listen<JumpRequest?>(jumpRequestProvider, (previous, next) {
      if (next == null) return;
      _disengageFollow();
      if (next.animate) {
        _animateToPage(next.page);
      } else {
        _jumpToPageInstant(next.page);
      }
      ref.read(jumpRequestProvider.notifier).state = null;
    });

    ref.listen<AsyncValue<PlaybackPosition?>>(
      playbackPositionProvider,
      (previous, next) {
        final position = next.valueOrNull;
        if (position == null) {
          _followSeq++;
          if (!ref.read(followPlaybackProvider)) {
            ref.read(followPlaybackProvider.notifier).state = true;
          }
          return;
        }
        if (ref.read(followPlaybackProvider)) {
          _followPlayback(position);
        }
      },
    );

    ref.listen<bool>(followPlaybackProvider, (previous, next) {
      if (!next) {
        _followSeq++;
        return;
      }
      final position = ref.read(playbackPositionProvider).valueOrNull;
      if (position != null) _followPlayback(position);
    });

    ref.listen<int>(readerProvider.select((state) => state.page), (
      previous,
      next,
    ) {
      final nearby = {next - 2, next - 1, next + 1, next + 2}
          .where((page) => page >= 1 && page <= kMadaniPageCount);
      ref.read(mushafEngineProvider).prefetch(nearby);
      _warmTajweed(nearby);
      _prefetchPageContent(next);
    });

    ref.listen<ReaderState>(readerProvider, (previous, next) {
      final hidden = next.immersive && !next.chromeVisible;
      if (previous == null ||
          previous.immersive != next.immersive ||
          previous.chromeVisible != next.chromeVisible) {
        _applySystemUi(hidden);
      }
      if (previous?.highlightMode != next.highlightMode) {
        if (next.highlightMode) {
          _highlightSnapshot = List<HighlightSpan>.of(
            ref.read(highlightsProvider),
          );
          if (!_highlightHintShown) {
            _highlightHintShown = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(l10n.highlightHint),
                  duration: const Duration(seconds: 3),
                  behavior: SnackBarBehavior.floating,
                  margin: EdgeInsets.fromLTRB(
                    16,
                    0,
                    16,
                    MediaQuery.paddingOf(context).bottom + 104,
                  ),
                ),
              );
            });
          }
        } else {
          _clearDragState();
        }
        if (_veilPeeking) setState(() => _veilPeeking = false);
      }
    });

    if (ready.hasValue) {
      _scheduleFirstRunPolish(reader.page);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _applySystemUi(immersiveActive);
    });

    return PopScope(
      canPop: !reader.highlightMode,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && ref.read(readerProvider).highlightMode) {
          _cancelHighlightMode();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: mushafSystemUiStyle(palette),
        child: Scaffold(
          backgroundColor: palette.paper,
          body: ready.when(
            loading: () => const _BootScreen(),
            error: (error, stack) => _BootError(error: error),
            data: (_) => SafeArea(
              top: !layoutImmersive,
              bottom: !layoutImmersive,
              left: !layoutImmersive,
              right: !layoutImmersive,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final spreadMode = useSpreadFor(
                    constraints.maxWidth,
                    constraints.maxHeight,
                  );
                  final fancy = settings.fancyPageTurn;
                  final turnController =
                      fancy ? _turnControllerFor(spreadMode, reader.page) : null;
                  final pageController =
                      fancy ? null : _pageControllerFor(spreadMode, reader.page);
                  final displayPages = spreadMode
                      ? pagesForSpreadIndex(reader.spreadIndex)
                      : [reader.page];
                  final bars = _barExtents ?? estimateChromeBarExtents(context);
                  final rawPadTop =
                      immersiveActive ? 0.0 : bars.top + _chromeClearance;
                  final rawPadBottom =
                      immersiveActive ? 0.0 : bars.bottom + _chromeClearance;
                  _lastImmersiveActive = immersiveActive;
                  _lastPadTop = rawPadTop;
                  _lastPadBottom = rawPadBottom;
                  final padTop = _layoutFrozen && _frozenPadTop != null
                      ? _frozenPadTop!
                      : rawPadTop;
                  final padBottom = _layoutFrozen && _frozenPadBottom != null
                      ? _frozenPadBottom!
                      : rawPadBottom;
                  final veilVisible = hideText &&
                      audioActive &&
                      !reader.highlightMode &&
                      rangePick == null;

                  /// The page to store when spread [spreadIndex] is shown:
                  /// keep the current page if it is already on that spread,
                  /// so jumping to an even page does not fall back to its odd
                  /// partner. A real turn moves to the spread's first page.
                  int pageForSpread(int spreadIndex) {
                    final current = ref.read(readerProvider).page;
                    return spreadIndexForPage(current) == spreadIndex
                        ? current
                        : firstPageOfSpreadIndex(spreadIndex);
                  }

                  void handlePageChanged(int page) {
                    if (_jumpTarget != null ||
                        _pinchActive ||
                        reader.highlightMode) {
                      return;
                    }
                    if (ref.read(readerProvider).page == page) return;
                    _disengageFollow();
                    if (!spreadMode) {
                      ref.read(readerProvider.notifier).clearAyah();
                    }
                    ref.read(readerProvider.notifier).setPage(page);
                  }

                  Widget buildSpread(
                    List<int> pages, {
                    bool stretchSingle = false,
                  }) {
                    return _SpreadView(
                      pages: pages,
                      stretchSingle: stretchSingle,
                      padTop: padTop,
                      padBottom: padBottom,
                      palette: palette,
                      settings: settings,
                      chromeVisible: reader.chromeVisible,
                      activeAyah: reader.activeAyah,
                      highlights: highlights,
                      highlightMode: reader.highlightMode,
                      onToggleChrome: () {
                        if (!ref.read(readerProvider).highlightMode) {
                          _registerPageTap();
                        }
                      },
                      onAyahLongPress: (hit) => _openAyah(hit),
                      onAyahTap: _onAyahTap,
                      onHighlightTap: _onHighlightTap,
                      onHighlightDragStart: _onHighlightDragStart,
                      onHighlightDragUpdate: _onHighlightDragUpdate,
                      onHighlightDragEnd: _onHighlightDragEnd,
                    );
                  }

                  return Stack(
                    fit: StackFit.expand,
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: Listener(
                          behavior: HitTestBehavior.translucent,
                          onPointerDown: _onPointerDown,
                          onPointerMove: _onPointerMove,
                          onPointerUp: _onPointerUp,
                          onPointerCancel: (event) =>
                              _finishPointer(event.pointer),
                          child: ValueListenableBuilder<bool>(
                            valueListenable: _pinchLock,
                            builder: (context, locked, _) {
                              if (fancy) {
                                return PageTurnView.builder(
                                  key: ValueKey(
                                    'mushaf-turn-${spreadMode ? 'book' : 'single'}',
                                  ),
                                  controller: turnController,
                                  edge: PageTurnEdge.right,
                                  layout: spreadMode
                                      ? const PageTurnLayout.book()
                                      : const PageTurnLayout.single(),
                                  duration: const Duration(milliseconds: 600),
                                  curve: Curves.easeOutCubic,
                                  style: PageTurnStyle(
                                    backgroundColor: palette.paper,
                                    shadowOpacity: 0.55,
                                    shadowBlurRadius: 16,
                                    curlIntensity: 1.05,
                                    segments: 80,
                                  ),
                                  drag: (reader.highlightMode || locked)
                                      ? null
                                      : const PageTurnDrag(
                                          freeEdgeGrip: 1,
                                          dragBoxFraction: 1,
                                        ),
                                  itemCount: kMadaniPageCount,
                                  onTurnStart: (details) {
                                    _fancyTurning = true;
                                    _freezeLayout();
                                    if (details.cause == PageTurnCause.drag) {
                                      _disengageFollow();
                                      ref
                                          .read(readerProvider.notifier)
                                          .clearAyah();
                                    }
                                  },
                                  onTurnEnd: (_) {
                                    _fancyTurning = false;
                                    _unfreezeLayout();
                                  },
                                  onPageChanged: (index) =>
                                      handlePageChanged(
                                        spreadMode
                                            ? pageForSpread(index ~/ 2)
                                            : index + 1,
                                      ),
                                  itemBuilder: (context, index) =>
                                      buildSpread(
                                        [index + 1],
                                        stretchSingle: spreadMode,
                                      ),
                                );
                              }
                              return NotificationListener<ScrollNotification>(
                                onNotification: (notification) {
                                  if (notification is ScrollStartNotification) {
                                    _scrollSettling = true;
                                    _freezeLayout();
                                    if (notification.dragDetails != null &&
                                        !reader.highlightMode) {
                                      _disengageFollow();
                                      ref
                                          .read(readerProvider.notifier)
                                          .clearAyah();
                                    }
                                  } else if (notification
                                      is ScrollEndNotification) {
                                    _scrollSettling = false;
                                    _unfreezeLayout();
                                  }
                                  return false;
                                },
                                child: PageView.builder(
                                  key: ValueKey(
                                    'mushaf-swipe-${spreadMode ? 'spread' : 'single'}',
                                  ),
                                  controller: pageController,
                                  reverse: true,
                                  physics: reader.highlightMode
                                      ? const NeverScrollableScrollPhysics()
                                      : _PinchLockPhysics(lock: _pinchLock),
                                  itemCount: spreadMode
                                      ? spreadCount()
                                      : kMadaniPageCount,
                                  onPageChanged: (index) =>
                                      handlePageChanged(
                                        spreadMode
                                            ? pageForSpread(index)
                                            : index + 1,
                                      ),
                                  itemBuilder: (context, index) => buildSpread(
                                    spreadMode
                                        ? pagesForSpreadIndex(index)
                                        : [index + 1],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      if (veilVisible)
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {},
                            onLongPressStart: (_) {
                              HapticFeedback.selectionClick();
                              setState(() => _veilPeeking = true);
                            },
                            onLongPressEnd: (_) {
                              if (_veilPeeking) {
                                setState(() => _veilPeeking = false);
                              }
                            },
                            onLongPressCancel: () {
                              if (_veilPeeking) {
                                setState(() => _veilPeeking = false);
                              }
                            },
                            child: AnimatedOpacity(
                              opacity: _veilPeeking ? 0 : 1,
                              duration: const Duration(milliseconds: 120),
                              child: ColoredBox(
                                color: palette.paper,
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        AppIcons.visibilityOff,
                                        size: 28,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant
                                            .withValues(alpha: 0.55),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        l10n.peekHint,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurfaceVariant
                                                  .withValues(alpha: 0.7),
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: ChromeOverlay(
                            palette: palette,
                            visible:
                                reader.chromeVisible && !reader.highlightMode,
                            pages: displayPages,
                            topInset: topInset,
                            onScrubberChanged: (open) {
                              if (_scrubberOpen != open) {
                                setState(() => _scrubberOpen = open);
                              }
                            },
                            onBarExtents: (extents) {
                              final current = _barExtents;
                              if (current != null &&
                                  (current.top - extents.top).abs() < 1.5 &&
                                  (current.bottom - extents.bottom).abs() <
                                      1.5) {
                                return;
                              }
                              setState(() => _barExtents = extents);
                            },
                          ),
                        ),
                      ),
                      if (reader.highlightMode) ...[
                        Positioned(
                          top: (immersiveActive ? media.top : 0) + 4,
                          right: (immersiveActive ? media.right : 0) + 8,
                          child: HighlightPenButton(
                            pages: displayPages,
                            floating: true,
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: (immersiveActive ? media.bottom : 0) + 16,
                          child: Center(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _HighlightSaveButton(
                                  label: l10n.highlightSave,
                                  onTap: _saveHighlightMode,
                                ),
                                const SizedBox(width: 18),
                                _HighlightExitButton(
                                  label: l10n.highlightExit,
                                  onTap: _cancelHighlightMode,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (rangePick != null && !reader.highlightMode)
                        Positioned(
                          left: 12,
                          right: 12,
                          top: 8,
                          child: _RangePickBanner(
                            pick: rangePick,
                            onCancel: _cancelRangePick,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Shows the one-time gesture guide and warms the pages next to the reader,
  /// so the first page turn does not wait for the engine.
  void _scheduleFirstRunPolish(int page) {
    if (!_prefetchedInitial) {
      _prefetchedInitial = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final nearby = {page - 2, page - 1, page + 1, page + 2}
            .where((candidate) =>
                candidate >= 1 && candidate <= kMadaniPageCount);
        ref.read(mushafEngineProvider).prefetch(nearby);
        _warmTajweed(nearby);
        _prefetchPageContent(page);
      });
    }
    if (!_guideStarted && !ref.read(settingsProvider).gestureHintsSeen) {
      _guideStarted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (ref.read(settingsProvider).gestureHintsSeen) return;
        if (mounted) context.push('/gesture-guide');
      });
    }
  }

  void _prefetchPageContent(int page) {
    if (!ref.read(qfClientProvider).isConfigured) return;
    final keys = ref.read(contentRepositoryProvider).ayahKeysOnPage(page);
    for (final key in keys) {
      if (_prefetchedAyahs.add(key)) _prefetchQueue.add(key);
    }
    unawaited(_pumpContentPrefetch());
  }

  Future<void> _pumpContentPrefetch() async {
    if (_prefetchingAyahs) return;
    _prefetchingAyahs = true;
    try {
      while (mounted && _prefetchQueue.isNotEmpty) {
        final key = _prefetchQueue.removeAt(0);
        final settings = ref.read(settingsProvider);
        try {
          await ref.read(contentRepositoryProvider).ayah(
                key,
                translationEdition: settings.translationEdition,
                tafsirEdition:
                    settings.tafsirEditionFor(settings.uiLanguage),
                language: settings.wordsLanguage,
              );
        } on Object {
          _prefetchedAyahs.remove(key);
          for (final pending in _prefetchQueue) {
            _prefetchedAyahs.remove(pending);
          }
          _prefetchQueue.clear();
          break;
        }
      }
    } finally {
      _prefetchingAyahs = false;
    }
  }

  void _warmTajweed(Iterable<int> pages) {
    final settings = ref.read(settingsProvider);
    if (!(settings.tajweedColors && settings.tajweedMushaf)) return;
    for (final page in pages) {
      ref.read(tajweedPageProvider(page));
    }
  }

  Future<void> _openAyah(AyahHit hit) async {
    final notifier = ref.read(readerProvider.notifier);
    notifier.hideChrome();
    notifier.selectAyah(hit.ayah);
    await showAyahSheet(context, ref, hit.ayah);
    if (!mounted) return;
    notifier.clearAyah();
  }

  Future<void> _onAyahTap(AyahHit hit) async {
    final pick = ref.read(rangePickProvider);
    if (pick != null) {
      await _confirmRangePick(hit, pick);
      return;
    }
    _registerPageTap();
  }

  Future<void> _confirmRangePick(AyahHit hit, RangePick pick) async {
    final l10n = AppLocalizations.of(context);
    final ayah = hit.ayah;
    final confirmed = await showAdaptiveConfirm(
      context,
      title: pick.target == RangePickTarget.start
          ? l10n.selectStartPrompt
          : l10n.selectEndPrompt,
      message: surahAyahMessage(context, ayah.surah, ayah.ayah),
      confirmLabel: l10n.confirm,
    );
    if (!confirmed || !mounted) return;
    final updated = pick.target == RangePickTarget.start
        ? pick.draft.withStart(ayah.surah, ayah.ayah)
        : pick.draft.withEnd(ayah.surah, ayah.ayah);
    ref.read(rangePickProvider.notifier).state = null;
    await showPlayerSheet(
      context,
      chapter: updated.fromSurah,
      startAyah: updated.fromAyah,
      initialRangeOpen: true,
      draft: updated,
    );
  }

  void _cancelRangePick() {
    final pick = ref.read(rangePickProvider);
    if (pick == null) return;
    ref.read(rangePickProvider.notifier).state = null;
    showPlayerSheet(
      context,
      chapter: pick.chapter,
      startAyah: pick.draft.fromAyah,
      initialRangeOpen: true,
      draft: pick.draft,
    );
  }
}

class _RangePickBanner extends StatelessWidget {
  const _RangePickBanner({required this.pick, required this.onCancel});

  final RangePick pick;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final message = pick.target == RangePickTarget.start
        ? l10n.tapAyahForStart
        : l10n.tapAyahForEnd;
    return Material(
      color: theme.colorScheme.surface,
      elevation: 3,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
        child: Row(
          children: [
            Icon(
              AppIcons.search,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodySmall,
                maxLines: 2,
              ),
            ),
            TextButton(
              onPressed: onCancel,
              child: Text(l10n.cancel),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpreadView extends StatelessWidget {
  const _SpreadView({
    required this.pages,
    this.stretchSingle = false,
    required this.padTop,
    required this.padBottom,
    required this.palette,
    required this.settings,
    required this.chromeVisible,
    required this.activeAyah,
    required this.onToggleChrome,
    required this.onAyahLongPress,
    required this.onAyahTap,
    this.highlights = const [],
    this.highlightMode = false,
    this.onHighlightTap,
    this.onHighlightDragStart,
    this.onHighlightDragUpdate,
    this.onHighlightDragEnd,
  });

  final List<int> pages;
  final bool stretchSingle;
  final double padTop;
  final double padBottom;
  final MushafPalette palette;
  final WaraqSettings settings;
  final bool chromeVisible;
  final AyahRef? activeAyah;
  final VoidCallback onToggleChrome;
  final ValueChanged<AyahHit> onAyahLongPress;
  final ValueChanged<AyahHit> onAyahTap;
  final List<HighlightSpan> highlights;
  final bool highlightMode;
  final void Function(AyahHit hit, int page)? onHighlightTap;
  final void Function(AyahHit hit, int page)? onHighlightDragStart;
  final void Function(AyahHit hit, int page)? onHighlightDragUpdate;
  final void Function(int page)? onHighlightDragEnd;

  @override
  Widget build(BuildContext context) {
    final isSpread = pages.length == 2;
    final spec = MushafViewSpec(
      padTop: padTop,
      padBottom: padBottom,
      padSide: 0,
      fillHeight: false,
      stretchWidth: (isSpread || stretchSingle) && settings.allowStretching,
      paper: palette.paper,
      ink: palette.ink,
    );

    Widget slot(int page) => RepaintBoundary(
          child: MushafPageSlot(
            page: page,
            spec: spec,
            activeAyah: activeAyah,
            showPageNumber:
                settings.alwaysShowPageNumber && !chromeVisible,
            palette: palette,
            onTap: onToggleChrome,
            onAyahLongPress: onAyahLongPress,
            onAyahTap: onAyahTap,
            highlights: [
              for (final highlight in highlights)
                if (highlight.page == page) highlight,
            ],
            highlightMode: highlightMode,
            onHighlightTap: onHighlightTap == null
                ? null
                : (hit) => onHighlightTap!(hit, page),
            onHighlightDragStart: onHighlightDragStart == null
                ? null
                : (hit) => onHighlightDragStart!(hit, page),
            onHighlightDragUpdate: onHighlightDragUpdate == null
                ? null
                : (hit) => onHighlightDragUpdate!(hit, page),
            onHighlightDragEnd: onHighlightDragEnd == null
                ? null
                : () => onHighlightDragEnd!(page),
          ),
        );

    if (!isSpread) {
      return Row(
        textDirection: TextDirection.rtl,
        children: [
          Expanded(child: slot(pages.first)),
          const SizedBox.shrink(),
        ],
      );
    }

    return Row(
      textDirection: TextDirection.rtl,
      children: [
        Expanded(child: slot(pages[0])),
        const _Gutter(),
        Expanded(child: slot(pages[1])),
      ],
    );
  }
}

class _Gutter extends StatelessWidget {
  const _Gutter();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(width: 2);
  }
}

class _BootScreen extends StatelessWidget {
  const _BootScreen();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SizedBox(
        width: 28,
        height: 28,
        child: CircularProgressIndicator(strokeWidth: 2.4),
      ),
    );
  }
}

class _BootError extends ConsumerWidget {
  const _BootError({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.bootErrorTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            '$error',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => ref.invalidate(mushafReadyProvider),
            child: Text(l10n.tryAgain),
          ),
        ],
      ),
    );
  }
}


class _HighlightExitButton extends StatelessWidget {
  const _HighlightExitButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: scheme.surface,
        shape: const CircleBorder(),
        elevation: 4,
        shadowColor: Colors.black.withValues(alpha: 0.35),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 52,
            height: 52,
            child: Icon(
              AppIcons.close,
              size: 26,
              color: const Color(0xFFD32F2F),
              semanticLabel: label,
            ),
          ),
        ),
      ),
    );
  }
}


class _HighlightSaveButton extends StatelessWidget {
  const _HighlightSaveButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: const Color(0xFF2E7D32),
        shape: const CircleBorder(),
        elevation: 4,
        shadowColor: Colors.black.withValues(alpha: 0.35),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 52,
            height: 52,
            child: Icon(
              AppIcons.check,
              size: 27,
              color: Colors.white,
              semanticLabel: label,
            ),
          ),
        ),
      ),
    );
  }
}


/// Locks the swipe view while a two-finger pinch is in progress so the mushaf
/// under the fingers stays still.
class _PinchLockPhysics extends ScrollPhysics {
  const _PinchLockPhysics({required this.lock, super.parent});

  final ValueListenable<bool> lock;

  @override
  _PinchLockPhysics applyTo(ScrollPhysics? ancestor) {
    return _PinchLockPhysics(lock: lock, parent: buildParent(ancestor));
  }

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    return lock.value ? 0.0 : super.applyPhysicsToUserOffset(position, offset);
  }
}
