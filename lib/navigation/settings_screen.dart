import 'dart:io';

import 'package:file_selector/file_selector.dart'
    show XFile, XTypeGroup, openFile;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart' show ShareParams, SharePlus;

import '../app/adaptive.dart';
import '../app/app_icon.dart';
import '../app/adaptive_menu.dart';
import '../app/choice_sheet.dart';
import '../app/icon_picker.dart';
import '../app/language_picker.dart';
import '../app/labels.dart';
import '../app/numerals.dart';
import '../app/providers.dart';
import '../app/theme_selector.dart';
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
    final theme = FTheme.of(context);
    final reachable = ref.watch(contentReachableProvider);
    ref.listen(downloadsProvider, (_, __) => ref.invalidate(storageUsageProvider));
    ref.listen(highlightsProvider, (_, __) => ref.invalidate(storageUsageProvider));

    Widget section(String? title, List<Widget> children) => Padding(
          padding: const EdgeInsets.only(bottom: 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
                  child: Text(
                    title,
                    style: theme.typography.display.xs.copyWith(
                      color: theme.colors.mutedForeground,
                    ),
                  ),
                ),
              ...children,
            ],
          ),
        );

    Widget icon(IconData data) =>
        Icon(data, size: 18, color: theme.colors.mutedForeground);

    FTile switchTile({
      required IconData iconData,
      required String title,
      String? subtitle,
      required bool value,
      required ValueChanged<bool> onChanged,
    }) =>
        FTile(
          prefix: icon(iconData),
          title: Text(title),
          subtitle: subtitle == null ? null : Text(subtitle),
          suffix: FSwitch(value: value, onChange: onChanged),
        );

    Widget subOption({
      required IconData iconData,
      required String title,
      required bool value,
      required ValueChanged<bool> onChanged,
    }) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Icon(iconData, size: 17, color: theme.colors.mutedForeground),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: theme.typography.body.sm.copyWith(
                    color: theme.colors.foreground,
                  ),
                ),
              ),
              FSwitch(value: value, onChange: onChanged),
            ],
          ),
        );

    return AdaptiveScaffold(
      title: l10n.settings,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          section(null, [
            WaraqThemePicker(
              value: settings.theme,
              onChanged: (value) =>
                  ref.read(settingsProvider.notifier).setTheme(value),
            ),
            if (supportsSelectableAppIcon) ...[
              const SizedBox(height: 10),
              FTileGroup(
                children: [
                  FTile(
                    prefix: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: Image.asset(
                        appIconAsset(settings.appIcon),
                        width: 30,
                        height: 30,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                    title: Text(l10n.appIcon),
                    subtitle: Text(appIconLabel(l10n, settings.appIcon)),
                    suffix: const Icon(FLucideIcons.chevronRight, size: 18),
                    onPress: _pickAppIcon,
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                icon(FLucideIcons.languages),
                const SizedBox(width: 10),
                const Expanded(child: LanguagePickerTile()),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final style in NumeralStyle.values) ...[
                  Expanded(
                    child: FButton(
                      variant: style == settings.numeralStyle
                          ? FButtonVariant.primary
                          : FButtonVariant.outline,
                      size: FButtonSizeVariant.sm,
                      onPress: () => ref
                          .read(settingsProvider.notifier)
                          .setNumeralStyle(style),
                      child: Text(
                        style == NumeralStyle.western
                            ? l10n.westernNumerals
                            : l10n.easternNumerals,
                      ),
                    ),
                  ),
                  if (style != NumeralStyle.values.last)
                    const SizedBox(width: 8),
                ],
              ],
            ),
          ]),
          section(l10n.reading, [
            Builder(
              builder: (context) {
                final tiles = <Widget>[
                  switchTile(
                    iconData: FLucideIcons.hash,
                    title: l10n.alwaysShowPageNumber,
                    value: settings.alwaysShowPageNumber,
                    onChanged: (v) => ref
                        .read(settingsProvider.notifier)
                        .setAlwaysShowPageNumber(v),
                  ),
                  switchTile(
                    iconData: FLucideIcons.palette,
                    title: l10n.tajweed,
                    subtitle: l10n.tajweedHint,
                    value: settings.tajweedColors,
                    onChanged: (v) => ref
                        .read(settingsProvider.notifier)
                        .setTajweedColors(v),
                  ),
                  if (settings.tajweedColors)
                    ColoredBox(
                      color: theme.colors.muted,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 4, 12, 4),
                        child: Column(
                          children: [
                            subOption(
                              iconData: FLucideIcons.bookOpen,
                              title: l10n.tajweedMushaf,
                              value: settings.tajweedMushaf,
                              onChanged: (v) => ref
                                  .read(settingsProvider.notifier)
                                  .setTajweedMushaf(v),
                            ),
                            Divider(
                              height: 1,
                              indent: 16,
                              color: theme.colors.border.withValues(alpha: 0.5),
                            ),
                            subOption(
                              iconData: FLucideIcons.quote,
                              title: l10n.tajweedAyahView,
                              value: settings.tajweedAyahView,
                              onChanged: (v) => ref
                                  .read(settingsProvider.notifier)
                                  .setTajweedAyahView(v),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (!isArabicUi(context))
                    switchTile(
                      iconData: FLucideIcons.languages,
                      title: l10n.transliteration,
                      value: settings.showTransliteration,
                      onChanged: (v) => ref
                          .read(settingsProvider.notifier)
                          .setShowTransliteration(v),
                    ),
                  switchTile(
                    iconData: FLucideIcons.stretchHorizontal,
                    title: l10n.allowStretching,
                    subtitle: l10n.allowStretchingHint,
                    value: settings.allowStretching,
                    onChanged: (v) => ref
                        .read(settingsProvider.notifier)
                        .setAllowStretching(v),
                  ),
                  switchTile(
                    iconData: FLucideIcons.sun,
                    title: l10n.keepScreenOn,
                    subtitle: l10n.keepScreenOnHint,
                    value: settings.keepScreenOn,
                    onChanged: (v) => ref
                        .read(settingsProvider.notifier)
                        .setKeepScreenOn(v),
                  ),
                  switchTile(
                    iconData: FLucideIcons.bookOpen,
                    title: l10n.fancyPageTurn,
                    subtitle: l10n.fancyPageTurnHint,
                    value: settings.fancyPageTurn,
                    onChanged: (v) => ref
                        .read(settingsProvider.notifier)
                        .setFancyPageTurn(v),
                  ),
                  FTile(
                    prefix: icon(FLucideIcons.palette),
                    title: Text(l10n.colourGuide),
                    subtitle: Text(l10n.colourGuideSubtitle),
                    suffix: const Icon(FLucideIcons.chevronRight, size: 18),
                    onPress: () => context.push('/guide'),
                  ),
                  FTile(
                    prefix: icon(FLucideIcons.hand),
                    title: Text(l10n.showGestureHints),
                    subtitle: Text(l10n.gestureGuideSubtitle),
                    onPress: () => context.push('/gesture-guide'),
                  ),
                ];
                return FTileGroup.builder(
                  count: tiles.length,
                  divider: FItemDivider.indented,
                  tileBuilder: (_, index) => tiles[index],
                );
              },
            ),
          ]),
          section(l10n.translation, [
            Builder(
              builder: (context) {
                final tiles = <Widget>[
                  _EditionTile(
                    icon: FLucideIcons.bookOpen,
                    kind: 'translation',
                    title: l10n.translation,
                    value: settings.translationEdition,
                    onChanged: (id) => ref
                        .read(settingsProvider.notifier)
                        .setTranslationEdition(id),
                  ),
                  const _SecondTranslationTile(),
                  if (kExperimentalUiLocales.isNotEmpty)
                    switchTile(
                      iconData: FLucideIcons.languages,
                      title: l10n.experimentalUiTranslation,
                      subtitle: l10n.experimentalUiTranslationHint,
                      value: settings.experimentalUiTranslation,
                      onChanged: (v) => ref
                          .read(settingsProvider.notifier)
                          .setExperimentalUiTranslation(v),
                    ),
                  _EditionTile(
                    icon: FLucideIcons.bookOpenText,
                    kind: 'tafsir',
                    title: l10n.tafsir,
                    value: settings.tafsirEditionFor(settings.uiLanguage),
                    onChanged: (id) => ref
                        .read(settingsProvider.notifier)
                        .setTafsirEdition(settings.uiLanguage, id),
                  ),
                  _ReciterTile(
                    value: settings.reciter,
                    onChanged: (id) =>
                        ref.read(settingsProvider.notifier).setReciter(id),
                  ),
                ];
                return FTileGroup.builder(
                  count: tiles.length,
                  divider: FItemDivider.indented,
                  tileBuilder: (_, index) => tiles[index],
                );
              },
            ),
          ]),
          section(l10n.contentUpdate, [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Text(
                l10n.lastSyncValue(_lastSyncLabel()),
                style: theme.typography.body.xs.copyWith(
                  color: theme.colors.mutedForeground,
                ),
              ),
            ),
            if (_report != null && !_report!.ok)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: FAlert(
                  title: Text(_report!.error ?? l10n.contentNeedsConnection),
                  icon: const Icon(FLucideIcons.circleAlert),
                ),
              ),
            FTileGroup.builder(
              count: 2,
              divider: FItemDivider.none,
              tileBuilder: (_, index) => index == 0
                  ? FTile(
                      prefix: icon(FLucideIcons.clock),
                      title: Text(l10n.autoSync),
                      subtitle: Text(l10n.autoSyncHint),
                    )
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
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
            const SizedBox(height: 10),
            FButton(
              variant: FButtonVariant.outline,
              onPress: _syncing ? null : _sync,
              prefix: _syncing
                  ? const FCircularProgress(size: FCircularProgressSizeVariant.sm)
                  : const Icon(FLucideIcons.refreshCw),
              child: Text(l10n.contentUpdate),
            ),
          ]),
          section(l10n.storage, [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Text(
                _storageLabel(),
                style: theme.typography.body.sm,
              ),
            ),
            FTileGroup(
              children: [
                FTile(
                  prefix: icon(FLucideIcons.download),
                  title: Text(l10n.downloads),
                  subtitle: Text(l10n.downloadsHint),
                  suffix: const Icon(FLucideIcons.chevronRight, size: 18),
                  onPress: () => context.push('/downloads'),
                ),
              ],
            ),
          ]),
          section(l10n.data, [
            FTileGroup(
              divider: FItemDivider.indented,
              children: [
                FTile(
                  prefix: icon(FLucideIcons.upload),
                  title: Text(l10n.exportData),
                  subtitle: Text(l10n.exportDataHint),
                  enabled: !_dataBusy,
                  suffix: const Icon(FLucideIcons.upload, size: 18),
                  onPress: _exportData,
                ),
                FTile(
                  prefix: icon(FLucideIcons.download),
                  title: Text(l10n.importData),
                  subtitle: Text(l10n.importDataHint),
                  enabled: !_dataBusy,
                  suffix: const Icon(FLucideIcons.download, size: 18),
                  onPress: _importData,
                ),
              ],
            ),
          ]),
          FTileGroup(
            children: [
              FTile(
                prefix: icon(FLucideIcons.info),
                title: Text(l10n.about),
                subtitle: Text(l10n.sources),
                suffix: const Icon(FLucideIcons.chevronRight, size: 18),
                onPress: () => context.push('/about'),
              ),
            ],
          ),
          if (reachable.isLoading)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: Center(child: FCircularProgress()),
            ),
        ],
      ),
    );
  }

  String _syncIntervalLabel(AppLocalizations l10n, AutoSyncInterval value) =>
      switch (value) {
        AutoSyncInterval.day => l10n.syncEveryDay,
        AutoSyncInterval.week => l10n.syncEveryWeek,
        AutoSyncInterval.month => l10n.syncEveryMonth,
        AutoSyncInterval.never => l10n.syncNever,
      };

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

  void toast(String message) => showFToast(
        context: context,
        title: Text(message),
        icon: const Icon(FLucideIcons.info, size: 18),
      );

  Future<void> _pickAppIcon() async {
    final l10n = AppLocalizations.of(context);
    final current = ref.read(settingsProvider).appIcon;
    final picked = await showAppIconPicker(context, value: current);
    if (picked == null || picked == current || !mounted) return;
    final changed = await applyAppIcon(picked);
    if (!mounted) return;
    if (!changed) {
      toast(l10n.appIconFailed);
      return;
    }
    ref.read(settingsProvider.notifier).setAppIcon(picked);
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
      toast(l10n.exportFailed);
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
      toast(l10n.importFailed);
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
      await applyAppIcon(data.settings.appIcon);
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
      toast(l10n.importDone);
    } on Object {
      if (!mounted) return;
      toast(l10n.importFailed);
    } finally {
      if (mounted) setState(() => _dataBusy = false);
    }
  }
}

class _EditionTile extends ConsumerWidget {
  const _EditionTile({
    required this.icon,
    required this.kind,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String kind;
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
    final onTap = list.isEmpty || current == null
        ? null
        : () async {
            final edition = current;
            final languages = editionLanguages(list);
            final language = await showChoice<String>(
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
            final picked = await showChoice<Edition>(
              context,
              title: title,
              values: inLanguage,
              labelOf: (candidate) => candidate.name,
              initialIndex: index < 0 ? 0 : index,
            );
            if (picked != null) onChanged(picked.id);
          };
    return FTile(
      prefix: Icon(
        icon,
        size: 18,
        color: FTheme.of(context).colors.mutedForeground,
      ),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      suffix: editions.isLoading
          ? const FCircularProgress(size: FCircularProgressSizeVariant.sm)
          : const Icon(FLucideIcons.chevronRight, size: 18),
      onPress: onTap,
    );
  }
}

class _ReciterTile extends ConsumerWidget {
  const _ReciterTile({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final reciters = ref.watch(recitersProvider);
    final list = reciters.valueOrNull ?? const <Reciter>[];
    final ids = list.map((reciter) => reciter.id).toSet();
    final selected =
        ids.contains(value) ? value : (list.isEmpty ? null : list.first.id);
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
    final onTap = list.isEmpty
        ? null
        : () async {
            final index = currentId == null
                ? 0
                : list.indexWhere((reciter) => reciter.id == currentId);
            final picked = await showChoice<Reciter>(
              context,
              title: l10n.reciter,
              values: list,
              labelOf: (reciter) => reciter.name,
              initialIndex: index < 0 ? 0 : index,
            );
            if (picked != null) onChanged(picked.id);
          };
    return FTile(
      prefix: Icon(
        FLucideIcons.mic,
        size: 18,
        color: FTheme.of(context).colors.mutedForeground,
      ),
      title: Text(l10n.reciter),
      subtitle: subtitle == null ? null : Text(subtitle),
      suffix: reciters.isLoading
          ? const FCircularProgress(size: FCircularProgressSizeVariant.sm)
          : const Icon(FLucideIcons.chevronRight, size: 18),
      onPress: onTap,
    );
  }
}

class _SecondTranslationTile extends ConsumerWidget {
  const _SecondTranslationTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final editions = ref.watch(editionsProvider('translation'));
    final list = sortedEditions(editions.valueOrNull ?? const <Edition>[]);
    final Edition? current = settings.secondTranslationEdition == null
        ? null
        : editionById(list, settings.secondTranslationEdition!);
    final subtitle = editions.isLoading
        ? null
        : editions.hasError && list.isEmpty
            ? l10n.contentNeedsConnection
            : current == null
                ? l10n.none
                : '${current.name} · ${languageLabel(current.language)}';
    return FTile(
      prefix: Icon(
        FLucideIcons.arrowLeftRight,
        size: 18,
        color: FTheme.of(context).colors.mutedForeground,
      ),
      title: Text(l10n.secondTranslation),
      subtitle: subtitle == null ? null : Text(subtitle),
      suffix: const Icon(FLucideIcons.chevronRight, size: 18),
      onPress: () => _pick(context, ref, list, current),
    );
  }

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
    final language = await showChoiceAllowingNone<String>(
      context,
      title: l10n.language,
      values: languages,
      labelOf: languageLabel,
      initialIndex: currentLanguage == null
          ? 0
          : languages.indexOf(currentLanguage).clamp(0, languages.length - 1),
      noneLabel: l10n.none,
    );
    if (identical(language, kChoiceNone)) {
      ref.read(settingsProvider.notifier).setSecondTranslationEdition(null);
      return;
    }
    if (identical(language, kChoiceCancelled) ||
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
    final picked = await showChoiceAllowingNone<Edition>(
      context,
      title: l10n.secondTranslation,
      values: inLanguage,
      labelOf: (candidate) => candidate.name,
      initialIndex: index < 0 ? 0 : index,
      noneLabel: l10n.none,
    );
    if (identical(picked, kChoiceNone)) {
      ref.read(settingsProvider.notifier).setSecondTranslationEdition(null);
      return;
    }
    if (picked is Edition) {
      ref
          .read(settingsProvider.notifier)
          .setSecondTranslationEdition(picked.id);
    }
  }
}
