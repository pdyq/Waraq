import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoButton;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/adaptive.dart';
import '../../app/app_icons.dart';
import '../../app/glass.dart';
import '../../app/labels.dart';
import '../../app/numerals.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../audio/transport_pill.dart';
import '../../core/quran_meta.dart';
import '../../l10n/app_localizations.dart';
import '../spread_math.dart';
import 'highlight_mode.dart';
import 'page_scrubber.dart';

/// Height of the chrome bars measured in the mushaf layout's coordinate space
/// (inside the safe area), so the page can reserve exactly what the bars cover.
class ChromeBarExtents {
  const ChromeBarExtents({required this.top, required this.bottom});
  final double top;
  final double bottom;
}

/// Fallback bar extents used until the chrome has been measured. Derived from
/// the platform control sizes and the current text scale rather than a fixed
/// constant, so it tracks Android/iOS chrome and accessibility text sizes.
ChromeBarExtents estimateChromeBarExtents(BuildContext context) {
  final scaler = MediaQuery.textScalerOf(context);
  if (useCupertino) {
    // Top bar: compact title + juz pill (34 pt row); bottom bar: the
    // CupertinoButton action row (41 pt row). Taller text can grow either row.
    final topRow = math.max(34.0, scaler.scale(28.0));
    final bottomRow = math.max(41.0, scaler.scale(28.0));
    return ChromeBarExtents(top: topRow + 6, bottom: bottomRow + 7);
  }
  final row = math.max(48.0, scaler.scale(28.0));
  return ChromeBarExtents(top: row + 6, bottom: row + 7);
}

class ChromeOverlay extends ConsumerStatefulWidget {
  const ChromeOverlay({
    super.key,
    required this.palette,
    required this.visible,
    required this.pages,
    this.topInset = 0,
    this.onBarExtents,
    this.onScrubberChanged,
  });

  final MushafPalette palette;
  final bool visible;
  final List<int> pages;

  /// Status-bar height. The top bar paints its material up through this inset so
  /// the system status bar shares the bar's background instead of showing a
  /// seam of raw paper.
  final double topInset;

  /// Reports the measured chrome bar heights while the chrome is visible.
  final ValueChanged<ChromeBarExtents>? onBarExtents;

  /// Reports whether the page scrubber rail is open.
  final ValueChanged<bool>? onScrubberChanged;

  @override
  ConsumerState<ChromeOverlay> createState() => _ChromeOverlayState();
}

class _ChromeOverlayState extends ConsumerState<ChromeOverlay>
    with SingleTickerProviderStateMixin {
  bool _scrubbing = false;
  _PickerKind? _picker;
  ScrollController? _pickerController;

  // Press-and-hold jump: the same finger that holds the label keeps driving the
  // picker, so it is an inline panel rather than a dialog.
  _PickerKind? _holdKind;
  ScrollController? _holdController;
  GlobalKey _holdListKey = GlobalKey();
  int? _holdIndex;
  Offset? _holdFinger;
  bool _holdEntered = false;
  double _holdVelocity = 0;
  late final Ticker _holdTicker;
  Duration _holdLast = Duration.zero;

  final GlobalKey _overlayKey = GlobalKey();
  final GlobalKey _topBarKey = GlobalKey();
  final GlobalKey _bottomBarKey = GlobalKey();
  ChromeBarExtents? _lastReportedExtents;
  bool _measureScheduled = false;

  @override
  void initState() {
    super.initState();
    _holdTicker = createTicker(_onHoldTick);
  }

  @override
  void didUpdateWidget(covariant ChromeOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Turning the chrome off also dismisses any open jump UI, so it does not
    // reappear the next time the chrome is shown.
    if (!widget.visible) {
      _picker = null;
      if (_scrubbing) {
        _scrubbing = false;
        widget.onScrubberChanged?.call(false);
      }
      _finishHold();
    }
  }

  @override
  void dispose() {
    _holdTicker.dispose();
    _pickerController?.dispose();
    _holdController?.dispose();
    super.dispose();
  }

  void _scheduleMeasure() {
    if (_measureScheduled) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      _measureBars();
    });
  }

  void _measureBars() {
    if (!mounted || !widget.visible) return;
    final overlay = _overlayKey.currentContext?.findRenderObject() as RenderBox?;
    final top = _topBarKey.currentContext?.findRenderObject() as RenderBox?;
    final bottom =
        _bottomBarKey.currentContext?.findRenderObject() as RenderBox?;
    if (overlay == null || top == null || bottom == null) return;
    // The top bar is painted shifted up behind the status bar; its box is
    // measured in layout coordinates, so subtract that upward shift to get the
    // visible bottom edge inside the safe area.
    final topExtent = top.localToGlobal(
      Offset(0, top.size.height),
      ancestor: overlay,
    ).dy - widget.topInset;
    final bottomExtent =
        overlay.size.height - bottom.localToGlobal(Offset.zero, ancestor: overlay).dy;
    final extents = ChromeBarExtents(
      top: topExtent.clamp(0.0, overlay.size.height),
      bottom: bottomExtent.clamp(0.0, overlay.size.height),
    );
    final last = _lastReportedExtents;
    if (last != null &&
        (last.top - extents.top).abs() < 1.5 &&
        (last.bottom - extents.bottom).abs() < 1.5) {
      return;
    }
    _lastReportedExtents = extents;
    widget.onBarExtents?.call(extents);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pages = widget.pages;
    final info = ref.watch(pageInfoProvider(pages.first));
    final surah = info.surah == null ? null : surahMeta(info.surah!);
    final ink = _inkColor(widget.palette.ink);
    final textColor = ink.withValues(alpha: 0.9);
    if (widget.visible) _scheduleMeasure();

    return IgnorePointer(
      ignoring: !widget.visible,
      // Building the Liquid Glass only while the chrome is shown keeps the
      // BackdropFilter (and its blur pass) out of the tree entirely when hidden.
      child: widget.visible
          ? Stack(
              key: _overlayKey,
              children: [
                Column(
                  children: [
                _TopBarShell(
                  key: _topBarKey,
                  topInset: widget.topInset,
                  child: _topRow(
                    l10n: l10n,
                    info: info,
                    surah: surah,
                    textColor: textColor,
                    ink: ink,
                    large: false,
                  ),
                ),
                const Spacer(),
                if (_scrubbing)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    child: GlassSurface(
                      borderRadius: const BorderRadius.all(Radius.circular(18)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: RepaintBoundary(
                        child: SizedBox(
                          height: 88,
                          child: PageScrubber(
                            page: pages.first,
                            onCommit: _jumpToPage,
                            color: textColor,
                            min: 1,
                            max: kMadaniPageCount,
                            step: pages.length == 2 ? 2 : 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                _BottomBarShell(
                  key: _bottomBarKey,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Row(
                        children: [
                          Semantics(
                            button: true,
                            label: localizeNumerals(
                              context,
                              pages.length == 2
                                  ? l10n.pageRangeLabel(
                                      '${pages.first}',
                                      '${pages.last}',
                                    )
                                  : l10n.pageLabel('${pages.first}'),
                            ),
                            onTap: _toggleScrubber,
                            child: ExcludeSemantics(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: _toggleScrubber,
                                child: Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(8, 4, 6, 4),
                                  child: Text(
                                    localizeNumerals(
                                      context,
                                      pages.length == 2
                                          ? l10n.pageRangeLabel(
                                              '${pages.first}',
                                              '${pages.last}',
                                            )
                                          : l10n.pageLabel('${pages.first}'),
                                    ),
                                    style: TextStyle(
                                      color: textColor.withValues(alpha: 0.8),
                                      fontSize: 12.5,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const Spacer(),
                          _BarAction(
                            tooltip: l10n.search,
                            icon: AppIcons.search,
                            color: textColor,
                            onPressed: () {
                              ref.read(readerProvider.notifier).hideChrome();
                              GoRouter.of(context).push('/search');
                            },
                          ),
                          _BarAction(
                            tooltip: l10n.settings,
                            icon: AppIcons.settings,
                            color: textColor,
                            onPressed: () {
                              ref.read(readerProvider.notifier).hideChrome();
                              GoRouter.of(context).push('/settings');
                            },
                          ),
                        ],
                      ),
                      TransportPill(color: textColor),
                    ],
                  ),
                ),
              ],
            ),
                if (_picker != null) ..._pickerLayers(context, l10n, info),
                if (_holdKind != null)
                  _pickerPanel(context, l10n, info, hold: true),
              ],
            )
          : const SizedBox.shrink(),
    );
  }

  Widget _topRow({
    required AppLocalizations l10n,
    required PageInfo info,
    required SurahMeta? surah,
    required Color textColor,
    required Color ink,
    required bool large,
  }) {
    final title = surah == null
        ? const SizedBox.shrink()
        : _TopTitle(
            surah: surah,
            color: textColor,
            large: large,
            onTap: () => _openPicker(_PickerKind.surah, info.surah),
            onHoldStart: (position) =>
                _beginHold(_PickerKind.surah, info.surah, position),
            onHoldMove: _moveHold,
            onHoldEnd: _endHold,
            onHoldCancel: _cancelHold,
          );
    final juz = info.juz == null
        ? const SizedBox.shrink()
        : _JuzPill(
            label: localizeNumerals(context, l10n.juzLabel('${info.juz}')),
            color: textColor,
            border: ink,
            onTap: () => _openPicker(_PickerKind.juz, info.juz),
            onHoldStart: (position) =>
                _beginHold(_PickerKind.juz, info.juz, position),
            onHoldMove: _moveHold,
            onHoldEnd: _endHold,
            onHoldCancel: _cancelHold,
          );
    final bookmarksAction = _TopIconAction(
      tooltip: l10n.bookmarks,
      icon: AppIcons.bookmark,
      color: textColor,
      onPressed: () {
        ref.read(readerProvider.notifier).hideChrome();
        GoRouter.of(context).push('/bookmarks');
      },
    );
    final highlightAction = HighlightPenButton(
      pages: widget.pages,
      iconColor: textColor,
    );
    if (large) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        textDirection: TextDirection.ltr,
        children: [
          Expanded(child: title),
          juz,
          const SizedBox(width: 2),
          bookmarksAction,
          highlightAction,
        ],
      );
    }
    return Row(
      textDirection: TextDirection.ltr,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: title,
          ),
        ),
        juz,
        const SizedBox(width: 2),
        bookmarksAction,
        highlightAction,
      ],
    );
  }

  void _jumpToPage(int page) {
    final clamped = page.clamp(1, kMadaniPageCount);
    final target = widget.pages.length == 2
        ? firstPageOfSpreadIndex(spreadIndexForPage(clamped))
        : clamped;
    // Update the reader state before asking the PageView to jump; otherwise
    // no scroll callback fires and the top bar keeps showing the old page.
    ref.read(readerProvider.notifier).setPage(target);
    ref.read(jumpRequestProvider.notifier).state =
        JumpRequest(target, animate: false);
  }

  ({double width, double height}) _panelMetrics(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return (
      width: (size.width * 0.5).clamp(260.0, 320.0),
      height: (size.height * 0.62).clamp(360.0, 460.0),
    );
  }

  void _toggleScrubber() {
    _finishHold();
    setState(() {
      _picker = null;
      _scrubbing = !_scrubbing;
    });
    if (_scrubbing) {
    }
    widget.onScrubberChanged?.call(_scrubbing);
  }

  int _itemCount(_PickerKind kind) => kind == _PickerKind.surah ? 114 : 30;

  double _initialOffset(_PickerKind kind, int? current, double panelHeight) {
    const rowHeight = 44.0;
    final index = ((current ?? 1) - 1).clamp(0, _itemCount(kind) - 1);
    return (index * rowHeight - (panelHeight / 2 - rowHeight / 2))
        .clamp(0.0, index * rowHeight);
  }

  void _openPicker(_PickerKind kind, int? current) {
    final metrics = _panelMetrics(context);
    final old = _pickerController;
    _pickerController = ScrollController(
      initialScrollOffset: _initialOffset(kind, current, metrics.height),
    );
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
    _finishHold();
    final wasScrubbing = _scrubbing;
    setState(() {
      _scrubbing = false;
      _picker = kind;
    });
    if (wasScrubbing) widget.onScrubberChanged?.call(false);
  }

  void _closePicker() {
    if (_picker == null) return;
    setState(() => _picker = null);
  }

  /// Opens the picker on long-press, then keeps driving it from the same held
  /// finger until release.
  void _beginHold(_PickerKind kind, int? current, Offset global) {
    final metrics = _panelMetrics(context);
    final old = _holdController;
    _holdController = ScrollController(
      initialScrollOffset: _initialOffset(kind, current, metrics.height),
    );
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
    final wasScrubbing = _scrubbing;
    setState(() {
      _scrubbing = false;
      _picker = null;
      _holdKind = kind;
      _holdIndex = null;
      _holdFinger = null;
      _holdEntered = false;
      _holdListKey = GlobalKey();
    });
    if (wasScrubbing) widget.onScrubberChanged?.call(false);
    _holdVelocity = 0;
    _holdLast = Duration.zero;
    if (!_holdTicker.isActive) _holdTicker.start();
  }

  void _moveHold(Offset global) {
    _holdFinger = global;
    _updateHoldIndex(click: true);
  }

  void _endHold() {
    final kind = _holdKind;
    final index = _holdIndex;
    _finishHold();
    if (kind == null || index == null) return;
    _selectPickerRow(kind, index);
  }

  void _cancelHold() => _finishHold();

  void _finishHold() {
    if (_holdKind == null && !_holdTicker.isActive) return;
    if (_holdTicker.isActive) _holdTicker.stop();
    final old = _holdController;
    _holdController = null;
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
    _holdKind = null;
    _holdIndex = null;
    _holdFinger = null;
    _holdEntered = false;
    _holdVelocity = 0;
    if (mounted) setState(() {});
  }

  void _selectPickerRow(_PickerKind kind, int index) {
    HapticFeedback.mediumImpact();
    final atlas = ref.read(mushafEngineProvider).atlas;
    try {
      if (kind == _PickerKind.surah) {
        _jumpToPage(atlas.pageOfSurah(index + 1));
      } else {
        final pages = atlas.pagesOfJuz(index + 1);
        if (pages.isNotEmpty) _jumpToPage(pages.first);
      }
    } on StateError {
      // Atlas not ready; ignore.
    }
  }

  void _updateHoldIndex({bool click = false}) {
    final finger = _holdFinger;
    final controller = _holdController;
    final box = _holdListKey.currentContext?.findRenderObject() as RenderBox?;
    if (finger == null || controller == null || box == null) return;
    if (!controller.hasClients) return;
    final local = box.globalToLocal(finger);
    if (local.dx < 0 || local.dx > box.size.width) return;
    final inside = local.dy >= 0 && local.dy <= box.size.height;
    if (inside) _holdEntered = true;
    // Before the finger has entered the panel, sliding off the label must not
    // pre-select the first visible row.
    if (!inside && !_holdEntered) return;
    final dy = local.dy.clamp(0.0, box.size.height - 1);
    final index = ((dy + controller.offset - 4) / 44).floor();
    final count = _holdKind == null ? 0 : _itemCount(_holdKind!);
    final next = index >= 0 && index < count ? index : null;
    if (next == _holdIndex) return;
    setState(() => _holdIndex = next);
    if (click && next != null) HapticFeedback.selectionClick();
  }

  /// Keeps scrolling while the held finger rests near the panel's top or bottom
  /// edge, speeding up as it gets closer.
  void _onHoldTick(Duration elapsed) {
    final dt = _holdLast == Duration.zero
        ? 0.0
        : ((elapsed - _holdLast).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _holdLast = elapsed;
    final finger = _holdFinger;
    final controller = _holdController;
    final box = _holdListKey.currentContext?.findRenderObject() as RenderBox?;
    if (finger == null || controller == null || box == null) return;
    if (!controller.hasClients) return;
    final local = box.globalToLocal(finger);
    final height = box.size.height;
    if (local.dx < -40 || local.dx > box.size.width + 40) return;
    // Holding past either edge keeps scrolling at full speed, but only after the
    // finger has been inside the panel at least once.
    final inside = local.dy >= 0 && local.dy <= height;
    if (inside) _holdEntered = true;
    if (!inside && !_holdEntered) return;
    final dy = local.dy.clamp(0.0, height);
    const zone = 52.0;
    double target = 0;
    if (dy < zone) {
      final depth = 1 - dy / zone;
      target = -(140 + Curves.easeIn.transform(depth) * 1100);
    } else if (dy > height - zone) {
      final depth = 1 - (height - dy) / zone;
      target = 140 + Curves.easeIn.transform(depth) * 1100;
    }
    if (dt == 0) return;
    final blend = 1 - math.exp(-dt / 0.14);
    _holdVelocity += (target - _holdVelocity) * blend;
    if (_holdVelocity.abs() < 1 && target == 0) {
      _holdVelocity = 0;
      return;
    }
    final position = controller.position;
    final next = (position.pixels + _holdVelocity * dt)
        .clamp(0.0, position.maxScrollExtent);
    if (next == position.pixels) {
      _updateHoldIndex();
      return;
    }
    controller.jumpTo(next);
    _updateHoldIndex();
  }

  Widget _pickerPanel(
    BuildContext context,
    AppLocalizations l10n,
    PageInfo info, {
    required bool hold,
  }) {
    final kind = hold ? _holdKind : _picker;
    if (kind == null) return const SizedBox.shrink();
    final isSurah = kind == _PickerKind.surah;
    final current = isSurah ? info.surah : info.juz;
    final metrics = _panelMetrics(context);

    return Positioned.fill(
      child: IgnorePointer(
        ignoring: hold,
        child: SafeArea(
          child: Align(
            alignment: isSurah ? Alignment.topLeft : Alignment.topRight,
            child: Padding(
              padding: EdgeInsets.only(
                top: 58,
                left: isSurah ? 12 : 0,
                right: isSurah ? 0 : 12,
              ),
              child: GlassSurface(
                borderRadius: const BorderRadius.all(Radius.circular(20)),
                child: SizedBox(
                  width: metrics.width,
                  height: metrics.height,
                  child: Material(
                    type: MaterialType.transparency,
                    child: ListView.builder(
                      key: hold ? _holdListKey : null,
                      controller: hold ? _holdController : _pickerController,
                      physics: hold
                          ? const NeverScrollableScrollPhysics()
                          : null,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      itemExtent: 44,
                      itemCount: _itemCount(kind),
                      itemBuilder: (ctx, index) {
                        final hovered = hold && index == _holdIndex;
                        if (isSurah) {
                          final surah = surahMeta(index + 1);
                          final arabicUi = isArabicUi(ctx);
                          return _PickerRow(
                            leading: localizeNumerals(ctx, '${surah.number}'),
                            title: arabicUi ? surah.arabic : surah.latin,
                            arabic: arabicUi ? null : surah.arabic,
                            current: surah.number == current,
                            hovered: hovered,
                            onTap: () {
                              if (hold) return;
                              _closePicker();
                              _selectPickerRow(kind, index);
                            },
                          );
                        }
                        final juz = index + 1;
                        return _PickerRow(
                          leading: localizeNumerals(ctx, '$juz'),
                          title: localizeNumerals(ctx, l10n.juzLabel('$juz')),
                          current: juz == current,
                          hovered: hovered,
                          onTap: () {
                            if (hold) return;
                            _closePicker();
                            _selectPickerRow(kind, index);
                          },
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _pickerLayers(
    BuildContext context,
    AppLocalizations l10n,
    PageInfo info,
  ) {
    if (_picker == null) return const [];
    return [
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _closePicker,
        ),
      ),
      _pickerPanel(context, l10n, info, hold: false),
    ];
  }
}

enum _PickerKind { surah, juz }

const Duration _kHoldReleaseDelay = Duration(milliseconds: 250);

Map<Type, GestureRecognizerFactory> _holdReleaseGestures({
  required VoidCallback onTap,
  required ValueChanged<Offset> onHoldStart,
  required ValueChanged<Offset> onHoldMove,
  required VoidCallback onHoldEnd,
  required VoidCallback onHoldCancel,
}) {
  return {
    TapGestureRecognizer:
        GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
      TapGestureRecognizer.new,
      (instance) => instance.onTap = onTap,
    ),
    LongPressGestureRecognizer:
        GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
      () => LongPressGestureRecognizer(duration: _kHoldReleaseDelay),
      (instance) {
        instance.onLongPressStart =
            (details) => onHoldStart(details.globalPosition);
        instance.onLongPressMoveUpdate =
            (details) => onHoldMove(details.globalPosition);
        instance.onLongPressEnd = (_) => onHoldEnd();
        instance.onLongPressCancel = onHoldCancel;
      },
    ),
  };
}

class _TopTitle extends StatelessWidget {
  const _TopTitle({
    required this.surah,
    required this.color,
    required this.large,
    required this.onTap,
    required this.onHoldStart,
    required this.onHoldMove,
    required this.onHoldEnd,
    required this.onHoldCancel,
  });

  final SurahMeta surah;
  final Color color;
  final bool large;
  final VoidCallback onTap;
  final ValueChanged<Offset> onHoldStart;
  final ValueChanged<Offset> onHoldMove;
  final VoidCallback onHoldEnd;
  final VoidCallback onHoldCancel;

  @override
  Widget build(BuildContext context) {
    final arabicUi = isArabicUi(context);
    return Semantics(
      button: true,
      label: surahDisplayName(context, surah.number),
      onTap: onTap,
      child: ExcludeSemantics(
        child: RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: _holdReleaseGestures(
        onTap: onTap,
        onHoldStart: onHoldStart,
        onHoldMove: onHoldMove,
        onHoldEnd: onHoldEnd,
        onHoldCancel: onHoldCancel,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(6, large ? 4 : 2, 6, large ? 6 : 2),
        child: large
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    surah.arabic,
                    style: TextStyle(
                      fontFamily: kArabicFontFamily,
                      color: color,
                      fontSize: 27,
                      height: 1.05,
                    ),
                    textDirection: TextDirection.rtl,
                  ),
                  if (!arabicUi) ...[
                    const SizedBox(height: 1),
                    Text(
                      surah.latin,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: color.withValues(alpha: 0.65),
                        fontSize: 11,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ],
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                textDirection: TextDirection.ltr,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    surah.arabic,
                    style: TextStyle(
                      fontFamily: kArabicFontFamily,
                      color: color,
                      fontSize: 21,
                      height: 1.15,
                    ),
                    textDirection: TextDirection.rtl,
                  ),
                  if (!arabicUi) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        surah.latin,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: color.withValues(alpha: 0.7),
                          fontSize: 11,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
      ),
        ),
      ),
    );
  }
}

class _JuzPill extends StatelessWidget {
  const _JuzPill({
    required this.label,
    required this.color,
    required this.border,
    required this.onTap,
    required this.onHoldStart,
    required this.onHoldMove,
    required this.onHoldEnd,
    required this.onHoldCancel,
  });

  final String label;
  final Color color;
  final Color border;
  final VoidCallback onTap;
  final ValueChanged<Offset> onHoldStart;
  final ValueChanged<Offset> onHoldMove;
  final VoidCallback onHoldEnd;
  final VoidCallback onHoldCancel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: _holdReleaseGestures(
            onTap: onTap,
            onHoldStart: onHoldStart,
            onHoldMove: onHoldMove,
            onHoldEnd: onHoldEnd,
            onHoldCancel: onHoldCancel,
          ),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              border: Border.all(color: border.withValues(alpha: 0.3)),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              style: TextStyle(color: color, fontSize: 11.5),
            ),
          ),
        ),
      ),
    );
  }
}

class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.leading,
    required this.title,
    this.arabic,
    this.current = false,
    this.hovered = false,
    required this.onTap,
  });

  final String leading;
  final String title;
  final String? arabic;
  final bool current;
  final bool hovered;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = current || hovered;
    final foreground = active ? scheme.primary : scheme.onSurface;
    final tint = hovered
        ? scheme.primary.withValues(alpha: 0.16)
        : current
            ? scheme.primary.withValues(alpha: 0.09)
            : null;
    return CupertinoButton(
      padding: EdgeInsets.zero,
      pressedOpacity: 0.4,
      onPressed: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 6),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: tint == null
            ? null
            : BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(10),
              ),
        child: Row(
          children: [
            SizedBox(
              width: 30,
              child: Text(
                leading,
                style: TextStyle(
                  color: active ? scheme.primary : scheme.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: active ? FontWeight.w600 : null,
                ),
              ),
            ),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: foreground,
                  fontWeight: active ? FontWeight.w600 : null,
                ),
              ),
            ),
            if (arabic != null)
              Text(
                arabic!,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: kArabicFontFamily,
                  color: foreground,
                  fontSize: 17,
                ),
              ),
            if (current) ...[
              const SizedBox(width: 6),
              Icon(AppIcons.check, size: 16, color: scheme.primary),
            ],
          ],
        ),
      ),
    );
  }
}

class _BarAction extends StatelessWidget {
  const _BarAction({
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (useCupertino) {
      return Semantics(
        button: true,
        label: tooltip,
        onTap: onPressed,
        child: ExcludeSemantics(
          child: CupertinoButton(
            padding: const EdgeInsets.all(9),
            minSize: 38,
            pressedOpacity: 0.35,
            onPressed: onPressed,
            child: Icon(icon, color: color, size: 23),
          ),
        ),
      );
    }
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, color: color),
    );
  }
}

class _TopBarShell extends StatelessWidget {
  const _TopBarShell({super.key, required this.child, this.topInset = 0});

  final Widget child;
  final double topInset;

  @override
  Widget build(BuildContext context) {
    if (!useCupertino) {
      final scheme = Theme.of(context).colorScheme;
      final bar = Material(
        color: scheme.surfaceContainer,
        surfaceTintColor: scheme.surfaceTint,
        elevation: 1,
        child: Padding(
          padding: EdgeInsets.fromLTRB(8, 2 + topInset, 8, 4),
          child: child,
        ),
      );
      return topInset == 0
          ? bar
          : Transform.translate(offset: Offset(0, -topInset), child: bar);
    }
    final bar = GlassSurface(
      borderRadius: BorderRadius.zero,
      margin: EdgeInsets.zero,
      padding: EdgeInsets.zero,
      blur: 24,
      border: false,
      elevated: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(8, 2 + topInset, 8, 4),
        child: child,
      ),
    );
    return topInset == 0
        ? bar
        : Transform.translate(offset: Offset(0, -topInset), child: bar);
  }
}

class _BottomBarShell extends StatelessWidget {
  const _BottomBarShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!useCupertino) {
      final theme = Theme.of(context);
      return Material(
        color: theme.colorScheme.surfaceContainer,
        elevation: 3,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 3),
          child: child,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(21, 0, 21, 3),
      child: GlassSurface(
        borderRadius: const BorderRadius.all(Radius.circular(30)),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        blur: 24,
        border: true,
        elevated: true,
        margin: EdgeInsets.zero,
        child: child,
      ),
    );
  }
}

Color _inkColor(String hex) {
  final cleaned = hex.replaceFirst('#', '');
  final value = int.parse(cleaned, radix: 16);
  return Color(cleaned.length == 8 ? value : 0xFF000000 | value);
}

class _TopIconAction extends StatelessWidget {
  const _TopIconAction({
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (useCupertino) {
      return Semantics(
        button: true,
        label: tooltip,
        onTap: onPressed,
        child: ExcludeSemantics(
          child: CupertinoButton(
            padding: const EdgeInsets.all(6),
            minSize: 32,
            pressedOpacity: 0.35,
            onPressed: onPressed,
            child: Icon(icon, color: color, size: 21),
          ),
        ),
      );
    }
    return IconButton(
      tooltip: tooltip,
      padding: const EdgeInsets.all(6),
      constraints: const BoxConstraints.tightFor(width: 34, height: 34),
      iconSize: 21,
      color: color,
      onPressed: onPressed,
      icon: Icon(icon),
    );
  }
}
