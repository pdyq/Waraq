import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../ayah/tajweed_colors.dart';
import '../../app/theme.dart';
import '../../core/refs.dart';
import '../../l10n/app_localizations.dart';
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
    this.onAyahTap,
    this.activeAyah,
  });

  final int page;
  final MushafViewSpec spec;
  final MushafPalette palette;
  final bool showPageNumber;
  final VoidCallback onTap;
  final ValueChanged<AyahHit> onAyahLongPress;
  final ValueChanged<AyahHit>? onAyahTap;
  final AyahRef? activeAyah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final handle = ref.watch(pageHandleProvider(page));
    final playback = ref.watch(playbackPositionProvider).valueOrNull;
    final settings = ref.watch(settingsProvider);
    final tajweedOn = settings.tajweedColors && settings.tajweedMushaf;
    final tajweedMarkup = tajweedOn
        ? ref.watch(tajweedPageProvider(page)).valueOrNull
        : null;
    final tajweedColors = tajweedOn
        ? tajweedGroupColors(
            dark: Theme.of(context).brightness == Brightness.dark,
          )
        : null;
    return handle.when(
      loading: () => _PagePlaceholder(palette: palette),
      error: (error, stack) => _PageError(page: page, error: error),
      data: (value) => _PageBody(
        handle: value,
        spec: spec,
        palette: palette,
        activeAyah: activeAyah,
        playback: playback,
        tajweedMarkup: tajweedMarkup,
        tajweedColors: tajweedColors,
        showPageNumber: showPageNumber,
        onTap: onTap,
        onAyahLongPress: onAyahLongPress,
        onAyahTap: onAyahTap,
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
    required this.playback,
    required this.tajweedMarkup,
    required this.tajweedColors,
    required this.showPageNumber,
    required this.onTap,
    required this.onAyahLongPress,
    this.onAyahTap,
  });

  final MushafPageHandle handle;
  final MushafViewSpec spec;
  final MushafPalette palette;
  final AyahRef? activeAyah;
  final PlaybackPosition? playback;
  final Map<String, String>? tajweedMarkup;
  final Map<String, Color>? tajweedColors;
  final bool showPageNumber;
  final VoidCallback onTap;
  final ValueChanged<AyahHit> onAyahLongPress;
  final ValueChanged<AyahHit>? onAyahTap;

  @override
  State<_PageBody> createState() => _PageBodyState();
}

class _PageBodyState extends State<_PageBody> {
  Map<String, String>? _appliedMarkup;
  Map<String, Color>? _appliedColors;

  @override
  void initState() {
    super.initState();
    _syncHighlight();
    _syncTajweed();
  }

  @override
  void didUpdateWidget(covariant _PageBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.handle != widget.handle) {
      _appliedMarkup = null;
      _appliedColors = null;
    }
    if (oldWidget.activeAyah != widget.activeAyah ||
        oldWidget.playback != widget.playback ||
        oldWidget.handle != widget.handle) {
      _syncHighlight();
    }
    if (oldWidget.tajweedMarkup != widget.tajweedMarkup ||
        oldWidget.tajweedColors != widget.tajweedColors ||
        oldWidget.handle != widget.handle) {
      _syncTajweed();
    }
  }

  void _syncTajweed() {
    final markup = widget.tajweedMarkup;
    final colors = widget.tajweedColors;
    if (markup == null || colors == null) {
      if (_appliedMarkup != null || _appliedColors != null) {
        widget.handle.clearTajweed();
        _appliedMarkup = null;
        _appliedColors = null;
      }
      return;
    }
    if (identical(_appliedMarkup, markup) &&
        _appliedColors != null &&
        mapEquals(_appliedColors, colors)) {
      return;
    }
    widget.handle.applyTajweed(markup, colors);
    _appliedMarkup = markup;
    _appliedColors = Map<String, Color>.of(colors);
  }

  void _syncHighlight() {
    final selected = widget.activeAyah;
    if (selected != null) {
      if (widget.handle.ayahsOnPage.contains(selected)) {
        widget.handle.highlight(selected);
      } else {
        widget.handle.clearHighlights();
      }
      return;
    }
    final playback = widget.playback;
    if (playback == null ||
        !widget.handle.ayahsOnPage.contains(playback.ayah)) {
      widget.handle.clearHighlights();
      return;
    }
    final word = playback.word;
    if (word != null) {
      if (widget.handle.containsWord(playback.ayah, word)) {
        widget.handle.highlightWord(playback.ayah, word);
      } else {
        widget.handle.clearHighlights();
      }
    } else {
      widget.handle.highlight(playback.ayah);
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
      label: AppLocalizations.of(context)
          .mushafPageSemantics(widget.handle.pageNumber),
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: widget.handle.buildView(
                spec: widget.spec,
                onTap: widget.onTap,
                onAyahLongPress: widget.onAyahLongPress,
                onAyahTap: widget.onAyahTap,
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
              AppLocalizations.of(context).pageErrorTitle(page),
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
