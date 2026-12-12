import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/refs.dart';
import '../engine/mushaf_engine.dart';

class MushafPageSlot extends ConsumerWidget {
  const MushafPageSlot({
    super.key,
    required this.page,
    required this.spec,
    required this.palette,
    required this.showPageNumber,
    required this.onTap,
    required this.onAyahLongPress,
    this.activeAyah,
  });

  final int page;
  final MushafViewSpec spec;
  final MushafPalette palette;
  final bool showPageNumber;
  final VoidCallback onTap;
  final ValueChanged<AyahHit> onAyahLongPress;
  final AyahRef? activeAyah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final handle = ref.watch(pageHandleProvider(page));
    return handle.when(
      loading: () => _PagePlaceholder(palette: palette),
      error: (error, stack) => _PageError(page: page, error: error),
      data: (value) => _PageBody(
        handle: value,
        spec: spec,
        palette: palette,
        activeAyah: activeAyah,
        showPageNumber: showPageNumber,
        onTap: onTap,
        onAyahLongPress: onAyahLongPress,
      ),
    );
  }
}

class _PageBody extends StatefulWidget {
  const _PageBody({
    required this.handle,
    required this.spec,
    required this.palette,
    required this.activeAyah,
    required this.showPageNumber,
    required this.onTap,
    required this.onAyahLongPress,
  });

  final MushafPageHandle handle;
  final MushafViewSpec spec;
  final MushafPalette palette;
  final AyahRef? activeAyah;
  final bool showPageNumber;
  final VoidCallback onTap;
  final ValueChanged<AyahHit> onAyahLongPress;

  @override
  State<_PageBody> createState() => _PageBodyState();
}

class _PageBodyState extends State<_PageBody> {
  @override
  void initState() {
    super.initState();
    _syncHighlight();
  }

  @override
  void didUpdateWidget(covariant _PageBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeAyah != widget.activeAyah ||
        oldWidget.handle != widget.handle) {
      _syncHighlight();
    }
  }

  void _syncHighlight() {
    final ayah = widget.activeAyah;
    if (ayah == null) {
      widget.handle.clearHighlights();
      return;
    }
    if (widget.handle.ayahsOnPage.contains(ayah)) {
      widget.handle.highlight(ayah);
    } else {
      widget.handle.clearHighlights();
    }
  }

  @override
  Widget build(BuildContext context) {
    final numberBadge = widget.showPageNumber
        ? Positioned(
            bottom: 2,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: Text(
                  '${widget.handle.pageNumber}',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.4,
                    color: Color(_argb(widget.spec.ink)).withValues(alpha: 0.55),
                  ),
                ),
              ),
            ),
          )
        : const SizedBox.shrink();

    return Semantics(
      label: 'Mushaf page ${widget.handle.pageNumber}',
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: widget.handle.buildView(
                spec: widget.spec,
                onTap: widget.onTap,
                onAyahLongPress: widget.onAyahLongPress,
              ),
            ),
            numberBadge,
          ],
        ),
      ),
    );
  }

  static int _argb(String hex) {
    final cleaned = hex.replaceFirst('#', '');
    if (cleaned.length == 6) return int.parse('FF$cleaned', radix: 16);
    return int.parse(cleaned, radix: 16);
  }
}

class _PagePlaceholder extends StatelessWidget {
  const _PagePlaceholder({required this.palette});

  final MushafPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: palette.paper,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: Color(_PageBodyState._argb(palette.ink)).withValues(alpha: 0.06),
        ),
      ),
    );
  }
}

class _PageError extends StatelessWidget {
  const _PageError({required this.page, required this.error});

  final int page;
  final Object error;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Page $page could not be loaded.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 6),
            Text(
              '$error',
              textAlign: TextAlign.center,
              maxLines: 3,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
