import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/adaptive.dart';
import '../app/app_icons.dart';
import '../app/providers.dart';
import '../app/theme.dart';
import '../content/models.dart';
import '../core/quran_meta.dart';
import '../l10n/app_localizations.dart';
import 'download_manager.dart';

class DownloadsScreen extends ConsumerStatefulWidget {
  const DownloadsScreen({super.key});

  @override
  ConsumerState<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends ConsumerState<DownloadsScreen> {
  bool _downloadingAll = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final reciter = ref.watch(settingsProvider).reciter;
    final downloads = ref.watch(downloadsProvider);

    return AdaptiveScaffold(
      title: l10n.downloads,
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.allSurahs,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                FilledButton.icon(
                  onPressed: _downloadingAll ? null : () => _downloadAll(reciter),
                  icon: _downloadingAll
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(AppIcons.download, size: 18),
                  label: Text(l10n.downloadAll),
                ),
              ],
            ),
          ),
          for (final surah in kSurahs)
            _SurahTile(
              surah: surah,
              record: downloads.valueOrNull == null
                  ? null
                  : _recordFor(downloads.valueOrNull!, reciter, surah.number),
              onTap: () => _onTap(surah.number, reciter),
              onDelete: () => ref
                  .read(downloadManagerProvider)
                  .delete(reciter, surah.number),
            ),
        ],
      ),
    );
  }

  DownloadRecord? _recordFor(
    List<DownloadRecord> records,
    int reciter,
    int chapter,
  ) {
    for (final record in records) {
      if (record.reciter == reciter && record.chapter == chapter) return record;
    }
    return null;
  }

  Future<void> _onTap(int chapter, int reciter) async {
    final record = ref
        .read(downloadManagerProvider)
        .record(reciter, chapter);
    if (record == null) {
      await _enqueue(chapter, reciter);
    } else if (record.state == DownloadState.downloading ||
        record.state == DownloadState.queued) {
      ref.read(downloadManagerProvider).cancel(reciter, chapter);
    } else if (!record.isReady) {
      await _enqueue(chapter, reciter);
    }
  }

  Future<void> _enqueue(int chapter, int reciter) async {
    final manager = ref.read(downloadManagerProvider);
    try {
      final audio = await ref.read(qfClientProvider).chapterAudio(reciter, chapter);
      await manager.enqueue(
        reciter,
        chapter,
        audio.url,
        segments: audio.segments,
      );
    } on ContentUnavailable catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  Future<void> _downloadAll(int reciter) async {
    setState(() => _downloadingAll = true);
    final manager = ref.read(downloadManagerProvider);
    for (final surah in kSurahs) {
      final record = manager.record(reciter, surah.number);
      if (record?.isReady ?? false) continue;
      await _enqueue(surah.number, reciter);
      if (!mounted) return;
    }
    if (!mounted) return;
    setState(() => _downloadingAll = false);
  }
}

class _SurahTile extends StatelessWidget {
  const _SurahTile({
    required this.surah,
    required this.record,
    required this.onTap,
    required this.onDelete,
  });

  final SurahMeta surah;
  final DownloadRecord? record;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final current = record;

    Widget trailing;
    if (current == null) {
      trailing = Icon(
        AppIcons.download,
        size: 20,
        color: scheme.onSurfaceVariant,
      );
    } else if (current.isReady) {
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppIcons.checkCircle, size: 20, color: scheme.primary),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: onDelete,
            icon: const Icon(AppIcons.delete, size: 19),
          ),
        ],
      );
    } else if (current.state == DownloadState.failed) {
      trailing = Icon(AppIcons.refresh, size: 20, color: scheme.error);
    } else {
      trailing = SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(
          value: current.state == DownloadState.queued
              ? null
              : current.progress,
          strokeWidth: 2,
        ),
      );
    }

    return ListTile(
      onTap: onTap,
      leading: SizedBox(
        width: 34,
        child: Text(
          '${surah.number}',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
      title: Text(surah.latin),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                surah.arabic,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: kArabicFontFamily,
                  fontSize: 16,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${surah.ayahs} ${l10n.ayah.toLowerCase()}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (current != null &&
              (current.state == DownloadState.downloading ||
                  current.state == DownloadState.queued))
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: current.state == DownloadState.queued
                            ? null
                            : current.progress,
                        minHeight: 3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    current.state == DownloadState.queued
                        ? l10n.downloading
                        : '${(current.progress * 100).round()}% · '
                            '${_bytesLabel(current.bytes)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          if (current != null &&
              current.state == DownloadState.failed &&
              current.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                '${l10n.downloadFailed}: ${current.error}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.error,
                  fontSize: 11.5,
                ),
              ),
            ),
        ],
      ),
      trailing: trailing,
    );
  }

  static String _bytesLabel(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
