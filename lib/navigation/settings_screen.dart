import 'dart:io';

import 'package:flutter/cupertino.dart'
    show
        CupertinoActivityIndicator,
        CupertinoButton,
        CupertinoListTile,
        showCupertinoModalPopup;
import 'package:file_selector/file_selector.dart'
    show XFile, XTypeGroup, openFile;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart' show ShareParams, SharePlus;

import '../app/adaptive.dart';
import '../app/adaptive_menu.dart';
import '../app/app_icons.dart';
import '../app/theme_glyph.dart';
import '../app/edition_select.dart';
import '../app/glass.dart';
import '../app/labels.dart';
import '../app/numerals.dart';
import '../app/providers.dart';
import '../app/theme.dart';
import '../content/edition_picker.dart';
import '../content/models.dart';
import '../content/sync_service.dart';
import '../data/export_import.dart';
import '../data/settings.dart';
import '../data/storage_usage.dart';
import '../l10n/app_localizations.dart';
import '../l10n/locale_names.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _syncing = false;
  bool _dataBusy = false;
  SyncReport? _report;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final reciters = ref.watch(recitersProvider);
    final reachable = ref.watch(contentReachableProvider);
    ref.listen(downloadsProvider, (_, __) => ref.invalidate(storageUsageProvider));
    ref.listen(highlightsProvider, (_, __) => ref.invalidate(storageUsageProvider));

    return AdaptiveScaffold(
      title: l10n.settings,
      body: useCupertino
          ? _cupertinoBody(context, l10n, settings, reachable)
          : _materialBody(context, l10n, settings, reciters, reachable),
    );
  }

  void _showGestures() {
    context.push('/gesture-guide');
  }

  Future<void> _exportData() async {
    if (_dataBusy) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _dataBusy = true);
    try {
      final data = WaraqExportData(
        settings: ref.read(settingsProvider),
        bookmarks: ref.read(bookmarksProvider),
        highlights: ref.read(highlightsProvider),
        position: ref.read(positionRepositoryProvider).load(),
      );
      final dir = await getTemporaryDirectory();
      final now = DateTime.now();
      String two(int value) => value.toString().padLeft(2, '0');
      final name =
          'waraq-export-${now.year}-${two(now.month)}-${two(now.day)}.json';
      final file = File('${dir.path}/$name');
      await file.writeAsString(data.encode());
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, name: name, mimeType: 'application/json')],
          subject: l10n.exportData,
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(l10n.exportFailed)),
      );
    } finally {
      if (mounted) setState(() => _dataBusy = false);
    }
  }

  Future<void> _importData() async {
    if (_dataBusy) return;
    final l10n = AppLocalizations.of(context);
    final WaraqExportData data;
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'Waraq export', extensions: ['json']),
        ],
      );
      if (file == null) return;
      data = WaraqExportData.decode(await file.readAsString());
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(l10n.importFailed)),
      );
      return;
    }
    if (!mounted) return;
    final confirmed = await showAdaptiveConfirm(
      context,
      title: l10n.importReplaceTitle,
      message: l10n.importReplaceBody,
      confirmLabel: l10n.importAction,
    );
    if (!confirmed || !mounted) return;
    setState(() => _dataBusy = true);
    try {
      ref.read(settingsProvider.notifier).update((_) => data.settings);
      ref.read(bookmarksProvider.notifier).replaceAll(data.bookmarks);
      ref.read(highlightsProvider.notifier).restore(data.highlights);
      final position = data.position;
      if (position != null) {
        ref.read(readerProvider.notifier).setPage(position.page);
        ref.read(jumpRequestProvider.notifier).state = JumpRequest(
          position.page,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(l10n.importDone)),
      );
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(l10n.importFailed)),
      );
    } finally {
      if (mounted) setState(() => _dataBusy = false);
    }
  }

  Widget _cupertinoBody(
    BuildContext context,
    AppLocalizations l10n,
    WaraqSettings settings,
    AsyncValue<bool> reachable,
  ) {
    final uiLanguage = normalizeUiLanguage(
      settings.uiLanguage,
      includeExperimental: settings.experimentalUiTranslation,
    );
    return ListView(
      padding: const EdgeInsets.only(top: 6, bottom: 40),
      children: [
        if (reachable.valueOrNull == false)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
            child: _OfflineNotice(
              onRetry: () => ref.invalidate(contentReachableProvider),
            ),
          ),
        _Group(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: _themeControl(l10n, settings),
            ),
            CupertinoListTile(
              leading: const _IconTile(AppIcons.translate),
              padding: _kRowPadding,
              title: Text(l10n.language),
              subtitle: Text(
                nativeLanguageName(uiLanguage),
                style: TextStyle(
                  fontFamily: uiLanguage == 'ar' ? kArabicFontFamily : null,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              trailing: const Icon(AppIcons.chevronForward, size: 16),
              onTap: () async {
                final codes = availableUiLocaleIds(
                  includeExperimental: settings.experimentalUiTranslation,
                );
                final picked = await _showChoice<String>(
                  context,
                  title: l10n.language,
                  values: codes,
                  labelOf: nativeLanguageName,
                  initialIndex: codes.indexOf(uiLanguage),
                );
                if (picked == null) return;
                ref
                    .read(settingsProvider.notifier)
                    .update((s) => s.copyWith(uiLanguage: picked));
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Center(child: _numeralsControl(l10n, settings)),
            ),
          ],
        ),
        _Group(
          header: _Header(l10n.reading),
          children: [
            CupertinoListTile(
              leading: const _IconTile(AppIcons.numbers),
              padding: _kRowPadding,
              title: Text(l10n.alwaysShowPageNumber),
              trailing: AdaptiveSwitch(
                value: settings.alwaysShowPageNumber,
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .setAlwaysShowPageNumber(value),
              ),
              onTap: () => ref
                  .read(settingsProvider.notifier)
                  .setAlwaysShowPageNumber(!settings.alwaysShowPageNumber),
            ),
            CupertinoListTile(
              leading: const _IconTile(AppIcons.tajweed),
              padding: _kRowPadding,
              title: Text(l10n.tajweed),
              subtitle: Text(l10n.tajweedHint),
              trailing: AdaptiveSwitch(
                value: settings.tajweedColors,
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .setTajweedColors(value),
              ),
              onTap: () => ref
                  .read(settingsProvider.notifier)
                  .setTajweedColors(!settings.tajweedColors),
            ),
            if (settings.tajweedColors) ...[
              CupertinoListTile(
                leading: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Icon(
                    AppIcons.mushaf,
                    size: 20,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                padding: _kRowPadding,
                title: Text(l10n.tajweedMushaf),
                trailing: AdaptiveSwitch(
                  value: settings.tajweedMushaf,
                  onChanged: (value) => ref
                      .read(settingsProvider.notifier)
                      .setTajweedMushaf(value),
                ),
                onTap: () => ref
                    .read(settingsProvider.notifier)
                    .setTajweedMushaf(!settings.tajweedMushaf),
              ),
              CupertinoListTile(
                leading: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Icon(
                    AppIcons.ayahView,
                    size: 20,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                padding: _kRowPadding,
                title: Text(l10n.tajweedAyahView),
                trailing: AdaptiveSwitch(
                  value: settings.tajweedAyahView,
                  onChanged: (value) => ref
                      .read(settingsProvider.notifier)
                      .setTajweedAyahView(value),
                ),
                onTap: () => ref
                    .read(settingsProvider.notifier)
                    .setTajweedAyahView(!settings.tajweedAyahView),
              ),
            ],
            if (!isArabicUi(context))
              CupertinoListTile(
                leading: const _IconTile(AppIcons.translate),
                padding: _kRowPadding,
                title: Text(l10n.transliteration),
                trailing: AdaptiveSwitch(
                  value: settings.showTransliteration,
                  onChanged: (value) => ref
                      .read(settingsProvider.notifier)
                      .setShowTransliteration(value),
                ),
                onTap: () => ref
                    .read(settingsProvider.notifier)
                    .setShowTransliteration(!settings.showTransliteration),
              ),
            CupertinoListTile(
              leading: const _IconTile(AppIcons.stretch),
              padding: _kRowPadding,
              title: Text(l10n.allowStretching),
              subtitle: Text(
                l10n.allowStretchingHint,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: AdaptiveSwitch(
                value: settings.allowStretching,
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .setAllowStretching(value),
              ),
              onTap: () => ref
                  .read(settingsProvider.notifier)
                  .setAllowStretching(!settings.allowStretching),
            ),
            CupertinoListTile(
              leading: const _IconTile(AppIcons.keepScreenOn),
              padding: _kRowPadding,
              title: Text(l10n.keepScreenOn),
              subtitle: Text(l10n.keepScreenOnHint),
              trailing: AdaptiveSwitch(
                value: settings.keepScreenOn,
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .setKeepScreenOn(value),
              ),
              onTap: () => ref
                  .read(settingsProvider.notifier)
                  .setKeepScreenOn(!settings.keepScreenOn),
            ),
            CupertinoListTile(
              leading: const _IconTile(AppIcons.fancyPageTurn),
              padding: _kRowPadding,
              title: Text(l10n.fancyPageTurn),
              subtitle: Text(
                l10n.fancyPageTurnHint,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: AdaptiveSwitch(
                value: settings.fancyPageTurn,
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .setFancyPageTurn(value),
              ),
              onTap: () => ref
                  .read(settingsProvider.notifier)
                  .setFancyPageTurn(!settings.fancyPageTurn),
            ),
            CupertinoListTile(
              leading: const _IconTile(AppIcons.palette),
              padding: _kRowPadding,
              title: Text(l10n.colourGuide),
              subtitle: Text(l10n.colourGuideSubtitle),
              trailing: const Icon(AppIcons.chevronForward, size: 16),
              onTap: () => context.push('/guide'),
            ),
            CupertinoListTile(
              leading: const _IconTile(AppIcons.tap),
              padding: _kRowPadding,
              title: Text(l10n.showGestureHints),
              trailing: const Icon(AppIcons.chevronForward, size: 16),
              onTap: _showGestures,
            ),
          ],
        ),
        _Group(
          header: _Header(l10n.translation),
          children: [
            _CupertinoEditionTile(
              kind: 'translation',
              icon: AppIcons.book,
              title: l10n.translation,
              value: settings.translationEdition,
              onChanged: (id) => ref
                  .read(settingsProvider.notifier)
                  .setTranslationEdition(id),
            ),
            const _SecondTranslationTile(),
            CupertinoListTile(
              leading: const _IconTile(AppIcons.translate),
              padding: _kRowPadding,
              title: Text(l10n.experimentalUiTranslation),
              subtitle: Text(
                l10n.experimentalUiTranslationHint,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: AdaptiveSwitch(
                value: settings.experimentalUiTranslation,
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .setExperimentalUiTranslation(value),
              ),
              onTap: () => ref
                  .read(settingsProvider.notifier)
                  .setExperimentalUiTranslation(
                    !settings.experimentalUiTranslation,
                  ),
            ),
            _CupertinoEditionTile(
              kind: 'tafsir',
              icon: AppIcons.article,
              title: l10n.tafsir,
              value: settings.tafsirEditionFor(settings.uiLanguage),
              onChanged: (id) => ref
                  .read(settingsProvider.notifier)
                  .setTafsirEdition(settings.uiLanguage, id),
            ),
            _CupertinoReciterTile(
              icon: AppIcons.voice,
              value: settings.reciter,
              onChanged: (id) =>
                  ref.read(settingsProvider.notifier).setReciter(id),
            ),
          ],
        ),
        _Group(
          header: _Header(l10n.contentUpdate),
          children: [
            CupertinoListTile(
              leading: const _IconTile(AppIcons.schedule),
              padding: _kRowPadding,
              title: Text(l10n.autoSync),
              subtitle: Text(
                l10n.autoSyncHint,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: SizedBox(
                width: 104,
                child: AdaptiveMenuField<AutoSyncInterval>(
                  value: settings.autoSyncInterval,
                  items: AutoSyncInterval.values,
                  labelOf: (value) => _syncIntervalLabel(l10n, value),
                  onChanged: (value) => ref
                      .read(settingsProvider.notifier)
                      .setAutoSyncInterval(value),
                ),
              ),
            ),
            CupertinoListTile(
              leading: const _IconTile(AppIcons.refresh),
              padding: _kRowPadding,
              title: Text(l10n.contentUpdate),
              subtitle: Text('${l10n.lastSync}: ${_lastSyncLabel()}'),
              trailing: _syncing
                  ? const CupertinoActivityIndicator(radius: 8)
                  : null,
              onTap: _syncing ? null : _sync,
            ),
            if (_report != null && !_report!.ok)
              CupertinoListTile(
                padding: _kRowPadding,
                title: Text(_report!.error ?? ''),
              ),
          ],
        ),
        _Group(
          header: _Header(l10n.storage),
          children: [
            CupertinoListTile(
              leading: const _IconTile(AppIcons.storage),
              padding: _kRowPadding,
              title: Text(l10n.storage),
              trailing: Text(
                _storageLabel(),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            CupertinoListTile(
              leading: const _IconTile(AppIcons.download),
              padding: _kRowPadding,
              title: Text(l10n.downloads),
              trailing: const Icon(AppIcons.chevronForward, size: 16),
              onTap: () => context.push('/downloads'),
            ),
          ],
        ),
        _Group(
          header: _Header(l10n.data),
          children: [
            CupertinoListTile(
              leading: const _IconTile(AppIcons.share),
              padding: _kRowPadding,
              title: Text(l10n.exportData),
              subtitle: Text(
                l10n.exportDataHint,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: _dataBusy ? null : _exportData,
            ),
            CupertinoListTile(
              leading: const _IconTile(AppIcons.download),
              padding: _kRowPadding,
              title: Text(l10n.importData),
              subtitle: Text(
                l10n.importDataHint,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: _dataBusy ? null : _importData,
            ),
          ],
        ),
        _Group(
          children: [
            CupertinoListTile(
              leading: const _IconTile(AppIcons.info),
              padding: _kRowPadding,
              title: Text(l10n.about),
              subtitle: Text(l10n.sources),
              trailing: const Icon(AppIcons.chevronForward, size: 16),
              onTap: () => context.push('/about'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _materialBody(
    BuildContext context,
    AppLocalizations l10n,
    WaraqSettings settings,
    AsyncValue<List<Reciter>> reciters,
    AsyncValue<bool> reachable,
  ) {
    final uiLanguage = normalizeUiLanguage(
      settings.uiLanguage,
      includeExperimental: settings.experimentalUiTranslation,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        if (reachable.valueOrNull == false)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _OfflineNotice(
              onRetry: () => ref.invalidate(contentReachableProvider),
            ),
          ),
        _Section(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _themeControl(l10n, settings),
              const SizedBox(height: 12),
              AdaptiveMenuField<String>(
                value: uiLanguage,
                items: availableUiLocaleIds(
                  includeExperimental: settings.experimentalUiTranslation,
                ),
                labelOf: nativeLanguageName,
                onChanged: (language) => ref
                    .read(settingsProvider.notifier)
                    .update((s) => s.copyWith(uiLanguage: language)),
              ),
              const SizedBox(height: 12),
              Center(child: _numeralsControl(l10n, settings)),
            ],
          ),
        ),
        _Section(
          title: l10n.reading,
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.alwaysShowPageNumber),
                value: settings.alwaysShowPageNumber,
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .setAlwaysShowPageNumber(value),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.tajweed),
                subtitle: Text(l10n.tajweedHint),
                value: settings.tajweedColors,
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .setTajweedColors(value),
              ),
              if (settings.tajweedColors) ...[
                SwitchListTile(
                  contentPadding: const EdgeInsets.only(left: 28),
                  title: Text(l10n.tajweedMushaf),
                  value: settings.tajweedMushaf,
                  onChanged: (value) => ref
                      .read(settingsProvider.notifier)
                      .setTajweedMushaf(value),
                ),
                SwitchListTile(
                  contentPadding: const EdgeInsets.only(left: 28),
                  title: Text(l10n.tajweedAyahView),
                  value: settings.tajweedAyahView,
                  onChanged: (value) => ref
                      .read(settingsProvider.notifier)
                      .setTajweedAyahView(value),
                ),
              ],
              if (!isArabicUi(context))
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.transliteration),
                  value: settings.showTransliteration,
                  onChanged: (value) => ref
                      .read(settingsProvider.notifier)
                      .setShowTransliteration(value),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.allowStretching),
                subtitle: Text(l10n.allowStretchingHint),
                value: settings.allowStretching,
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .setAllowStretching(value),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.keepScreenOn),
                subtitle: Text(l10n.keepScreenOnHint),
                value: settings.keepScreenOn,
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .setKeepScreenOn(value),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.fancyPageTurn),
                subtitle: Text(l10n.fancyPageTurnHint),
                value: settings.fancyPageTurn,
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .setFancyPageTurn(value),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(AppIcons.palette),
                title: Text(l10n.colourGuide),
                subtitle: Text(l10n.colourGuideSubtitle),
                trailing: const Icon(AppIcons.chevronForward),
                onTap: () => context.push('/guide'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(AppIcons.tap),
                title: Text(l10n.showGestureHints),
                trailing: const Icon(AppIcons.chevronForward),
                onTap: _showGestures,
              ),
            ],
          ),
        ),
        _Section(
          title: l10n.translation,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _EditionDropdown(
                kind: 'translation',
                value: settings.translationEdition,
                onChanged: (id) => ref
                    .read(settingsProvider.notifier)
                    .setTranslationEdition(id),
              ),
              const SizedBox(height: 8),
              const _SecondTranslationTile(),
              const SizedBox(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.experimentalUiTranslation),
                subtitle: Text(l10n.experimentalUiTranslationHint),
                value: settings.experimentalUiTranslation,
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .setExperimentalUiTranslation(value),
              ),
            ],
          ),
        ),
        _Section(
          title: l10n.tafsir,
          child: _EditionDropdown(
            kind: 'tafsir',
            value: settings.tafsirEditionFor(settings.uiLanguage),
            onChanged: (id) => ref
                .read(settingsProvider.notifier)
                .setTafsirEdition(settings.uiLanguage, id),
          ),
        ),
        _Section(
          title: l10n.reciter,
          child: reciters.when(
            loading: () => const LinearProgressIndicator(minHeight: 2),
            error: (error, stack) => Text(
              l10n.contentNeedsConnection,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            data: (list) => DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: list.any((r) => r.id == settings.reciter)
                    ? settings.reciter
                    : (list.isEmpty ? null : list.first.id),
                isExpanded: true,
                items: [
                  for (final reciter in list)
                    DropdownMenuItem(
                      value: reciter.id,
                      child: Text(reciter.name),
                    ),
                ],
                onChanged: (id) {
                  if (id != null) {
                    ref.read(settingsProvider.notifier).setReciter(id);
                  }
                },
              ),
            ),
          ),
        ),
        _Section(
          title: l10n.contentUpdate,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${l10n.lastSync}: ${_lastSyncLabel()}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (_report != null && !_report!.ok)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _report!.error ?? '',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(AppIcons.schedule),
                title: Text(l10n.autoSync),
                subtitle: Text(
                  l10n.autoSyncHint,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: SizedBox(
                  width: 112,
                  child: AdaptiveMenuField<AutoSyncInterval>(
                    value: settings.autoSyncInterval,
                    items: AutoSyncInterval.values,
                    labelOf: (value) => _syncIntervalLabel(l10n, value),
                    onChanged: (value) => ref
                        .read(settingsProvider.notifier)
                        .setAutoSyncInterval(value),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              FilledButton.tonal(
                onPressed: _syncing ? null : _sync,
                child: _syncing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.contentUpdate),
              ),
            ],
          ),
        ),
        _Section(
          title: l10n.storage,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _storageLabel(),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 6),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(AppIcons.download),
                title: Text(l10n.downloads),
                subtitle: Text(l10n.downloadsHint),
                trailing: const Icon(AppIcons.chevronForward),
                onTap: () => context.push('/downloads'),
              ),
            ],
          ),
        ),
        _Section(
          title: l10n.data,
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                enabled: !_dataBusy,
                leading: const Icon(AppIcons.share),
                title: Text(l10n.exportData),
                subtitle: Text(l10n.exportDataHint),
                onTap: _exportData,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                enabled: !_dataBusy,
                leading: const Icon(AppIcons.download),
                title: Text(l10n.importData),
                subtitle: Text(l10n.importDataHint),
                onTap: _importData,
              ),
            ],
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(AppIcons.info),
          title: Text(l10n.about),
          subtitle: Text(l10n.sources),
          trailing: const Icon(AppIcons.chevronForward),
          onTap: () => context.push('/about'),
        ),
      ],
    );
  }

  Widget _numeralsControl(AppLocalizations l10n, WaraqSettings settings) {
    return _glassSegment(
      AdaptiveSegmented<NumeralStyle>(
        value: settings.numeralStyle,
        transparentBackground: true,
        childPadding: const EdgeInsets.symmetric(vertical: 7, horizontal: 14),
        onChanged: (style) =>
            ref.read(settingsProvider.notifier).setNumeralStyle(style),
        children: {
          NumeralStyle.western: Text(l10n.westernNumerals),
          NumeralStyle.eastern: Text(l10n.easternNumerals),
        },
      ),
    );
  }

  Widget _themeControl(AppLocalizations l10n, WaraqSettings settings) {
    final children = <PaperTheme, Widget>{
      PaperTheme.paper: _Segment(label: l10n.paper, glyph: ThemeGlyph.sun),
      PaperTheme.sepia: _Segment(label: l10n.sepia, glyph: ThemeGlyph.sunset),
      PaperTheme.evening: _Segment(
        label: l10n.evening,
        glyph: ThemeGlyph.moonHorizon,
      ),
      PaperTheme.night: _Segment(label: l10n.night, glyph: ThemeGlyph.moon),
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 460) {
          return _ThemeGrid(
            children: children,
            value: settings.theme,
            onChanged: (theme) =>
                ref.read(settingsProvider.notifier).setTheme(theme),
          );
        }
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: _glassSegment(
            AdaptiveSegmented<PaperTheme>(
              value: settings.theme,
              transparentBackground: true,
              childPadding: const EdgeInsets.symmetric(
                vertical: 7,
                horizontal: 4,
              ),
              onChanged: (theme) =>
                  ref.read(settingsProvider.notifier).setTheme(theme),
              children: children,
            ),
          ),
        );
      },
    );
  }

  Widget _glassSegment(Widget child) {
    if (!useCupertino) return child;
    return GlassSurface(
      borderRadius: const BorderRadius.all(Radius.circular(10)),
      blur: 12,
      padding: EdgeInsets.zero,
      child: child,
    );
  }

  String _syncIntervalLabel(AppLocalizations l10n, AutoSyncInterval value) {
    return switch (value) {
      AutoSyncInterval.day => l10n.syncEveryDay,
      AutoSyncInterval.week => l10n.syncEveryWeek,
      AutoSyncInterval.month => l10n.syncEveryMonth,
      AutoSyncInterval.never => l10n.syncNever,
    };
  }

  String _lastSyncLabel() {
    final last = _report?.at ?? ref.read(syncServiceProvider).lastSync();
    if (last == null) return '—';
    return localizeNumerals(
      context,
      MaterialLocalizations.of(context).formatShortDate(last),
    );
  }

  String _storageLabel() {
    final usage = ref.watch(storageUsageProvider);
    return usage.when(
      data: (bytes) => localizeNumerals(context, formatStorageBytes(bytes)),
      loading: () => '—',
      error: (error, stack) => '—',
    );
  }

  Future<void> _sync() async {
    setState(() => _syncing = true);
    final report = await ref.read(syncServiceProvider).update(force: true);
    if (!mounted) return;
    setState(() {
      _report = report;
      _syncing = false;
    });
  }

}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: scheme.onSurfaceVariant,
      ),
    );
  }
}

const EdgeInsetsDirectional _kRowPadding =
    EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12);

/// iOS 26–style grouped section: a large-radius card of rows on the grouped
/// canvas, with title-case headers and roomier row height.
class _Group extends StatelessWidget {
  const _Group({this.header, required this.children});

  final Widget? header;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 7),
              child: header,
            ),
          ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(26)),
            child: ColoredBox(
              color: scheme.surface,
              child: Column(
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0)
                      Padding(
                        padding: const EdgeInsets.only(left: 60),
                        child: Container(
                          height: 0.5,
                          color: scheme.outline.withValues(alpha: 0.5),
                        ),
                      ),
                    children[i],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 29,
      height: 29,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Icon(
        icon,
        size: 17,
        color: scheme.onSurface,
      ),
    );
  }
}

class _CupertinoEditionTile extends ConsumerWidget {
  const _CupertinoEditionTile({
    required this.kind,
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String kind;
  final IconData icon;
  final String title;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final editions = ref.watch(editionsProvider(kind));
    final list = sortedEditions(editions.valueOrNull ?? const <Edition>[]);
    final Edition? current =
        list.isEmpty ? null : (editionById(list, value) ?? list.first);

    final subtitle = editions.isLoading
        ? null
        : editions.hasError && list.isEmpty
            ? l10n.contentNeedsConnection
            : current == null
                ? '—'
                : '${current.name} · ${languageLabel(current.language)}';
    return CupertinoListTile(
      leading: _IconTile(icon),
      padding: _kRowPadding,
      title: Text(title),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (editions.isLoading)
            const CupertinoActivityIndicator(radius: 7),
          const SizedBox(width: 6),
          const Icon(AppIcons.chevronForward, size: 16),
        ],
      ),
      onTap: list.isEmpty || current == null
          ? null
          : () async {
              final edition = current;
              final languages = editionLanguages(list);
              final language = await _showChoice<String>(
                context,
                title: l10n.language,
                values: languages,
                labelOf: languageLabel,
                initialIndex: languages.indexOf(languageKey(edition.language)),
              );
              if (language == null || !context.mounted) return;
              final inLanguage = [
                for (final candidate in list)
                  if (languageKey(candidate.language) == language) candidate,
              ];
              final index =
                  inLanguage.indexWhere((candidate) => candidate.id == edition.id);
              final picked = await _showChoice<Edition>(
                context,
                title: title,
                values: inLanguage,
                labelOf: (candidate) => candidate.name,
                initialIndex: index < 0 ? 0 : index,
              );
              if (picked != null) onChanged(picked.id);
            },
    );
  }
}

class _CupertinoReciterTile extends ConsumerWidget {
  const _CupertinoReciterTile({
    required this.icon,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final reciters = ref.watch(recitersProvider);
    final list = reciters.valueOrNull ?? const <Reciter>[];
    final ids = list.map((reciter) => reciter.id).toSet();
    final selected = ids.contains(value) ? value : (list.isEmpty ? null : list.first.id);
    Reciter? current;
    for (final reciter in list) {
      if (reciter.id == selected) {
        current = reciter;
        break;
      }
    }
    final currentId = current?.id;

    final subtitle = reciters.isLoading
        ? null
        : reciters.hasError && list.isEmpty
            ? l10n.contentNeedsConnection
            : current?.name ?? '—';
    return CupertinoListTile(
      leading: _IconTile(icon),
      padding: _kRowPadding,
      title: Text(l10n.reciter),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (reciters.isLoading)
            const CupertinoActivityIndicator(radius: 7),
          const SizedBox(width: 6),
          const Icon(AppIcons.chevronForward, size: 16),
        ],
      ),
      onTap: list.isEmpty
          ? null
          : () async {
              final index = currentId == null
                  ? 0
                  : list.indexWhere((reciter) => reciter.id == currentId);
              final picked = await _showChoice<Reciter>(
                context,
                title: l10n.reciter,
                values: list,
                labelOf: (reciter) => reciter.name,
                initialIndex: index < 0 ? 0 : index,
              );
              if (picked != null) onChanged(picked.id);
            },
    );
  }
}

Future<T?> _showChoice<T>(
  BuildContext context, {
  required String title,
  required List<T> values,
  required String Function(T) labelOf,
  required int initialIndex,
}) {
  if (values.isEmpty) return Future<T?>.value();
  final index = initialIndex.clamp(0, values.length - 1);
  if (!useCupertino) {
    final scheme = Theme.of(context).colorScheme;
    return showDialog<T>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
        content: SizedBox(
          width: double.maxFinite,
          height: 360,
          child: ListView.builder(
            padding: EdgeInsets.zero,
            itemCount: values.length,
            itemBuilder: (ctx, row) => ListTile(
              title: Text(
                labelOf(values[row]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: row == index
                  ? Icon(AppIcons.check, color: scheme.primary)
                  : null,
              onTap: () => Navigator.of(ctx).pop(values[row]),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
        ],
      ),
    );
  }
  return showCupertinoModalPopup<T>(
    context: context,
    builder: (ctx) => _ChoiceSheet<T>(
      title: title,
      values: values,
      labelOf: labelOf,
      initialIndex: index,
    ),
  );
}

/// An iOS-style choice list: a scrolling list of labelled rows with a
/// checkmark. This replaces the barrel-shaped wheel picker, which Apple only
/// uses for date and time selection.
class _ChoiceSheet<T> extends StatefulWidget {
  const _ChoiceSheet({
    required this.title,
    required this.values,
    required this.labelOf,
    required this.initialIndex,
    this.noneLabel,
    this.cancelValue,
  });

  final String title;
  final List<T> values;
  final String Function(T value) labelOf;
  final int initialIndex;
  final String? noneLabel;
  final Object? cancelValue;

  @override
  State<_ChoiceSheet<T>> createState() => _ChoiceSheetState<T>();
}

class _ChoiceSheetState<T> extends State<_ChoiceSheet<T>> {
  static const double _rowHeight = 48;
  static const double _headerHeight = 52;

  ScrollController? _controller;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final media = MediaQuery.sizeOf(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final wanted = _headerHeight +
        widget.values.length * _rowHeight +
        bottomInset +
        12;
    final height = wanted.clamp(280.0, media.height * 0.62);
    final viewport = height - _headerHeight - bottomInset;
    _controller ??= ScrollController(
      initialScrollOffset: (widget.initialIndex * _rowHeight -
              viewport / 2 +
              _rowHeight / 2)
          .clamp(0.0, double.infinity),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(26)),
        child: Material(
          color: scheme.surface,
          child: SizedBox(
            height: height,
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  SizedBox(
                    height: _headerHeight,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 64,
                            child: widget.noneLabel == null
                                ? null
                                : CupertinoButton(
                                    padding: EdgeInsets.zero,
                                    onPressed: () => Navigator.of(context)
                                        .pop(_choiceNone),
                                    child: Text(
                                      widget.noneLabel!,
                                      textAlign: TextAlign.left,
                                    ),
                                  ),
                          ),
                          Expanded(
                            child: Text(
                              widget.title,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          SizedBox(
                            width: 64,
                            child: CupertinoButton(
                              padding: EdgeInsets.zero,
                              onPressed: () => Navigator.of(context)
                                  .pop(widget.cancelValue),
                              child: Text(
                                MaterialLocalizations.of(context)
                                    .cancelButtonLabel,
                                textAlign: TextAlign.right,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Divider(
                    height: 0.5,
                    thickness: 0.5,
                    color: scheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                  Expanded(
                    child: ListView.builder(
                      controller: _controller,
                      padding: EdgeInsets.zero,
                      itemExtent: _rowHeight,
                      itemCount: widget.values.length,
                      itemBuilder: (ctx, index) {
                        final selected = index == widget.initialIndex;
                        return CupertinoButton(
                          padding: EdgeInsets.zero,
                          pressedOpacity: 0.4,
                          onPressed: () =>
                              Navigator.of(ctx).pop(widget.values[index]),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    widget.labelOf(widget.values[index]),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 16.5,
                                      fontWeight: selected
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: scheme.onSurface,
                                    ),
                                  ),
                                ),
                                if (selected)
                                  Icon(
                                    AppIcons.check,
                                    size: 20,
                                    color: scheme.primary,
                                  )
                                else
                                  const SizedBox(width: 20),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const Object _choiceNone = Object();
const Object _choiceCancelled = Object();

class _SecondTranslationTile extends ConsumerWidget {
  const _SecondTranslationTile();

  Future<void> _pick(
    BuildContext context,
    WidgetRef ref,
    List<Edition> list,
    Edition? current,
  ) async {
    final l10n = AppLocalizations.of(context);
    if (list.isEmpty) return;
    final languages = editionLanguages(list);
    final currentLanguage =
        current == null ? null : languageKey(current.language);
    final language = await _showChoiceAllowingNone<String>(
      context,
      title: l10n.language,
      values: languages,
      labelOf: languageLabel,
      initialIndex: currentLanguage == null
          ? 0
          : languages.indexOf(currentLanguage).clamp(0, languages.length - 1),
      noneLabel: l10n.none,
    );
    if (identical(language, _choiceNone)) {
      ref.read(settingsProvider.notifier).setSecondTranslationEdition(null);
      return;
    }
    if (identical(language, _choiceCancelled) ||
        language is! String ||
        !context.mounted) {
      return;
    }
    final inLanguage = [
      for (final candidate in list)
        if (languageKey(candidate.language) == language) candidate,
    ];
    if (inLanguage.isEmpty) return;
    final index = current == null
        ? 0
        : inLanguage.indexWhere((candidate) => candidate.id == current.id);
    final picked = await _showChoiceAllowingNone<Edition>(
      context,
      title: l10n.secondTranslation,
      values: inLanguage,
      labelOf: (candidate) => candidate.name,
      initialIndex: index < 0 ? 0 : index,
      noneLabel: l10n.none,
    );
    if (identical(picked, _choiceNone)) {
      ref.read(settingsProvider.notifier).setSecondTranslationEdition(null);
      return;
    }
    if (picked is Edition) {
      ref
          .read(settingsProvider.notifier)
          .setSecondTranslationEdition(picked.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final editions = ref.watch(editionsProvider('translation'));
    final list = sortedEditions(editions.valueOrNull ?? const <Edition>[]);
    final current = settings.secondTranslationEdition == null
        ? null
        : editionById(list, settings.secondTranslationEdition!);
    final subtitle = editions.isLoading
        ? null
        : editions.hasError && list.isEmpty
            ? l10n.contentNeedsConnection
            : current == null
                ? l10n.none
                : '${current.name} · ${languageLabel(current.language)}';
    final enabled = list.isNotEmpty;

    if (useCupertino) {
      return CupertinoListTile(
        leading: const _IconTile(AppIcons.compare),
        padding: _kRowPadding,
        title: Text(l10n.secondTranslation),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (editions.isLoading)
              const CupertinoActivityIndicator(radius: 7),
            const SizedBox(width: 6),
            const Icon(AppIcons.chevronForward, size: 16),
          ],
        ),
        onTap: enabled ? () => _pick(context, ref, list, current) : null,
      );
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(AppIcons.compare),
      title: Text(l10n.secondTranslation),
      subtitle: Text(
        subtitle ?? '—',
        style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
      ),
      trailing: editions.isLoading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(AppIcons.chevronForward),
      onTap: enabled ? () => _pick(context, ref, list, current) : null,
    );
  }
}

Future<Object?> _showChoiceAllowingNone<T>(
  BuildContext context, {
  required String title,
  required List<T> values,
  required String Function(T) labelOf,
  required int initialIndex,
  required String noneLabel,
}) {
  final index = values.isEmpty ? 0 : initialIndex.clamp(0, values.length - 1);
  if (!useCupertino) {
    final scheme = Theme.of(context).colorScheme;
    final cancelLabel = MaterialLocalizations.of(context).cancelButtonLabel;
    return showDialog<Object?>(
      context: context,
      builder: (ctx) => AlertDialog(
        titlePadding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        title: Row(
          children: [
            SizedBox(
              width: 76,
              child: TextButton(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  alignment: Alignment.centerLeft,
                ),
                onPressed: () => Navigator.of(ctx).pop(_choiceNone),
                child: Text(noneLabel),
              ),
            ),
            Expanded(
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            SizedBox(
              width: 76,
              child: TextButton(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  alignment: Alignment.centerRight,
                ),
                onPressed: () => Navigator.of(ctx).pop(_choiceCancelled),
                child: Text(cancelLabel),
              ),
            ),
          ],
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
        content: SizedBox(
          width: double.maxFinite,
          height: 360,
          child: ListView.builder(
            padding: EdgeInsets.zero,
            itemCount: values.length,
            itemBuilder: (ctx, row) => ListTile(
              title: Text(
                labelOf(values[row]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: row == index
                  ? Icon(AppIcons.check, color: scheme.primary)
                  : null,
              onTap: () => Navigator.of(ctx).pop(values[row]),
            ),
          ),
        ),
      ),
    );
  }
  return showCupertinoModalPopup<Object?>(
    context: context,
    builder: (ctx) => _ChoiceSheet<T>(
      title: title,
      values: values,
      labelOf: labelOf,
      initialIndex: index,
      noneLabel: noneLabel,
      cancelValue: _choiceCancelled,
    ),
  );
}

class _EditionDropdown extends ConsumerWidget {
  const _EditionDropdown({
    required this.kind,
    required this.value,
    required this.onChanged,
  });

  final String kind;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editions = ref.watch(editionsProvider(kind));
    return editions.when(
      loading: () => const LinearProgressIndicator(minHeight: 2),
      error: (error, stack) => Text(
        AppLocalizations.of(context).contentNeedsConnection,
        style: Theme.of(context).textTheme.bodySmall,
      ),
      data: (list) {
        if (list.isEmpty) return const Text('—');
        return EditionSelect(
          editions: list,
          value: value,
          onChanged: onChanged,
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({this.title, required this.child});

  final String? title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Text(
              title!,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    letterSpacing: 0.2,
                  ),
            ),
            const SizedBox(height: 10),
          ],
          child,
          const SizedBox(height: 6),
          const Divider(height: 1),
        ],
      ),
    );
  }
}

class _ThemeGrid extends StatelessWidget {
  const _ThemeGrid({
    required this.children,
    required this.value,
    required this.onChanged,
  });

  final Map<PaperTheme, Widget> children;
  final PaperTheme value;
  final ValueChanged<PaperTheme> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final entries = children.entries.toList(growable: false);

    Widget cell(MapEntry<PaperTheme, Widget> entry) {
      final selected = entry.key == value;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Semantics(
            button: true,
            selected: selected,
            child: Material(
              color: selected
                  ? scheme.secondaryContainer
                  : scheme.surfaceContainerHighest.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(11),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onChanged(entry.key),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 6,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: entry.value,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Column(
          children: [
            for (var i = 0; i < entries.length; i += 2)
              Row(
                children: [
                  cell(entries[i]),
                  if (i + 1 < entries.length) cell(entries[i + 1]),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({required this.label, required this.glyph});

  final String label;
  final ThemeGlyph glyph;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ThemeGlyphIcon(glyph: glyph, size: 18),
        const SizedBox(width: 5),
        Text(label),
      ],
    );
  }
}

class _OfflineNotice extends StatelessWidget {
  const _OfflineNotice({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(AppIcons.cloudOff, size: 19, color: scheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.offlineSettings,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: Text(l10n.retry),
          ),
        ],
      ),
    );
  }
}
