import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
  PageController? _controller;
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
  AyahRef? _dragAyah;
  int? _dragStartWord;
  int? _dragCurrentWord;
  bool _highlightHintShown = false;

  // Immersive pinch state.
  final Map<int, Offset> _pointers = {};
  double? _pinchStartSpan;
  bool _pinchTriggered = false;
  bool _pinchActive = false;
  int? _pinchStartPage;
  bool _systemUiHidden = false;

  // Hifz veil peek state.
  bool _veilPeeking = false;

  /// Breathing room between the text block and the chrome bars.
  static const double _chromeClearance = 8;

  @override
  void dispose() {
    _followSeq++;
    _controller?.dispose();
    _applySystemUi(false);
    super.dispose();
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
    if (_pointers.length == 2) {
      final points = _pointers.values.toList(growable: false);
      _pinchStartSpan = (points[0] - points[1]).distance;
      _pinchTriggered = false;
      final reader = ref.read(readerProvider);
      final canPinch = !reader.chromeVisible &&
          !reader.highlightMode &&
          ref.read(rangePickProvider) == null;
      if (canPinch) {
        _pinchStartPage = reader.page;
        setState(() => _pinchActive = true);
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
    if (reader.chromeVisible ||
        reader.highlightMode ||
        ref.read(rangePickProvider) != null) {
      return;
    }
    final points = _pointers.values.take(2).toList(growable: false);
    final span = (points[0] - points[1]).distance;
    final ratio = span / startSpan;
    if (ratio >= 1.28 && !reader.immersive) {
      _pinchTriggered = true;
      HapticFeedback.mediumImpact();
      ref.read(readerProvider.notifier).setImmersive(true);
    } else if (ratio <= 0.78 && reader.immersive) {
      _pinchTriggered = true;
      HapticFeedback.mediumImpact();
      ref.read(readerProvider.notifier).setImmersive(false);
    }
  }

  void _finishPointer(int pointer) {
    _pointers.remove(pointer);
    if (_pointers.length >= 2) return;
    _pinchStartSpan = null;
    _pinchTriggered = false;
    if (!_pinchActive) return;
    final saved = _pinchStartPage;
    if (saved != null) {
      // Two-finger movement can nudge the PageView; snap back to the page we
      // were on when the pinch began.
      _jumpToPageInstant(saved);
    }
    _pinchStartPage = null;
    if (mounted) setState(() => _pinchActive = false);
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
      _dragAyah = hit.ayah;
      _dragStartWord = word;
      _dragCurrentWord = word;
    });
    HapticFeedback.selectionClick();
  }

  void _onHighlightDragUpdate(AyahHit hit, int page) {
    if (_dragAyah == null) return;
    if (hit.ayah != _dragAyah) return; // 0.3.0: spans stay within one ayah.
    final word = hit.ayahWord;
    if (word == null || word == _dragCurrentWord) return;
    setState(() => _dragCurrentWord = word);
    HapticFeedback.selectionClick();
  }

  void _onHighlightDragEnd(int page) {
    final ayah = _dragAyah;
    final start = _dragStartWord;
    final end = _dragCurrentWord;
    if (ayah == null || start == null || end == null) return;
    final (from, to) = normalizedHighlightRange(start, end);
    ref.read(highlightsProvider.notifier).paintRange(
          page: page,
          ayah: ayah,
          a: from,
          b: to,
          color: activeHighlightColor(ref),
        );
    HapticFeedback.mediumImpact();
    setState(() {
      _dragAyah = null;
      _dragStartWord = null;
      _dragCurrentWord = null;
    });
  }

  void _exitHighlightMode() {
    setState(() {
      _dragAyah = null;
      _dragStartWord = null;
      _dragCurrentWord = null;
    });
    ref.read(readerProvider.notifier).exitHighlightMode();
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
    final currentIndex =
        spread ? spreadIndexForPage(reader.page) : reader.page - 1;
    final targetIndex = spread ? spreadIndexForPage(page) : page - 1;
    if (targetIndex == currentIndex) return;
    ref.read(readerProvider.notifier).setPage(page);
    final controller = _controller;
    if (controller != null && controller.hasClients) {
      controller.jumpToPage(targetIndex);
    }
  }

  PageController _controllerFor(bool spreadMode, int page) {
    final existing = _controller;
    if (existing != null && _spreadMode == spreadMode) return existing;
    final index = spreadMode ? spreadIndexForPage(page) : page - 1;
    final controller = PageController(initialPage: index);
    _spreadMode = spreadMode;
    _controller = controller;
    if (existing != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => existing.dispose());
    }
    return controller;
  }

  int _indexOf(int page) => _spreadMode == true
      ? spreadIndexForPage(page)
      : page.clamp(1, kMadaniPageCount) - 1;

  Future<void> _animateToPage(int page) async {
    final controller = _controller;
    if (controller == null || !controller.hasClients) return;
    _jumpTarget = page;
    try {
      if (reduceMotionOf(context)) {
        controller.jumpToPage(_indexOf(page));
        return;
      }
      await controller.animateToPage(
        _indexOf(page),
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } finally {
      if (_jumpTarget == page) _jumpTarget = null;
    }
  }

  /// Jumps without the turn animation: used by the chrome so the glass overlay
  /// is not repainting over a sliding page.
  void _jumpToPageInstant(int page) {
    final controller = _controller;
    if (controller == null || !controller.hasClients) return;
    _jumpTarget = page;
    controller.jumpToPage(_indexOf(page));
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
    final highlights = ref.watch(highlightsProvider);
    final hideText = ref.watch(hideTextWhilePlayingProvider);
    final audioActive = ref.watch(playbackPositionProvider).valueOrNull != null;
    final l10n = AppLocalizations.of(context);
    final palette = paletteFor(settings.theme);
    final immersiveActive = reader.immersive && !reader.chromeVisible;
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
          if (!_highlightHintShown) {
            _highlightHintShown = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(l10n.highlightHint),
                  duration: const Duration(seconds: 3),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            });
          }
        } else {
          _dragAyah = null;
          _dragStartWord = null;
          _dragCurrentWord = null;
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
          _exitHighlightMode();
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
              top: !immersiveActive,
              bottom: !immersiveActive,
              left: !immersiveActive,
              right: !immersiveActive,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final spreadMode = useSpreadFor(
                    constraints.maxWidth,
                    constraints.maxHeight,
                  );
                  final controller = _controllerFor(spreadMode, reader.page);
                  final displayPages = spreadMode
                      ? pagesForSpreadIndex(reader.spreadIndex)
                      : [reader.page];
                  final bars = _barExtents ?? estimateChromeBarExtents(context);
                  final padTop =
                      immersiveActive ? 0.0 : bars.top + _chromeClearance;
                  final padBottom =
                      immersiveActive ? 0.0 : bars.bottom + _chromeClearance;
                  final veilVisible = hideText &&
                      audioActive &&
                      !reader.highlightMode &&
                      rangePick == null;
                  return Stack(
                    fit: StackFit.expand,
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: Listener(
                          behavior: HitTestBehavior.translucent,
                          onPointerDown: _onPointerDown,
                          onPointerMove: _onPointerMove,
                          onPointerUp: (event) => _finishPointer(event.pointer),
                          onPointerCancel: (event) =>
                              _finishPointer(event.pointer),
                          child: NotificationListener<ScrollStartNotification>(
                            onNotification: (notification) {
                              if (notification.dragDetails != null &&
                                  !reader.highlightMode) {
                                _disengageFollow();
                                ref.read(readerProvider.notifier).clearAyah();
                              }
                              return false;
                            },
                            child: PageView.builder(
                              controller: controller,
                              reverse: true,
                              physics: reader.highlightMode
                                  ? const NeverScrollableScrollPhysics()
                                  : null,
                              itemCount: spreadMode
                                  ? spreadCount()
                                  : kMadaniPageCount,
                              onPageChanged: (index) {
                                if (_jumpTarget != null ||
                                    _pinchActive ||
                                    reader.highlightMode) {
                                  return;
                                }
                                final page = spreadMode
                                    ? firstPageOfSpreadIndex(index)
                                    : index + 1;
                                if (ref.read(readerProvider).page == page) {
                                  return;
                                }
                                _disengageFollow();
                                ref
                                    .read(readerProvider.notifier)
                                    .setPage(page);
                              },
                              itemBuilder: (context, index) {
                                final pages = spreadMode
                                    ? pagesForSpreadIndex(index)
                                    : [index + 1];
                                return _SpreadView(
                                  pages: pages,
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
                                      ref
                                          .read(readerProvider.notifier)
                                          .toggleChrome();
                                    }
                                  },
                                  onAyahLongPress: (hit) => _openAyah(hit),
                                  onAyahTap: _onAyahTap,
                                  onHighlightTap: _onHighlightTap,
                                  onHighlightDragStart: _onHighlightDragStart,
                                  onHighlightDragUpdate:
                                      _onHighlightDragUpdate,
                                  onHighlightDragEnd: _onHighlightDragEnd,
                                );
                              },
                            ),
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
                          left: 16 + media.left,
                          bottom: 16 + media.bottom,
                          child: _HighlightExitButton(
                            label: l10n.highlightExit,
                            onTap: _exitHighlightMode,
                          ),
                        ),
                        Positioned(
                          right: 16 + media.right,
                          bottom: 16 + media.bottom,
                          child: _HighlightPenButton(
                            color: activeHighlightColor(ref),
                            label: l10n.highlightOptions,
                            onLongPress: () => showHighlightOptions(
                              context,
                              ref,
                              displayPages,
                            ),
                          ),
                        ),
                        if (_dragAyah != null &&
                            _dragStartWord != null &&
                            _dragCurrentWord != null)
                          Positioned(
                            top: 12 + media.top,
                            left: 0,
                            right: 0,
                            child: Center(
                              child: _HighlightRangePill(
                                from: normalizedHighlightRange(
                                  _dragStartWord!,
                                  _dragCurrentWord!,
                                ).$1,
                                to: normalizedHighlightRange(
                                  _dragStartWord!,
                                  _dragCurrentWord!,
                                ).$2,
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
    final notifier = ref.read(readerProvider.notifier);
    notifier.clearAyah();
    final chromeVisible = ref.read(readerProvider).chromeVisible;
    if (chromeVisible) {
      notifier.hideChrome();
    } else {
      notifier.showChrome();
    }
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
      stretchWidth: isSpread && settings.allowStretching,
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

class _HighlightPenButton extends StatelessWidget {
  const _HighlightPenButton({
    required this.color,
    required this.label,
    required this.onLongPress,
  });

  final HighlightColor color;
  final String label;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      onLongPress: onLongPress,
      child: Tooltip(
        message: label,
        child: Material(
          color: highlightSwatchColor(color).withValues(alpha: 0.92),
          shape: const CircleBorder(),
          elevation: 4,
          shadowColor: Colors.black.withValues(alpha: 0.35),
          child: InkWell(
            customBorder: const CircleBorder(),
            onLongPress: onLongPress,
            onTap: () {},
            child: SizedBox(
              width: 52,
              height: 52,
              child: Icon(
                AppIcons.highlight,
                size: 25,
                color: Colors.black.withValues(alpha: 0.78),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HighlightRangePill extends StatelessWidget {
  const _HighlightRangePill({required this.from, required this.to});

  final int from;
  final int to;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: scheme.onSurface.withValues(alpha: 0.12)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Text(
        from == to ? '$from' : '$from–$to',
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
