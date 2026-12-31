import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

import '../app/adaptive.dart';
import '../app/app_icons.dart';
import '../app/labels.dart';
import '../app/numerals.dart';
import '../app/providers.dart';
import '../app/theme.dart';
import '../audio/download_manager.dart';
import '../content/models.dart';
import '../core/quran_meta.dart';
import '../l10n/app_localizations.dart';

class DownloadsScreen extends ConsumerStatefulWidget {
  const DownloadsScreen({super.key});

  @override
  ConsumerState<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends ConsumerState<DownloadsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AdaptiveScaffold(
      title: l10n.downloads,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: ListenableBuilder(
              listenable: _tabs,
              builder: (context, _) => Row(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    Expanded(
                      child: FButton(
                        variant: _tabs.index == i
                            ? FButtonVariant.primary
                            : FButtonVariant.outline,
                        size: FButtonSizeVariant.sm,
                        onPress: () => _tabs.animateTo(i),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            [
                              l10n.translation,
                              l10n.tafsir,
                              l10n.recitation,
                            ][i],
                          ),
                        ),
                      ),
                    ),
                    if (i < 2) const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: const [
                _ContentDownloadTab(tafsir: false),
                _ContentDownloadTab(tafsir: true),
                _RecitationDownloadTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ContentDownloadTab extends ConsumerStatefulWidget {
  const _ContentDownloadTab({required this.tafsir});

  final bool tafsir;

  @override
  ConsumerState<_ContentDownloadTab> createState() =>
      _ContentDownloadTabState();
}

class _ContentDownloadTabState extends ConsumerState<_ContentDownloadTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final Map<int, bool> _downloaded = {};
  final Set<int> _active = {};
  final Set<int> _selected = {};
  bool _selecting = false;
  bool _downloadingAll = false;
  bool _cancelRequested = false;
  late int _edition;

  @override
  void initState() {
    super.initState();
    _edition = _currentEdition(ref.read(settingsProvider));
    _refreshStatus();
  }

  int _currentEdition(dynamic settings) => widget.tafsir
      ? settings.tafsirEditionFor(settings.uiLanguage)
      : settings.translationEdition;

  void _refreshStatus() {
    final repository = ref.read(contentRepositoryProvider);
    final Map<int, int> counts;
    if (widget.tafsir) {
      counts = repository.tafsirCountsBySurah(_edition);
    } else {
      counts = repository.translationCountsBySurah(_edition);
    }
    final result = <int, bool>{
      for (final surah in kSurahs)
        surah.number: (counts[surah.number] ?? 0) >= surah.ayahs,
    };
    if (!mounted) return;
    setState(() {
      _downloaded
        ..clear()
        ..addAll(result);
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final settings = ref.watch(settingsProvider);
    final edition = _currentEdition(settings);
    if (edition != _edition) {
      _edition = edition;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshStatus();
      });
    }
    final editions =
        ref.watch(editionsProvider(widget.tafsir ? 'tafsir' : 'translation'));
    final editionName = editions.valueOrNull
        ?.where((item) => item.id == edition)
        .map((item) => item.name)
        .firstOrNull;
    final title = widget.tafsir ? l10n.tafsir : l10n.translation;
    final header = editionName == null ? l10n.allSurahs : '$title · $editionName';
    final selectedCount = _selected.length;
    final canDelete = _selected.any((surah) => _downloaded[surah] ?? false);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              if (_selecting) ...[
                Expanded(
                  child: Text(
                    localizeNumerals(
                      context,
                      l10n.selectedCount(selectedCount),
                    ),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                IconButton(
                  tooltip: l10n.download,
                  onPressed: selectedCount == 0
                      ? null
                      : () => _actionSelected(_downloadSelected),
                  icon: const Icon(AppIcons.download),
                ),
                IconButton(
                  tooltip: l10n.delete,
                  onPressed: canDelete ? _deleteSelected : null,
                  icon: const Icon(AppIcons.delete),
                ),
                IconButton(
                  tooltip: l10n.close,
                  onPressed: _exitSelection,
                  icon: const Icon(AppIcons.close),
                ),
              ] else ...[
                Expanded(
                  child: Text(
                    header,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                FButton(
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  onPress: _downloadingAll ? null : _downloadAll,
                  prefix: _downloadingAll
                      ? const FCircularProgress(
                          size: FCircularProgressSizeVariant.sm,
                        )
                      : const Icon(FLucideIcons.download, size: 16),
                  child: Text(l10n.downloadAllContent),
                ),
              ],
            ],
          ),
        ),
        if (!_selecting)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                l10n.selectModeHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11.5,
                ),
              ),
            ),
          ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: kSurahs.length,
            itemBuilder: (context, index) {
              final surah = kSurahs[index];
              return _SurahRow(
                surah: surah,
                downloaded: _downloaded[surah.number] ?? false,
                active: _active.contains(surah.number),
                selecting: _selecting,
                selected: _selected.contains(surah.number),
                onLongPress: () => _startSelection(surah.number),
                onToggle: () => _toggleSelected(surah.number),
                onTap: () => _tapSurah(surah),
                onDelete: () => _deleteOne(surah.number),
              );
            },
          ),
        ),
      ],
    );
  }

  void _startSelection(int surah) {
    HapticFeedback.selectionClick();
    setState(() {
      _selecting = true;
      _selected.add(surah);
    });
  }

  void _toggleSelected(int surah) {
    setState(() {
      if (!_selected.remove(surah)) _selected.add(surah);
      if (_selected.isEmpty) _selecting = false;
    });
  }

  void _exitSelection() {
    setState(() {
      _selecting = false;
      _selected.clear();
    });
  }

  Future<void> _tapSurah(SurahMeta surah) async {
    if (_selecting) {
      _toggleSelected(surah.number);
      return;
    }
    if ((_downloaded[surah.number] ?? false) ||
        _active.contains(surah.number) ||
        _downloadingAll) {
      return;
    }
    await _downloadSurah(surah, batch: false);
  }

  Future<bool> _downloadSurah(SurahMeta surah, {required bool batch}) async {
    if ((_downloaded[surah.number] ?? false) ||
        _active.contains(surah.number)) {
      return true;
    }
    final settings = ref.read(settingsProvider);
    final repository = ref.read(contentRepositoryProvider);
    setState(() => _active.add(surah.number));
    try {
      if (widget.tafsir) {
        await repository.downloadTafsirSurah(
          surah.number,
          edition: _edition,
        );
      } else {
        await repository.downloadTranslationSurah(
          surah.number,
          edition: _edition,
          language: settings.wordsLanguage,
        );
      }
    } on Object catch (error) {
      if (mounted) {
        final message = error.toString().replaceFirst(
              RegExp(r'^[A-Za-z]+Exception:?\s*'),
              '',
            );
        _snack(message);
      }
      if (mounted) setState(() => _active.remove(surah.number));
      return false;
    }
    if (!mounted) return false;
    setState(() {
      _active.remove(surah.number);
      _downloaded[surah.number] = true;
    });
    if (!batch) {
      _snack(AppLocalizations.of(context).done);
    }
    return true;
  }

  Future<void> _downloadAll() async {
    if (_downloadingAll) return;
    setState(() {
      _downloadingAll = true;
      _cancelRequested = false;
    });
    var failed = false;
    var attempted = false;
    try {
      for (final surah in kSurahs) {
        if (!mounted) return;
        if (_cancelRequested) break;
        if (_downloaded[surah.number] ?? false) continue;
        attempted = true;
        final ok = await _downloadSurah(surah, batch: true);
        if (!ok) {
          failed = true;
          break;
        }
      }
    } finally {
      final cancelled = _cancelRequested;
      if (mounted) {
        setState(() {
          _downloadingAll = false;
          _cancelRequested = false;
        });
        _refreshStatus();
        if (!failed && !cancelled && mounted) {
          if (attempted) _snack(AppLocalizations.of(context).done);
        }
      }
    }
  }

  Future<void> _actionSelected(Future<void> Function() action) async {
    await action();
  }

  Future<void> _downloadSelected() async {
    final numbers = _selected.toList()..sort();
    final surahs = [
      for (final number in numbers) surahMeta(number),
    ];
    var failed = false;
    for (final surah in surahs) {
      if (!mounted) return;
      if (_downloaded[surah.number] ?? false) continue;
      final ok = await _downloadSurah(surah, batch: true);
      if (!ok) {
        failed = true;
        break;
      }
    }
    if (!mounted) return;
    if (!failed) {
      _exitSelection();
      _refreshStatus();
      _snack(AppLocalizations.of(context).done);
    }
  }

  Future<void> _deleteOne(int surah) async {
    final repository = ref.read(contentRepositoryProvider);
    if (widget.tafsir) {
      repository.deleteTafsirSurah(surah, _edition);
    } else {
      repository.deleteTranslationSurah(surah, _edition);
    }
    if (mounted) {
      setState(() => _downloaded[surah] = false);
      _refreshStatus();
    }
  }

  Future<void> _deleteSelected() async {
    final repository = ref.read(contentRepositoryProvider);
    final numbers = _selected.toList()..sort();
    for (final surah in numbers) {
      if (widget.tafsir) {
        repository.deleteTafsirSurah(surah, _edition);
      } else {
        repository.deleteTranslationSurah(surah, _edition);
      }
    }
    if (!mounted) return;
    _exitSelection();
    _refreshStatus();
    _snack(AppLocalizations.of(context).deleted);
  }

  void _snack(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(milliseconds: 1400),
        ),
      );
  }
}

class _RecitationDownloadTab extends ConsumerStatefulWidget {
  const _RecitationDownloadTab();

  @override
  ConsumerState<_RecitationDownloadTab> createState() =>
      _RecitationDownloadTabState();
}

class _RecitationDownloadTabState extends ConsumerState<_RecitationDownloadTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final Set<int> _selected = {};
  final Set<int> _pendingDone = {};
  bool _selecting = false;
  bool _downloadingAll = false;
  bool _checkingDone = false;
  late int _reciter;

  @override
  void initState() {
    super.initState();
    _reciter = ref.read(settingsProvider).reciter;
  }

  void _scheduleDoneCheck(List<DownloadRecord> records) {
    if (_pendingDone.isEmpty || _checkingDone) return;
    _checkingDone = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkingDone = false;
      if (!mounted || _pendingDone.isEmpty) return;
      final byChapter = {for (final record in records) record.chapter: record};
      final allReady = _pendingDone.every(
        (chapter) =>
            byChapter[chapter]?.reciter == _reciter &&
            (byChapter[chapter]?.isReady ?? false),
      );
      if (allReady) {
        setState(() => _pendingDone.clear());
        _snack(AppLocalizations.of(context).done);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final settings = ref.watch(settingsProvider);
    final reciter = settings.reciter;
    if (reciter != _reciter) {
      _reciter = reciter;
      _selected.clear();
      _selecting = false;
      _pendingDone.clear();
    }
    final reciters = ref.watch(recitersProvider).valueOrNull ?? kFallbackReciters;
    final reciterName = reciters
            .where((item) => item.id == reciter)
            .map((item) => item.name)
            .firstOrNull ??
        reciter.toString();
    final downloads = ref.watch(downloadsProvider);
    final records = downloads.valueOrNull ?? const <DownloadRecord>[];
    _scheduleDoneCheck(records);
    final byChapter = {
      for (final record in records)
        if (record.reciter == reciter) record.chapter: record,
    };
    final selectedCount = _selected.length;
    final canDelete = _selected.any((surah) => byChapter[surah] != null);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              if (_selecting) ...[
                Expanded(
                  child: Text(
                    localizeNumerals(
                      context,
                      l10n.selectedCount(selectedCount),
                    ),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                IconButton(
                  tooltip: l10n.download,
                  onPressed: selectedCount == 0
                      ? null
                      : _downloadSelected,
                  icon: const Icon(AppIcons.download),
                ),
                IconButton(
                  tooltip: l10n.delete,
                  onPressed: canDelete ? _deleteSelected : null,
                  icon: const Icon(AppIcons.delete),
                ),
                IconButton(
                  tooltip: l10n.close,
                  onPressed: _exitSelection,
                  icon: const Icon(AppIcons.close),
                ),
              ] else ...[
                Expanded(
                  child: Text(
                    '${l10n.reciter} · $reciterName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                FButton(
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  onPress: _downloadingAll
                      ? null
                      : () => _downloadAll(reciter),
                  prefix: _downloadingAll
                      ? const FCircularProgress(
                          size: FCircularProgressSizeVariant.sm,
                        )
                      : const Icon(FLucideIcons.download, size: 16),
                  child: Text(l10n.downloadAllContent),
                ),
              ],
            ],
          ),
        ),
        if (!_selecting)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                l10n.selectModeHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11.5,
                ),
              ),
            ),
          ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: kSurahs.length,
            itemBuilder: (context, index) {
              final surah = kSurahs[index];
              final record = byChapter[surah.number];
              return _RecitationSurahRow(
                surah: surah,
                record: record,
                selecting: _selecting,
                selected: _selected.contains(surah.number),
                onLongPress: () => _startSelection(surah.number),
                onToggle: () => _toggleSelected(surah.number),
                onTap: () => _tap(surah.number, reciter),
                onDelete: record == null
                    ? null
                    : () => _deleteOne(surah.number, reciter),
              );
            },
          ),
        ),
      ],
    );
  }

  void _startSelection(int surah) {
    HapticFeedback.selectionClick();
    setState(() {
      _selecting = true;
      _selected.add(surah);
    });
  }

  void _toggleSelected(int surah) {
    setState(() {
      if (!_selected.remove(surah)) _selected.add(surah);
      if (_selected.isEmpty) _selecting = false;
    });
  }

  void _exitSelection() {
    setState(() {
      _selecting = false;
      _selected.clear();
    });
  }

  Future<void> _tap(int chapter, int reciter) async {
    if (_selecting) {
      _toggleSelected(chapter);
      return;
    }
    final manager = ref.read(downloadManagerProvider);
    final record = manager.record(reciter, chapter);
    if (record == null ||
        record.state == DownloadState.failed ||
        record.state == DownloadState.paused) {
      await _enqueue(chapter, reciter);
    } else if (record.state == DownloadState.downloading ||
        record.state == DownloadState.queued) {
      manager.cancel(reciter, chapter);
      _pendingDone.remove(chapter);
    }
  }

  Future<bool> _enqueue(int chapter, int reciter) async {
    final manager = ref.read(downloadManagerProvider);
    try {
      final audio =
          await ref.read(qfClientProvider).chapterAudio(reciter, chapter);
      await manager.enqueue(
        reciter,
        chapter,
        audio.url,
        segments: audio.segments,
      );
      if (mounted) setState(() => _pendingDone.add(chapter));
      return true;
    } on Object catch (error) {
      if (mounted) {
        final message = error is ContentUnavailable
            ? error.message
            : error.toString().replaceFirst(
                  RegExp(r'^[A-Za-z]+Exception:?\s*'),
                  '',
                );
        _snack(message);
      }
      return false;
    }
  }

  Future<void> _downloadAll(int reciter) async {
    if (_downloadingAll) return;
    setState(() => _downloadingAll = true);
    final manager = ref.read(downloadManagerProvider);
    var failed = false;
    try {
      for (final surah in kSurahs) {
        if (!mounted) return;
        final record = manager.record(reciter, surah.number);
        if (record != null &&
            (record.isReady ||
                record.state == DownloadState.downloading ||
                record.state == DownloadState.queued)) {
          continue;
        }
        final ok = await _enqueue(surah.number, reciter);
        if (!ok) {
          failed = true;
          break;
        }
      }
    } finally {
      if (mounted) {
        setState(() => _downloadingAll = false);
        if (failed) _pendingDone.clear();
      }
    }
  }

  Future<void> _downloadSelected() async {
    final numbers = _selected.toList()..sort();
    final manager = ref.read(downloadManagerProvider);
    var failed = false;
    for (final chapter in numbers) {
      if (!mounted) return;
      final record = manager.record(_reciter, chapter);
      if (record != null &&
          (record.isReady ||
              record.state == DownloadState.downloading ||
              record.state == DownloadState.queued)) {
        continue;
      }
      final ok = await _enqueue(chapter, _reciter);
      if (!ok) {
        failed = true;
        break;
      }
    }
    if (!mounted) return;
    if (!failed) {
      final hadPending = _pendingDone.isNotEmpty;
      _exitSelection();
      if (!hadPending) _snack(AppLocalizations.of(context).done);
    }
  }

  Future<void> _deleteOne(int chapter, int reciter) async {
    await ref.read(downloadManagerProvider).delete(reciter, chapter);
    _pendingDone.remove(chapter);
  }

  Future<void> _deleteSelected() async {
    final numbers = _selected.toList()..sort();
    final manager = ref.read(downloadManagerProvider);
    for (final chapter in numbers) {
      await manager.delete(_reciter, chapter);
      _pendingDone.remove(chapter);
    }
    if (!mounted) return;
    _exitSelection();
    _snack(AppLocalizations.of(context).deleted);
  }

  void _snack(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(milliseconds: 1400),
        ),
      );
  }
}

class _SurahRow extends StatelessWidget {
  const _SurahRow({
    required this.surah,
    required this.downloaded,
    required this.active,
    required this.selecting,
    required this.selected,
    required this.onLongPress,
    required this.onToggle,
    required this.onTap,
    required this.onDelete,
  });

  final SurahMeta surah;
  final bool downloaded;
  final bool active;
  final bool selecting;
  final bool selected;
  final VoidCallback onLongPress;
  final VoidCallback onToggle;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = FTheme.of(context);
    final colors = theme.colors;
    final Widget suffix;
    if (active) {
      suffix = const FCircularProgress(size: FCircularProgressSizeVariant.sm);
    } else if (downloaded) {
      suffix = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(FLucideIcons.check, size: 18, color: colors.foreground),
          if (!selecting)
            FButton(
              variant: FButtonVariant.ghost,
              size: FButtonSizeVariant.sm,
              mainAxisSize: MainAxisSize.min,
              onPress: onDelete,
              child: const Icon(FLucideIcons.trash2, size: 16),
            ),
        ],
      );
    } else {
      suffix = Icon(FLucideIcons.download, size: 18, color: colors.mutedForeground);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: FTileGroup(
        children: [
          FTile(
            selected: selecting && selected,
            onPress: selecting ? onToggle : onTap,
            onLongPress: onLongPress,
            prefix: selecting
                ? FCheckbox(value: selected, onChange: (_) => onToggle())
                : SizedBox(
                    width: 28,
                    child: Text(
                      formatNumerals(context, surah.number),
                      textAlign: TextAlign.center,
                      style: theme.typography.body.xs.copyWith(
                        color: colors.mutedForeground,
                      ),
                    ),
                  ),
            title: Text(surahDisplayName(context, surah.number)),
            subtitle: Row(
              children: [
                if (!isArabicUi(context)) ...[
                  Text(
                    surah.arabic,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: kArabicFontFamily,
                      fontSize: 16,
                      color: colors.foreground,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  localizeNumerals(context, l10n.ayahCount(surah.ayahs)),
                  style: theme.typography.body.xs.copyWith(
                    color: colors.mutedForeground,
                  ),
                ),
              ],
            ),
            suffix: suffix,
          ),
        ],
      ),
    );
  }
}

class _RecitationSurahRow extends StatelessWidget {
  const _RecitationSurahRow({
    required this.surah,
    required this.record,
    required this.selecting,
    required this.selected,
    required this.onLongPress,
    required this.onToggle,
    required this.onTap,
    required this.onDelete,
  });

  final SurahMeta surah;
  final DownloadRecord? record;
  final bool selecting;
  final bool selected;
  final VoidCallback onLongPress;
  final VoidCallback onToggle;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = FTheme.of(context);
    final colors = theme.colors;
    final current = record;

    Widget suffix;
    if (current == null) {
      suffix = Icon(FLucideIcons.download, size: 18, color: colors.mutedForeground);
    } else if (current.isReady) {
      suffix = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(FLucideIcons.check, size: 18, color: colors.foreground),
          if (!selecting && onDelete != null)
            FButton(
              variant: FButtonVariant.ghost,
              size: FButtonSizeVariant.sm,
              mainAxisSize: MainAxisSize.min,
              onPress: onDelete,
              child: const Icon(FLucideIcons.trash2, size: 16),
            ),
        ],
      );
    } else if (current.state == DownloadState.failed) {
      suffix = Icon(FLucideIcons.circleAlert, size: 18, color: colors.error);
    } else if (current.state == DownloadState.paused) {
      suffix = Icon(FLucideIcons.play, size: 18, color: colors.foreground);
    } else {
      suffix = const FCircularProgress(size: FCircularProgressSizeVariant.sm);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: FTileGroup(
        children: [
          FTile(
            selected: selecting && selected,
            onPress: selecting ? onToggle : onTap,
            onLongPress: onLongPress,
            prefix: selecting
                ? FCheckbox(value: selected, onChange: (_) => onToggle())
                : SizedBox(
                    width: 28,
                    child: Text(
                      formatNumerals(context, surah.number),
                      textAlign: TextAlign.center,
                      style: theme.typography.body.xs.copyWith(
                        color: colors.mutedForeground,
                      ),
                    ),
                  ),
            title: Text(surahDisplayName(context, surah.number)),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (!isArabicUi(context)) ...[
                      Text(
                        surah.arabic,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: kArabicFontFamily,
                          fontSize: 16,
                          color: colors.foreground,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      localizeNumerals(context, l10n.ayahCount(surah.ayahs)),
                      style: theme.typography.body.xs.copyWith(
                        color: colors.mutedForeground,
                      ),
                    ),
                  ],
                ),
                if (current != null &&
                    (current.state == DownloadState.downloading ||
                        current.state == DownloadState.queued))
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        const Expanded(child: FProgress()),
                        const SizedBox(width: 8),
                        Text(
                          current.state == DownloadState.queued
                              ? l10n.downloading
                              : localizeNumerals(
                                  context,
                                  '${(current.progress * 100).round()}% · '
                                  '${_bytesLabel(current.bytes)}',
                                ),
                          style: theme.typography.body.xs.copyWith(
                            color: colors.mutedForeground,
                          ),
                        ),
                      ],
                    ),
                  )
                else if (current != null &&
                    current.state == DownloadState.failed)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      localizeNumerals(
                        context,
                        l10n.downloadFailedWith(current.error ?? ''),
                      ),
                      style: theme.typography.body.xs.copyWith(
                        color: colors.error,
                      ),
                    ),
                  ),
              ],
            ),
            suffix: suffix,
          ),
        ],
      ),
    );
  }
  static String _bytesLabel(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

}
