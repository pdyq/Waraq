import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/adaptive.dart';
import '../app/app_icons.dart';
import '../app/labels.dart';
import '../app/providers.dart';
import '../app/theme.dart';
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
                        leading: SizedBox(
                          width: 92,
                          child: _ArabicFade(text: arabic, fontSize: 19),
                        ),
                        title: Text(
                          surahDisplayName(context, bookmark.surah),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${l10n.ayah} ${bookmark.ayah} · '
                          '${l10n.page} ${bookmark.page}',
                        ),
                        trailing: Icon(
                          Icons.drag_handle_rounded,
                          color: scheme.onSurfaceVariant,
                          size: 21,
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

  String _words(HighlightSpan highlight, String ayahText) {
    if (ayahText.trim().isEmpty) return '';
    final words = ayahText.trim().split(RegExp(r'\s+'));
    final start = (highlight.startWord - 1).clamp(0, words.length);
    final end = highlight.endWord.clamp(0, words.length);
    if (start >= end) return ayahText;
    return words.sublist(start, end).join(' ');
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
        final snippet = _words(highlight, ayahText);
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
                leading: Container(
                  width: 6,
                  height: 42,
                  decoration: BoxDecoration(
                    color: highlightSwatchColor(highlight.color),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                title: Text(
                  '${surahDisplayName(context, highlight.surah)} · '
                  '${l10n.ayah} ${highlight.ayah}'
                  '${highlight.isRange ? ' · ${highlight.startWord}–${highlight.endWord}' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: _ArabicFade(
                  text: snippet.isEmpty ? ayahText : snippet,
                  fontSize: 17,
                  width: double.infinity,
                  alignment: AlignmentDirectional.centerStart,
                ),
                trailing: Icon(
                  AppIcons.chevronForward,
                  color: scheme.onSurfaceVariant,
                  size: 18,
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
/// the right, so the decreasing opacity sits on the left edge.
class _ArabicFade extends StatelessWidget {
  const _ArabicFade({
    required this.text,
    required this.fontSize,
    this.width,
    this.alignment = AlignmentDirectional.centerStart,
  });

  final String text;
  final double fontSize;
  final double? width;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: width,
      child: Align(
        alignment: alignment,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => const LinearGradient(
            begin: Alignment.centerRight,
            end: Alignment.centerLeft,
            colors: [Colors.white, Colors.white, Colors.transparent],
            stops: [0.0, 0.68, 1.0],
          ).createShader(bounds),
          child: Text(
            text,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.clip,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontFamily: kQuranFontFamily,
              fontSize: fontSize,
              height: 1.6,
              color: scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
