import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/adaptive.dart';
import '../../app/app_icons.dart';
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

/// Pen button used in the reader chrome (tap = enter highlight mode, hold =
/// open the palette) and floating in highlight mode (hold = open palette).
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
  Timer? _holdTimer;

  @override
  void dispose() {
    _holdTimer?.cancel();
    _closePalette();
    super.dispose();
  }

  void _closePalette() {
    _palette?.remove();
    _palette = null;
  }

  void _onPointerDown(PointerDownEvent event) {
    _holdTimer?.cancel();
    _holdTimer = Timer(const Duration(milliseconds: 260), () {
      _holdTimer = null;
      _openPalette(strong: true);
    });
  }

  void _cancelHold() {
    _holdTimer?.cancel();
    _holdTimer = null;
  }

  Future<void> _handleTrash(int count) async {
    final l10n = AppLocalizations.of(context);
    final suffix = widget.pages.length == 2
        ? l10n.highlightSpreadSuffix
        : l10n.highlightPageSuffix;
    final confirmed = await showAdaptiveConfirm(
      context,
      title: l10n.highlightRemoveTitle,
      message: count == 1
          ? l10n.highlightRemoveBodyOne(count, suffix)
          : l10n.highlightRemoveBodyMany(count, suffix),
      confirmLabel: l10n.delete,
    );
    if (!confirmed) return;
    ref.read(highlightsProvider.notifier).removeForPages(widget.pages);
    HapticFeedback.mediumImpact();
  }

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
    _palette = OverlayEntry(
      builder: (_) => _HighlightPaletteOverlay(
        pages: widget.pages,
        top: top,
        right: right,
        onClose: _closePalette,
        onColorPicked: (color) {
          HapticFeedback.selectionClick();
          ref.read(settingsProvider.notifier).setHighlightColor(color);
          _closePalette();
          if (!widget.floating) {
            // Choosing a colour from the reader chrome starts highlighting
            // with that colour; cancelling the menu leaves the reader as is.
            ref.read(readerProvider.notifier).enterHighlightMode();
          }
        },
        onTrash: (count) {
          _closePalette();
          _handleTrash(count);
        },
      ),
    );
    overlay.insert(_palette!);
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
    final Widget button = Semantics(
      button: true,
      label: l10n.highlightOptions,
      onLongPress: () => _openPalette(strong: true),
      child: Listener(
        key: _anchorKey,
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onPointerDown,
        onPointerUp: (_) => _cancelHold(),
        onPointerCancel: (_) => _cancelHold(),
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
    return button;
  }
}

/// The drop-down palette: four separate circular buttons floating under the
/// pen. There is deliberately no background panel around them.
class _HighlightPaletteOverlay extends ConsumerWidget {
  const _HighlightPaletteOverlay({
    required this.pages,
    required this.top,
    required this.right,
    required this.onClose,
    required this.onColorPicked,
    required this.onTrash,
  });

  final List<int> pages;
  final double top;
  final double right;
  final VoidCallback onClose;
  final ValueChanged<HighlightColor> onColorPicked;
  final ValueChanged<int> onTrash;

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

    Widget colorButton(HighlightColor color, String label) {
      final selected = color == active;
      return _PaletteCircle(
        label: label,
        tooltip: label,
        background: highlightSwatchColor(color),
        foreground: Colors.black.withValues(alpha: 0.78),
        selected: selected,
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
                colorButton(HighlightColor.yellow, l10n.highlightYellow),
                const SizedBox(height: 10),
                colorButton(HighlightColor.red, l10n.highlightRed),
                const SizedBox(height: 10),
                colorButton(HighlightColor.blue, l10n.highlightBlue),
                const SizedBox(height: 10),
                _PaletteCircle(
                  label: l10n.highlightRemovePage,
                  tooltip: pages.length == 2
                      ? l10n.highlightRemovePages('${pages.first}–${pages.last}')
                      : l10n.highlightRemovePage,
                  background: scheme.surface,
                  foreground: count > 0
                      ? scheme.error
                      : scheme.onSurfaceVariant.withValues(alpha: 0.45),
                  selected: false,
                  icon: AppIcons.delete,
                  onTap: count == 0
                      ? () => HapticFeedback.lightImpact()
                      : () => onTrash(count),
                ),
              ],
            ),
          ),
        ),
      ],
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
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String tooltip;
  final Color background;
  final Color foreground;
  final bool selected;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Tooltip(
        message: tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: background,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected
                    ? scheme.onSurface.withValues(alpha: 0.55)
                    : Colors.black.withValues(alpha: 0.08),
                width: selected ? 2 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 12,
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
    );
  }
}
