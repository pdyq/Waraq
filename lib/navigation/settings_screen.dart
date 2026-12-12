import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/providers.dart';
import '../app/theme.dart';
import '../content/models.dart';
import '../content/sync_service.dart';
import '../data/settings.dart';
import '../l10n/app_localizations.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _syncing = false;
  SyncReport? _report;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final downloads = ref.watch(downloadsProvider);
    final reciters = ref.watch(recitersProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _Section(
            title: l10n.theme,
            child: SegmentedButton<PaperTheme>(
              segments: [
                ButtonSegment(
                  value: PaperTheme.paper,
                  label: Text(l10n.paper),
                  icon: const _Swatch(color: Color(0xFFFFFDF7)),
                ),
                ButtonSegment(
                  value: PaperTheme.sepia,
                  label: Text(l10n.sepia),
                  icon: const _Swatch(color: Color(0xFFF4ECD8)),
                ),
                ButtonSegment(
                  value: PaperTheme.night,
                  label: Text(l10n.night),
                  icon: const _Swatch(color: Color(0xFF10130F)),
                ),
              ],
              selected: {settings.theme},
              onSelectionChanged: (selection) => ref
                  .read(settingsProvider.notifier)
                  .setTheme(selection.first),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.alwaysShowPageNumber),
            value: settings.alwaysShowPageNumber,
            onChanged: (value) => ref
                .read(settingsProvider.notifier)
                .setAlwaysShowPageNumber(value),
          ),
          _Section(
            title: l10n.language,
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'en', label: Text('English')),
                ButtonSegment(value: 'ar', label: Text('العربية')),
              ],
              selected: {settings.uiLanguage},
              onSelectionChanged: (selection) => ref
                  .read(settingsProvider.notifier)
                  .update((s) => s.copyWith(uiLanguage: selection.first)),
            ),
          ),
          _Section(
            title: l10n.translation,
            child: _EditionDropdown(
              kind: 'translation',
              value: settings.translationEdition,
              onChanged: (id) => ref
                  .read(settingsProvider.notifier)
                  .setTranslationEdition(id),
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
              error: (error, stack) => Text('$error'),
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
                downloads.when(
                  loading: () => const Text('—'),
                  error: (error, stack) => Text('$error'),
                  data: (records) {
                    final ready =
                        records.where((r) => r.isReady).toList(growable: false);
                    final bytes = ready.fold<int>(
                      0,
                      (sum, record) => sum + record.bytes,
                    );
                    return Text(
                      '${ready.length} · ${_formatBytes(bytes)}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    );
                  },
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => context.push('/player'),
                  child: Text(l10n.downloads),
                ),
              ],
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.info_outline),
            title: Text(l10n.about),
            subtitle: Text(l10n.sources),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/about'),
          ),
        ],
      ),
    );
  }

  String _lastSyncLabel() {
    final last = _report?.at ?? ref.read(syncServiceProvider).lastSync();
    if (last == null) return '—';
    return MaterialLocalizations.of(context).formatShortDate(last);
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

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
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
        '$error',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      data: (list) {
        if (list.isEmpty) return const Text('—');
        final ids = list.map((edition) => edition.id).toSet();
        final selected = ids.contains(value) ? value : list.first.id;
        return DropdownButtonHideUnderline(
          child: DropdownButton<int>(
            value: selected,
            isExpanded: true,
            items: [
              for (final edition in _sorted(list))
                DropdownMenuItem(
                  value: edition.id,
                  child: Text(
                    '${edition.name} · ${edition.language}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (id) {
              if (id != null) onChanged(id);
            },
          ),
        );
      },
    );
  }

  List<Edition> _sorted(List<Edition> list) {
    final copy = [...list];
    copy.sort((a, b) {
      final language = a.language.compareTo(b.language);
      if (language != 0) return language;
      return a.name.compareTo(b.name);
    });
    return copy;
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.1,
                ),
          ),
          const SizedBox(height: 10),
          child,
          const SizedBox(height: 6),
          const Divider(height: 1),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: kWaraqGold.withValues(alpha: 0.8)),
      ),
    );
  }
}
