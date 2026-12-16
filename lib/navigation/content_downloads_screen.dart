import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/adaptive.dart';
import '../app/app_icons.dart';
import '../app/providers.dart';
import '../app/theme.dart';
import '../core/quran_meta.dart';
import '../l10n/app_localizations.dart';

class ContentDownloadsScreen extends ConsumerStatefulWidget {
  const ContentDownloadsScreen({super.key});

  @override
  ConsumerState<ContentDownloadsScreen> createState() =>
      _ContentDownloadsScreenState();
}

class _ContentDownloadsScreenState
    extends ConsumerState<ContentDownloadsScreen> {
  final Map<int, bool> _downloaded = {};
  final Map<int, double> _progress = {};
  final Set<int> _active = {};
  bool _downloadingAll = false;
  bool _cancelRequested = false;
  late int _translationEdition;
  late int _tafsirEdition;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _translationEdition = settings.translationEdition;
    _tafsirEdition = settings.tafsirEditionFor(settings.uiLanguage);
    _refreshStatus();
  }

  void _refreshStatus() {
    final repository = ref.read(contentRepositoryProvider);
    final translations =
        repository.translationCountsBySurah(_translationEdition);
    final tafsirs = repository.tafsirCountsBySurah(_tafsirEdition);
    final result = <int, bool>{
      for (final surah in kSurahs)
        surah.number: (translations[surah.number] ?? 0) >= surah.ayahs &&
            (tafsirs[surah.number] ?? 0) >= surah.ayahs,
    };
    if (!mounted) return;
    setState(() => _downloaded
      ..clear()
      ..addAll(result));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final translation = settings.translationEdition;
    final tafsir = settings.tafsirEditionFor(settings.uiLanguage);
    if (translation != _translationEdition || tafsir != _tafsirEdition) {
      _translationEdition = translation;
      _tafsirEdition = tafsir;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshStatus();
      });
    }

    return AdaptiveScaffold(
      title: l10n.contentDownloads,
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
            child: Text(
              l10n.contentDownloadsHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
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
                if (_active.isNotEmpty && !_downloadingAll)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: TextButton(
                      onPressed: () => setState(() => _cancelRequested = true),
                      child: Text(l10n.stop),
                    ),
                  ),
                FilledButton.icon(
                  onPressed: _downloadingAll ? null : _downloadAll,
                  icon: _downloadingAll
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(AppIcons.download, size: 18),
                  label: Text(l10n.downloadAllContent),
                ),
              ],
            ),
          ),
          for (final surah in kSurahs)
            _ContentSurahTile(
              surah: surah,
              downloaded: _downloaded[surah.number] ?? false,
              downloading: _active.contains(surah.number),
              progress: _progress[surah.number] ?? 0,
              onTap: () => _downloadSurah(surah),
            ),
        ],
      ),
    );
  }

  Future<void> _downloadSurah(
    SurahMeta surah, {
    bool fromAll = false,
  }) async {
    if ((_downloadingAll && !fromAll) ||
        _active.contains(surah.number) ||
        (_downloaded[surah.number] ?? false)) {
      return;
    }
    final settings = ref.read(settingsProvider);
    final repository = ref.read(contentRepositoryProvider);
    final total = surah.ayahs;
    setState(() {
      _active.add(surah.number);
      _progress[surah.number] = 0;
    });
    var cancelled = false;
    var failed = false;
    try {
      for (var ayah = 1; ayah <= total; ayah++) {
        if (!mounted) return;
        if (_cancelRequested) {
          cancelled = true;
          _cancelRequested = false;
          break;
        }
        await repository.ayah(
          '${surah.number}:$ayah',
          translationEdition: _translationEdition,
          tafsirEdition: _tafsirEdition,
          language: settings.wordsLanguage,
        );
        if (!mounted) return;
        setState(() => _progress[surah.number] = ayah / total);
      }
    } on Object catch (error) {
      failed = true;
      if (mounted) {
        final message = error is Exception
            ? error.toString().replaceFirst(RegExp(r'^[A-Za-z]+Exception:?\s*'), '')
            : error.toString();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _active.remove(surah.number);
          _progress.remove(surah.number);
          if (!cancelled && !failed && !_cancelRequested) {
            _downloaded[surah.number] = true;
          }
        });
        _refreshStatus();
        if (!cancelled && !failed && !fromAll && mounted) {
          final l10n = AppLocalizations.of(context);
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(l10n.done),
                duration: const Duration(milliseconds: 1400),
              ),
            );
        }
      }
    }
  }

  Future<void> _downloadAll() async {
    setState(() {
      _downloadingAll = true;
      _cancelRequested = false;
    });
    final settings = ref.read(settingsProvider);
    final defaultEditions = settings.translationEdition == 20 &&
        (settings.tafsirEditionFor(settings.uiLanguage) == 91 ||
            settings.tafsirEditionFor(settings.uiLanguage) == 169);
    var ok = true;
    try {
      if (defaultEditions) {
        final report =
            await ref.read(syncServiceProvider).update(force: true);
        ok = report.ok;
        if (mounted && !report.ok) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(report.error ?? '')),
          );
        }
      } else {
        for (final surah in kSurahs) {
          if (!mounted) return;
          if (_cancelRequested) break;
          if (_downloaded[surah.number] ?? false) continue;
          await _downloadSurah(surah, fromAll: true);
        }
      }
    } finally {
      final wasCancelled = _cancelRequested;
      if (mounted) {
        setState(() {
          _downloadingAll = false;
          _cancelRequested = false;
        });
        _refreshStatus();
        if (ok && !wasCancelled) {
          final l10n = AppLocalizations.of(context);
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(l10n.done),
                duration: const Duration(milliseconds: 1400),
              ),
            );
        }
      }
    }
  }
}

class _ContentSurahTile extends StatelessWidget {
  const _ContentSurahTile({
    required this.surah,
    required this.downloaded,
    required this.downloading,
    required this.progress,
    required this.onTap,
  });

  final SurahMeta surah;
  final bool downloaded;
  final bool downloading;
  final double progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListTile(
      onTap: downloading || downloaded ? null : onTap,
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
          if (downloading)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${(progress * 100).round()}%',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      trailing: downloading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              downloaded ? AppIcons.checkCircle : AppIcons.download,
              size: 20,
              color: downloaded ? scheme.primary : scheme.onSurfaceVariant,
            ),
    );
  }
}
