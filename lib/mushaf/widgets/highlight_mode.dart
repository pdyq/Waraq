import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/adaptive.dart';
import '../../app/app_icons.dart';
import '../../app/numerals.dart';
import '../../app/providers.dart';
import '../../data/highlights.dart';
import '../../l10n/app_localizations.dart';

/// Display colour of each fixed highlight swatch.
Color highlightSwatchColor(HighlightColor color) => switch (color) {
      HighlightColor.yellow => const Color(0xFFF2C94C),
      HighlightColor.red => const Color(0xFFEB6B66),
      HighlightColor.blue => const Color(0xFF5B9DF5),
    };

/// Active highlight colour from settings.
HighlightColor activeHighlightColor(WidgetRef ref) =>
    HighlightColorX.parse(ref.watch(settingsProvider).highlightColor);

/// The highlighter icon from Lucide (ISC), used everywhere the pen appears
/// instead of a plain pencil.
class HighlightPenIcon extends StatelessWidget {
  const HighlightPenIcon({super.key, this.size = 22, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? IconTheme.of(context).color ?? Colors.black87;
    return SvgPicture.asset(
      'assets/icons/highlighter.svg',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(resolved, BlendMode.srcIn),
    );
  }
}

/// Pen button used in the reader chrome and floating in highlight mode.
///
/// Tap opens the drop-down palette. Press-and-hold also opens it, and the same
/// held finger can slide onto one of the circles and release to pick it (the
/// same hold-and-release flow as the surah/juz jump controls).
class HighlightPenButton extends ConsumerStatefulWidget {
  const HighlightPenButton({
    super.key,
    required this.pages,
    this.floating = false,
    this.iconColor,
  });

  /// Currently visible page(s): used by "remove all highlights".
  final List<int> pages;
  final bool floating;
  final Color? iconColor;

  @override
  ConsumerState<HighlightPenButton> createState() => _HighlightPenButtonState();
}

class _HighlightPenButtonState extends ConsumerState<HighlightPenButton> {
  OverlayEntry? _palette;
  final GlobalKey _anchorKey = GlobalKey();
  final ValueNotifier<int?> _hoveredOption = ValueNotifier<int?>(null);
  RenderBox? _overlayBox;
  List<Rect> _optionRects = const [];
  bool _holding = false;
  Timer? _holdTimer;
  Offset? _downPosition;
  bool _movedTooFar = false;

  @override
  void dispose() {
    _holdTimer?.cancel();
    _closePalette();
    _hoveredOption.dispose();
    super.dispose();
  }

  void _onPointerDown(PointerDownEvent event) {
    _holdTimer?.cancel();
    _downPosition = event.position;
    _movedTooFar = false;
    _holdTimer = Timer(const Duration(milliseconds: 140), () {
      _holdTimer = null;
      _openHold(_downPosition ?? event.position);
    });
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (_holding) {
      _updateHoldHover(event.position);
      return;
    }
    final down = _downPosition;
    if (down != null && (event.position - down).distance > 12) {
      _movedTooFar = true;
      _holdTimer?.cancel();
      _holdTimer = null;
    }
  }

  void _onPointerUp(PointerUpEvent event) {
    _holdTimer?.cancel();
    _holdTimer = null;
    if (_holding) {
      _endHold();
    } else if (!_movedTooFar) {
      _openPalette();
    }
    _downPosition = null;
    _movedTooFar = false;
  }

  void _onPointerCancel(PointerCancelEvent event) {
    _holdTimer?.cancel();
    _holdTimer = null;
    if (_holding) _cancelHold();
    _downPosition = null;
    _movedTooFar = false;
  }

  void _closePalette() {
    _holding = false;
    _hoveredOption.value = null;
    _palette?.remove();
    _palette = null;
  }

  int _highlightCountOnPages() => ref
      .read(highlightsProvider)
      .where((highlight) => widget.pages.contains(highlight.page))
      .length;

  void _openPalette({bool strong = false}) {
    if (_palette != null) return;
    final anchorContext = _anchorKey.currentContext;
    final overlay = Overlay.of(context, rootOverlay: true);
    final box = anchorContext?.findRenderObject() as RenderBox?;
    final overlayBox = overlay.context.findRenderObject() as RenderBox?;
    if (box == null || overlayBox == null) return;
    if (strong) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlayBox);
    final top = topLeft.dy + box.size.height + 6;
    final right = overlayBox.size.width - (topLeft.dx + box.size.width);
    final left = overlayBox.size.width - right - 44;
    _overlayBox = overlayBox;
    _optionRects = [
      for (var i = 0; i < 4; i++) Rect.fromLTWH(left, top + i * 54, 44, 44),
    ];
    _hoveredOption.value = null;
    _palette = OverlayEntry(
      builder: (_) => _HighlightPaletteOverlay(
        pages: widget.pages,
        top: top,
        right: right,
        hoveredOption: _hoveredOption,
        onClose: _closePalette,
        onColorPicked: _pickColor,
        onTrash: (count) {
          _closePalette();
          _handleTrash(count);
        },
        onTrashEmpty: () {
          HapticFeedback.lightImpact();
          _closePalette();
        },
      ),
    );
    overlay.insert(_palette!);
  }

  void _pickColor(HighlightColor color) {
    HapticFeedback.selectionClick();
    ref.read(settingsProvider.notifier).setHighlightColor(color);
    _closePalette();
    if (!widget.floating) {
      // Choosing a colour from the reader chrome starts highlighting with
      // that colour; cancelling the menu leaves the reader as it is.
      ref.read(readerProvider.notifier).enterHighlightMode();
    }
  }

  Future<void> _handleTrash(int count) async {
    final l10n = AppLocalizations.of(context);
    final suffix = widget.pages.length == 2
        ? l10n.highlightSpreadSuffix
        : l10n.highlightPageSuffix;
    final confirmed = await showAdaptiveConfirm(
      context,
      title: l10n.highlightRemoveTitle,
      message: localizeNumerals(
        context,
        count == 1
            ? l10n.highlightRemoveBodyOne(count, suffix)
            : l10n.highlightRemoveBodyMany(count, suffix),
      ),
      confirmLabel: l10n.delete,
    );
    if (!confirmed) return;
    ref.read(highlightsProvider.notifier).removeForPages(widget.pages);
    HapticFeedback.mediumImpact();
  }

  void _openHold(Offset global) {
    _openPalette(strong: true);
    _holding = true;
    _updateHoldHover(global);
  }

  void _updateHoldHover(Offset global) {
    if (!_holding) return;
    final box = _overlayBox;
    if (box == null) return;
    final local = box.globalToLocal(global);
    int? next;
    for (var i = 0; i < _optionRects.length; i++) {
      if (_optionRects[i].contains(local)) {
        next = i;
        break;
      }
    }
    if (next == _hoveredOption.value) return;
    _hoveredOption.value = next;
    if (next != null) HapticFeedback.selectionClick();
  }

  void _endHold() {
    if (!_holding) return;
    final index = _hoveredOption.value;
    _holding = false;
    _closePalette();
    if (index == null) return;
    _activateOption(index);
  }

  void _cancelHold() {
    if (!_holding) return;
    _holding = false;
    _closePalette();
  }

  void _activateOption(int index) {
    if (index < 3) {
      HapticFeedback.mediumImpact();
      final color = HighlightColor.values[index];
      ref.read(settingsProvider.notifier).setHighlightColor(color);
      if (!widget.floating) {
        ref.read(readerProvider.notifier).enterHighlightMode();
      }
      return;
    }
    final count = _highlightCountOnPages();
    if (count == 0) {
      HapticFeedback.lightImpact();
      return;
    }
    HapticFeedback.mediumImpact();
    _handleTrash(count);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final active = activeHighlightColor(ref);
    final Widget icon = HighlightPenIcon(
      size: widget.floating ? 23 : 22,
      color: widget.floating
          ? Colors.black.withValues(alpha: 0.78)
          : (widget.iconColor ?? scheme.onSurface),
    );

    return Semantics(
      button: true,
      label: l10n.highlightOptions,
      onTap: () => _openPalette(),
      onLongPress: () => _openHold(const Offset(0, 0)),
      child: Listener(
        key: _anchorKey,
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: _onPointerUp,
        onPointerCancel: _onPointerCancel,
        child: widget.floating
            ? Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: highlightSwatchColor(active).withValues(alpha: 0.94),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: icon,
              )
            : SizedBox(
                width: 34,
                height: 34,
                child: Center(child: icon),
              ),
      ),
    );
  }
}

/// The drop-down palette: four separate circular buttons floating under the
/// pen, over a dim scrim. There is deliberately no background panel around
/// the circles themselves.
class _HighlightPaletteOverlay extends ConsumerWidget {
  const _HighlightPaletteOverlay({
    required this.pages,
    required this.top,
    required this.right,
    required this.hoveredOption,
    required this.onClose,
    required this.onColorPicked,
    required this.onTrash,
    required this.onTrashEmpty,
  });

  final List<int> pages;
  final double top;
  final double right;
  final ValueListenable<int?> hoveredOption;
  final VoidCallback onClose;
  final ValueChanged<HighlightColor> onColorPicked;
  final ValueChanged<int> onTrash;
  final VoidCallback onTrashEmpty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final active = activeHighlightColor(ref);
    final count = ref
        .watch(highlightsProvider)
        .where((highlight) => pages.contains(highlight.page))
        .length;

    return ValueListenableBuilder<int?>(
      valueListenable: hoveredOption,
      builder: (context, hovered, _) {
        Widget colorButton(HighlightColor color, String label, int index) {
          return _PaletteCircle(
            label: label,
            tooltip: label,
            background: highlightSwatchColor(color),
            foreground: Colors.black.withValues(alpha: 0.78),
            selected: color == active,
            hovered: hovered == index,
            icon: null,
            onTap: () => onColorPicked(color),
          );
        }

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onClose,
                child: ColoredBox(color: Colors.black.withValues(alpha: 0.34)),
              ),
            ),
            Positioned(
              top: top,
              right: right,
              child: Material(
                color: Colors.transparent,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    colorButton(HighlightColor.yellow, l10n.highlightYellow, 0),
                    const SizedBox(height: 10),
                    colorButton(HighlightColor.red, l10n.highlightRed, 1),
                    const SizedBox(height: 10),
                    colorButton(HighlightColor.blue, l10n.highlightBlue, 2),
                    const SizedBox(height: 10),
                    _PaletteCircle(
                      label: l10n.highlightRemovePage,
                      tooltip: pages.length == 2
                          ? localizeNumerals(
                              context,
                              l10n.highlightRemovePages(
                                '${pages.first}–${pages.last}',
                              ),
                            )
                          : l10n.highlightRemovePage,
                      background: scheme.surface,
                      foreground: count > 0
                          ? scheme.error
                          : scheme.onSurfaceVariant.withValues(alpha: 0.45),
                      selected: false,
                      hovered: hovered == 3,
                      icon: AppIcons.delete,
                      onTap: count == 0
                          ? onTrashEmpty
                          : () => onTrash(count),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PaletteCircle extends StatelessWidget {
  const _PaletteCircle({
    required this.label,
    required this.tooltip,
    required this.background,
    required this.foreground,
    required this.selected,
    required this.hovered,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String tooltip;
  final Color background;
  final Color foreground;
  final bool selected;
  final bool hovered;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Tooltip(
        message: tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedScale(
            scale: hovered ? 1.12 : 1,
            duration: const Duration(milliseconds: 120),
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: background,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.black.withValues(alpha: 0.08),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: hovered ? 0.32 : 0.18),
                    blurRadius: hovered ? 18 : 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: icon == null
                  ? null
                  : Icon(icon, size: 21, color: foreground),
            ),
          ),
        ),
      ),
    );
  }
}
