import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

import '../app/adaptive.dart';
import '../app/app_icons.dart';
import '../app/labels.dart';
import '../app/numerals.dart';
import '../app/providers.dart';
import '../app/theme.dart';
import '../core/refs.dart';
import '../data/bookmarks.dart';
import '../data/highlights.dart';
import '../l10n/app_localizations.dart';
import '../mushaf/widgets/highlight_mode.dart';

class BookmarksScreen extends ConsumerStatefulWidget {
  const BookmarksScreen({super.key});

  @override
  ConsumerState<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends ConsumerState<BookmarksScreen> {
  final ValueNotifier<int> _tab = ValueNotifier<int>(0);

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bookmarks = ref.watch(bookmarksProvider);
    final highlights = ref.watch(highlightsProvider);
    return AdaptiveScaffold(
      title: l10n.bookmarks,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: ListenableBuilder(
              listenable: _tab,
              builder: (context, _) => Row(
                children: [
                  Expanded(
                    child: FButton(
                      variant: _tab.value == 0
                          ? FButtonVariant.primary
                          : FButtonVariant.outline,
                      size: FButtonSizeVariant.sm,
                      onPress: () => _tab.value = 0,
                      child: Text(l10n.bookmarks),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FButton(
                      variant: _tab.value == 1
                          ? FButtonVariant.primary
                          : FButtonVariant.outline,
                      size: FButtonSizeVariant.sm,
                      onPress: () => _tab.value = 1,
                      child: Text(l10n.highlightsTab),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: _tab,
              builder: (context, _) => IndexedStack(
                index: _tab.value,
                children: [
                  _BookmarksTab(bookmarks: bookmarks),
                  _HighlightsTab(highlights: highlights),
                ],
              ),
            ),
          ),
        ],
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
                    child: _EntryRow(
                      title: surahDisplayName(context, bookmark.surah),
                      reference: localizeNumerals(
                        context,
                        '${bookmark.surah}:${bookmark.ayah}',
                      ),
                      pageLabel: localizeNumerals(
                        context,
                        l10n.pageLabel('${bookmark.page}'),
                      ),
                      preview: arabic,
                      onTap: () => _open(context, ref, bookmark),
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
        // Always preview the ayah itself, so single-word and multi-word
        // highlights read in context just like bookmarks.
        final ayahText = repository.ayahText(highlight.ayahKey);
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
            child: _EntryRow(
              leadingBar: Container(
                width: 6,
                height: 44,
                decoration: BoxDecoration(
                  color: highlightSwatchColor(highlight.color),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              title: surahDisplayName(context, highlight.surah),
              reference: localizeNumerals(
                context,
                '${highlight.surah}:${highlight.ayah}',
              ),
              pageLabel: localizeNumerals(
                context,
                l10n.pageLabel('${highlight.page}'),
              ),
              preview: ayahText,
              onTap: () => _open(context, ref, highlight),
            ),
          ),
        );
      },
    );
  }
}

/// Shared bookmark/highlight row: colour bar (highlights only), the three-line
/// reference block on the left, and the Arabic ayah preview on the right.
/// The left block gets the larger share so surah names and references are never
/// truncated to make room for the preview.
class _EntryRow extends StatelessWidget {
  const _EntryRow({
    required this.title,
    required this.reference,
    required this.pageLabel,
    required this.preview,
    required this.onTap,
    this.leadingBar,
  });

  final Widget? leadingBar;
  final String title;
  final String reference;
  final String pageLabel;
  final String preview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FTappable(
      onPress: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              if (leadingBar != null) ...[
                leadingBar!,
                const SizedBox(width: 8),
              ],
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      softWrap: true,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      reference,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: scheme.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      pageLabel,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: scheme.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 4,
                child: _ArabicFade(text: preview),
              ),
            ],
          ),
        ),
      ),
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
