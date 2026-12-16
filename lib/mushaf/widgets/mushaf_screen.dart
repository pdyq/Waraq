import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/adaptive.dart';
import '../../app/app_icons.dart';
import '../../app/labels.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../audio/playback_range.dart';
import '../../audio/player_sheet.dart';
import '../../ayah/ayah_sheet.dart';
import '../../core/refs.dart';
import '../../data/settings.dart';
import '../../l10n/app_localizations.dart';
import '../engine/mushaf_engine.dart';
import '../spread_math.dart';
import 'chrome_overlay.dart';
import 'gesture_hint.dart';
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

  /// Breathing room between the text block and the chrome bars.
  static const double _chromeClearance = 8;

  @override
  void dispose() {
    _followSeq++;
    _controller?.dispose();
    super.dispose();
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
    final guide = ref.watch(gestureGuideProvider);
    final l10n = AppLocalizations.of(context);
    final palette = paletteFor(settings.theme);
    final topInset = MediaQuery.paddingOf(context).top;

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

    ref.listen<bool>(
      readerProvider.select((state) => state.chromeVisible),
      (previous, next) {
        if (next) {
          ref.read(gestureGuideProvider.notifier).reportControlsShown();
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

    if (ready.hasValue) {
      _scheduleFirstRunPolish(reader.page);
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: mushafSystemUiStyle(palette),
      child: Scaffold(
        backgroundColor: palette.paper,
        body: ready.when(
          loading: () => const _BootScreen(),
          error: (error, stack) => _BootError(error: error),
          data: (_) => SafeArea(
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
                final padTop = bars.top + _chromeClearance;
                final padBottom = bars.bottom + _chromeClearance;
                return Stack(
                  fit: StackFit.expand,
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: NotificationListener<ScrollStartNotification>(
                        onNotification: (notification) {
                          if (notification.dragDetails != null) {
                            _disengageFollow();
                            ref.read(readerProvider.notifier).clearAyah();
                          }
                          return false;
                        },
                        child: PageView.builder(
                        controller: controller,
                        reverse: true,
                        itemCount:
                            spreadMode ? spreadCount() : kMadaniPageCount,
                        onPageChanged: (index) {
                          // Ignore intermediate pages while a programmatic
                          // jump animates; otherwise the jump clears the
                          // search/bookmark highlight.
                          if (_jumpTarget != null) return;
                          final page = spreadMode
                              ? firstPageOfSpreadIndex(index)
                              : index + 1;
                          if (ref.read(readerProvider).page == page) {
                            // Programmatic jump to a pre-selected ayah: keep
                            // its search/bookmark highlight.
                            return;
                          }
                          _disengageFollow();
                          ref.read(readerProvider.notifier).setPage(page);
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
                            onToggleChrome: () =>
                                ref.read(readerProvider.notifier).toggleChrome(),
                            onAyahLongPress: (hit) => _openAyah(hit),
                            onAyahTap: _onAyahTap,
                          );
                        },
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: ChromeOverlay(
                          palette: palette,
                          visible: reader.chromeVisible,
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
                                (current.bottom - extents.bottom).abs() < 1.5) {
                              return;
                            }
                            setState(() => _barExtents = extents);
                          },
                        ),
                      ),
                    ),
                    if (rangePick != null)
                      Positioned(
                        left: 12,
                        right: 12,
                        top: 8,
                        child: _RangePickBanner(
                          pick: rangePick,
                          onCancel: _cancelRangePick,
                        ),
                      ),
                    if (guide.visible && guide.step != GuideStep.words)
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: (reader.chromeVisible ? bars.bottom : 0) +
                            (_scrubberOpen ? 112 : 16),
                        child: Center(
                          child: _guideBubble(
                            context,
                            l10n,
                            guide.step!,
                          ),
                        ),
                      ),
                  ],
                );
              },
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
        ref.read(gestureGuideProvider.notifier).start();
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

  Widget _guideBubble(
    BuildContext context,
    AppLocalizations l10n,
    GuideStep step,
  ) {
    final controller = ref.read(gestureGuideProvider.notifier);
    final (icon, title, detail, index) = switch (step) {
      GuideStep.controls => (
          AppIcons.tap,
          l10n.guideControls,
          l10n.guideControlsDetail,
          1,
        ),
      GuideStep.jump => (
          AppIcons.search,
          l10n.guideJump,
          l10n.guideJumpDetail,
          2,
        ),
      GuideStep.player => (
          AppIcons.playCircle,
          l10n.guidePlayer,
          l10n.guidePlayerDetail,
          3,
        ),
      GuideStep.ayah => (
          AppIcons.hold,
          l10n.guideAyah,
          l10n.guideAyahDetail,
          4,
        ),
      GuideStep.words => (
          AppIcons.words,
          l10n.guideWords,
          l10n.guideWordsDetail,
          5,
        ),
    };
    return GestureGuideBubble(
      icon: icon,
      title: title,
      detail: detail,
      step: index,
      total: 5,
      onNext: controller.next,
      onSkip: controller.skip,
      onTap: step == GuideStep.controls
          ? () => ref.read(readerProvider.notifier).toggleChrome()
          : null,
    );
  }

  Future<void> _openAyah(AyahHit hit) async {
    final guide = ref.read(gestureGuideProvider.notifier);
    guide.reportAyahOpened();
    final notifier = ref.read(readerProvider.notifier);
    notifier.hideChrome();
    notifier.selectAyah(hit.ayah);
    await showAyahSheet(context, ref, hit.ayah);
    if (!mounted) return;
    guide.reportAyahClosed();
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
