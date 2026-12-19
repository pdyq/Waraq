import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

/// A highlighter marker icon (chisel tip + swiped stroke), used everywhere
/// the pen appears instead of a plain pencil.
class HighlightPenIcon extends StatelessWidget {
  const HighlightPenIcon({super.key, this.size = 22, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? IconTheme.of(context).color ?? Colors.black87;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _HighlightPenPainter(resolved)),
    );
  }
}

class _HighlightPenPainter extends CustomPainter {
  const _HighlightPenPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Marker barrel, tilted like it is held in the hand.
    final body = Path()
      ..moveTo(10.4, 2.2)
      ..lineTo(19.1, 6.3)
      ..lineTo(15.6, 13.9)
      ..lineTo(7.0, 9.7)
      ..close();
    canvas.drawPath(body, paint);

    // Cap seam.
    final seam = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    canvas.drawLine(const Offset(8.7, 6.0), const Offset(17.4, 10.1), seam);

    // Chisel tip.
    final tip = Path()
      ..moveTo(7.0, 9.7)
      ..lineTo(15.6, 13.9)
      ..lineTo(12.9, 19.6)
      ..lineTo(8.1, 19.3)
      ..close();
    canvas.drawPath(tip, Paint()..color = color.withValues(alpha: 0.72));

    // Highlight stroke under the marker.
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(4.0, 21.3), const Offset(13.0, 21.3), stroke);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HighlightPenPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Pen button used in the reader chrome (tap = enter highlight mode, hold =
/// open the palette) and floating in highlight mode (hold = open palette).
class HighlightPenButton extends ConsumerStatefulWidget {
  const HighlightPenButton({
    super.key,
    required this.pages,
    required this.onTap,
    this.floating = false,
    this.iconColor,
  });

  /// Currently visible page(s): used by "remove all highlights".
  final List<int> pages;
  final VoidCallback onTap;
  final bool floating;
  final Color? iconColor;

  @override
  ConsumerState<HighlightPenButton> createState() => _HighlightPenButtonState();
}

class _HighlightPenButtonState extends ConsumerState<HighlightPenButton> {
  OverlayEntry? _palette;
  final GlobalKey _anchorKey = GlobalKey();

  @override
  void dispose() {
    _closePalette();
    super.dispose();
  }

  void _closePalette() {
    _palette?.remove();
    _palette = null;
  }

  void _openPalette() {
    if (_palette != null) return;
    final anchorContext = _anchorKey.currentContext;
    final overlay = Overlay.of(context, rootOverlay: true);
    final box = anchorContext?.findRenderObject() as RenderBox?;
    final overlayBox = overlay.context.findRenderObject() as RenderBox?;
    if (box == null || overlayBox == null) return;
    HapticFeedback.mediumImpact();
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlayBox);
    final top = topLeft.dy + box.size.height + 6;
    final right = overlayBox.size.width - (topLeft.dx + box.size.width);
    _palette = OverlayEntry(
      builder: (_) => _HighlightPaletteOverlay(
        pages: widget.pages,
        top: top,
        right: right,
        onClose: _closePalette,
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
      label: l10n.highlight,
      onTap: widget.onTap,
      child: GestureDetector(
        key: _anchorKey,
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onLongPress: _openPalette,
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
    return widget.floating ? button : Tooltip(message: l10n.highlight, child: button);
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
  });

  final List<int> pages;
  final double top;
  final double right;
  final VoidCallback onClose;

  Future<void> _confirmTrash(
    BuildContext context,
    WidgetRef ref,
    int count,
  ) async {
    final l10n = AppLocalizations.of(context);
    final suffix = pages.length == 2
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
    ref.read(highlightsProvider.notifier).removeForPages(pages);
    HapticFeedback.mediumImpact();
    onClose();
  }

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
        icon: selected ? AppIcons.check : null,
        onTap: () {
          HapticFeedback.selectionClick();
          ref.read(settingsProvider.notifier).setHighlightColor(color);
          onClose();
        },
      );
    }

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onClose,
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
                      : () => _confirmTrash(context, ref, count),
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
