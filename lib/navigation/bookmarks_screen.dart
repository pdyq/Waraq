import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/adaptive.dart';
import '../app/app_icons.dart';
import '../app/labels.dart';
import '../app/providers.dart';
import '../app/theme.dart';
import '../content/content_repository.dart';
import '../core/refs.dart';
import '../data/bookmarks.dart';
import '../data/highlights.dart';
import '../l10n/app_localizations.dart';
import '../mushaf/widgets/highlight_mode.dart';

class BookmarksScreen extends ConsumerWidget {
  const BookmarksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final bookmarks = ref.watch(bookmarksProvider);
    final highlights = ref.watch(highlightsProvider);

    return DefaultTabController(
      length: 2,
      child: AdaptiveScaffold(
        title: l10n.bookmarks,
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Material(
                color: Colors.transparent,
                child: TabBar(
                  tabs: [
                    Tab(text: l10n.bookmarks),
                    Tab(text: l10n.highlightsTab),
                  ],
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _BookmarksTab(bookmarks: bookmarks),
                  _HighlightsTab(highlights: highlights),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookmarksTab extends ConsumerWidget {
  const _BookmarksTab({required this.bookmarks});

  final List<Bookmark> bookmarks;

  void _open(BuildContext context, WidgetRef ref, Bookmark bookmark) {
    ref.read(readerProvider.notifier).setPage(bookmark.page);
    ref.read(readerProvider.notifier).selectAyah(bookmark.ref);
    ref.read(jumpRequestProvider.notifier).state = JumpRequest(bookmark.page);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final controller = ref.read(bookmarksProvider.notifier);

    if (bookmarks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(AppIcons.bookmark, size: 36, color: scheme.onSurfaceVariant),
              const SizedBox(height: 12),
              Text(
                l10n.noBookmarks,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final swipeLeft = Directionality.of(context) == TextDirection.rtl
        ? DismissDirection.startToEnd
        : DismissDirection.endToStart;
    final repository = ref.read(contentRepositoryProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
          child: Text(
            l10n.bookmarksHint,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            buildDefaultDragHandles: false,
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 28),
            itemCount: bookmarks.length,
            onReorder: controller.reorder,
            itemBuilder: (context, index) {
              final bookmark = bookmarks[index];
              final arabic = repository.ayahText(bookmark.key);
              return Dismissible(
                key: ValueKey('bookmark-${bookmark.key}'),
                direction: swipeLeft,
                background: Container(
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  alignment: AlignmentDirectional.centerEnd,
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    AppIcons.delete,
                    color: scheme.onErrorContainer,
                  ),
                ),
                confirmDismiss: (_) async {
                  final confirmed = await showAdaptiveConfirm(
                    context,
                    title: l10n.deleteBookmarkTitle,
                    message: surahAyahMessage(
                      context,
                      bookmark.surah,
                      bookmark.ayah,
                    ),
                    confirmLabel: l10n.delete,
                  );
                  return confirmed;
                },
                onDismissed: (_) => controller.remove(bookmark.key),
                child: ReorderableDelayedDragStartListener(
                  index: index,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Material(
                      color: scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        isThreeLine: true,
                        title: Text(
                          surahDisplayName(context, bookmark.surah),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${bookmark.surah}:${bookmark.ayah}'),
                            const SizedBox(height: 2),
                            Text('${l10n.page} ${bookmark.page}'),
                          ],
                        ),
                        trailing: SizedBox(
                          width: _previewWidth(context),
                          child: _ArabicFade(text: arabic),
                        ),
                        onTap: () => _open(context, ref, bookmark),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _HighlightsTab extends ConsumerWidget {
  const _HighlightsTab({required this.highlights});

  final List<HighlightSpan> highlights;

  void _open(BuildContext context, WidgetRef ref, HighlightSpan highlight) {
    ref.read(readerProvider.notifier).setPage(highlight.page);
    ref
        .read(readerProvider.notifier)
        .selectAyah(AyahRef(highlight.surah, highlight.ayah));
    ref.read(jumpRequestProvider.notifier).state = JumpRequest(highlight.page);
    Navigator.of(context).pop();
  }

  String _snippet(
    ContentRepository repository,
    HighlightSpan highlight,
  ) {
    final startText = repository.ayahText(highlight.ayahKey);
    if (startText.trim().isEmpty) return '';
    final startWords = startText.trim().split(RegExp(r'\s+'));
    if (!highlight.spansAyahs) {
      final start = (highlight.startWord - 1).clamp(0, startWords.length);
      final end = highlight.endWord.clamp(0, startWords.length);
      if (start >= end) return startText;
      return startWords.sublist(start, end).join(' ');
    }
    final endText = repository.ayahText(highlight.endAyahKey);
    if (endText.trim().isEmpty) return startText;
    final endWords = endText.trim().split(RegExp(r'\s+'));
    final first = startWords
        .sublist((highlight.startWord - 1).clamp(0, startWords.length))
        .join(' ');
    final last = endWords
        .sublist(0, highlight.endWord.clamp(0, endWords.length))
        .join(' ');
    return '$first $last'.trim();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final controller = ref.read(highlightsProvider.notifier);

    if (highlights.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(AppIcons.highlight, size: 36, color: scheme.onSurfaceVariant),
              const SizedBox(height: 12),
              Text(
                l10n.noHighlights,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.noHighlightsBody,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final swipeLeft = Directionality.of(context) == TextDirection.rtl
        ? DismissDirection.startToEnd
        : DismissDirection.endToStart;
    final repository = ref.read(contentRepositoryProvider);
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 28),
      itemCount: highlights.length,
      itemBuilder: (context, index) {
        final highlight = highlights[index];
        final ayahText = repository.ayahText(highlight.ayahKey);
        final snippet = _snippet(repository, highlight);
        return Dismissible(
          key: ValueKey('highlight-${highlight.id}'),
          direction: swipeLeft,
          background: Container(
            margin: const EdgeInsets.symmetric(vertical: 3),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            alignment: AlignmentDirectional.centerEnd,
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(AppIcons.delete, color: scheme.onErrorContainer),
          ),
          confirmDismiss: (_) async {
            final confirmed = await showAdaptiveConfirm(
              context,
              title: l10n.deleteHighlightTitle,
              message: surahAyahMessage(
                context,
                highlight.surah,
                highlight.ayah,
              ),
              confirmLabel: l10n.delete,
            );
            return confirmed;
          },
          onDismissed: (_) => controller.remove(highlight.id),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Material(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(14),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                isThreeLine: true,
                leading: Container(
                  width: 6,
                  height: 48,
                  decoration: BoxDecoration(
                    color: highlightSwatchColor(highlight.color),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                title: Text(
                  surahDisplayName(context, highlight.surah),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      highlight.spansAyahs
                          ? '${highlight.surah}:${highlight.ayah}–${highlight.endAyah}'
                          : '${highlight.surah}:${highlight.ayah}',
                    ),
                    const SizedBox(height: 2),
                    Text('${l10n.page} ${highlight.page}'),
                  ],
                ),
                trailing: SizedBox(
                  width: _previewWidth(context),
                  child: _ArabicFade(
                    text: snippet.isEmpty ? ayahText : snippet,
                  ),
                ),
                onTap: () => _open(context, ref, highlight),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Arabic ayah preview that fades out where it gets cut off. Arabic reads from
/// the right, so the text is anchored to the right edge and clipped with a
/// decreasing-opacity gradient on the left.
class _ArabicFade extends StatelessWidget {
  const _ArabicFade({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Same size formula as the Arabic ayah in the ayah sheet.
    final fontSize =
        (MediaQuery.sizeOf(context).width * 0.077).clamp(26.0, 40.0);
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => const LinearGradient(
        begin: Alignment.centerRight,
        end: Alignment.centerLeft,
        colors: [Colors.white, Colors.white, Colors.transparent],
        stops: [0.0, 0.88, 1.0],
      ).createShader(bounds),
      child: SizedBox(
        height: fontSize * 1.75,
        width: double.infinity,
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.centerRight,
            maxWidth: double.infinity,
            child: Text(
              text,
              maxLines: 1,
              softWrap: false,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: kQuranFontFamily,
                fontSize: fontSize,
                height: 1.55,
                color: scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

double _previewWidth(BuildContext context) =>
    (MediaQuery.sizeOf(context).width * 0.50).clamp(140.0, 260.0);
