import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/adaptive.dart';
import '../app/app_icons.dart';
import '../app/labels.dart';
import '../app/providers.dart';
import '../data/bookmarks.dart';
import '../l10n/app_localizations.dart';

class BookmarksScreen extends ConsumerWidget {
  const BookmarksScreen({super.key});

  void _open(BuildContext context, WidgetRef ref, Bookmark bookmark) {
    ref.read(readerProvider.notifier).setPage(bookmark.page);
    ref.read(readerProvider.notifier).selectAyah(bookmark.ref);
    ref.read(jumpRequestProvider.notifier).state = JumpRequest(bookmark.page);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final bookmarks = ref.watch(bookmarksProvider);
    final controller = ref.read(bookmarksProvider.notifier);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (bookmarks.isEmpty) {
      return AdaptiveScaffold(
        title: l10n.bookmarks,
        body: Center(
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
        ),
      );
    }

    final swipeLeft = Directionality.of(context) == TextDirection.rtl
        ? DismissDirection.startToEnd
        : DismissDirection.endToStart;
    return AdaptiveScaffold(
      title: l10n.bookmarks,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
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
                return Dismissible(
                  key: ValueKey('bookmark-${bookmark.key}'),
                  direction: swipeLeft,
                  background: Container(
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    alignment: Alignment.centerRight,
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
                          leading: Icon(
                            AppIcons.bookmarkFilled,
                            color: scheme.onSurfaceVariant,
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
      ),
    );
  }
}
