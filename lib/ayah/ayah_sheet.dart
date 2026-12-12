import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../app/providers.dart';
import '../content/models.dart';
import '../core/quran_meta.dart';
import '../core/refs.dart';
import '../data/settings.dart';
import '../l10n/app_localizations.dart';

Future<void> showAyahSheet(
  BuildContext context,
  WidgetRef ref,
  AyahRef ayah,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.56,
      minChildSize: 0.34,
      maxChildSize: 0.94,
      builder: (context, controller) => _AyahSheet(
        ayah: ayah,
        scrollController: controller,
      ),
    ),
  );
}

class _AyahSheet extends ConsumerStatefulWidget {
  const _AyahSheet({required this.ayah, required this.scrollController});

  final AyahRef ayah;
  final ScrollController scrollController;

  @override
  ConsumerState<_AyahSheet> createState() => _AyahSheetState();
}

class _AyahSheetState extends ConsumerState<_AyahSheet> {
  AyahContent? _content;
  Object? _error;
  bool _loading = true;
  final AudioPlayer _wordPlayer = AudioPlayer();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _wordPlayer.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final settings = ref.read(settingsProvider);
    final repository = ref.read(contentRepositoryProvider);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final content = await repository.ayah(
        widget.ayah.key,
        translationEdition: settings.translationEdition,
        tafsirEdition: settings.tafsirEditionFor(settings.uiLanguage),
        language: settings.uiLanguage,
      );
      if (!mounted) return;
      setState(() {
        _content = content;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _play() async {
    final settings = ref.read(settingsProvider);
    await ref.read(audioControllerProvider).playAyah(
          widget.ayah.surah,
          widget.ayah.ayah,
          reciter: settings.reciter,
        );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final text = ref
        .watch(contentRepositoryProvider)
        .ayahText(widget.ayah.key);

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${surahMeta(widget.ayah.surah).latin} · ${widget.ayah.ayah}',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      const SizedBox(height: 6),
                      if (text.isNotEmpty)
                        Text(
                          text,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                            fontSize: 22,
                            height: 1.9,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.play,
                  onPressed: _play,
                  icon: const Icon(Icons.play_circle_outline),
                ),
                IconButton(
                  tooltip: l10n.close,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          TabBar(
            tabs: [
              Tab(text: l10n.translation),
              Tab(text: l10n.tafsir),
              Tab(text: l10n.wordByWord),
            ],
          ),
          if (_error != null && _loading == false)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: _ErrorBanner(error: _error!, onRetry: _load),
            ),
          Expanded(
            child: _loading
                ? const Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    ),
                  )
                : TabBarView(
                    children: [
                      _TranslationTab(
                        content: _content,
                        controller: widget.scrollController,
                        onEditionChanged: (edition) {
                          ref
                              .read(settingsProvider.notifier)
                              .setTranslationEdition(edition);
                          _load();
                        },
                        settings: settings,
                      ),
                      _TafsirTab(
                        content: _content,
                        controller: widget.scrollController,
                        onEditionChanged: (edition) {
                          ref.read(settingsProvider.notifier).setTafsirEdition(
                                settings.uiLanguage,
                                edition,
                              );
                          _load();
                        },
                        settings: settings,
                      ),
                      _WordTab(
                        content: _content,
                        controller: widget.scrollController,
                        onPlayWord: (word) async {
                          final url = word.audioUrl;
                          if (url == null || url.isEmpty) return;
                          await _wordPlayer.stop();
                          await _wordPlayer.setUrl(url);
                          await _wordPlayer.play();
                        },
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _EditionPicker extends ConsumerWidget {
  const _EditionPicker({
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
      loading: () => const SizedBox(height: 42),
      error: (error, stack) => const SizedBox(height: 42),
      data: (list) {
        if (list.isEmpty) return const SizedBox(height: 42);
        final ids = list.map((edition) => edition.id).toSet();
        final fallback = ids.contains(value) ? value : list.first.id;
        return InputDecorator(
          decoration: const InputDecoration(
            isDense: true,
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: fallback,
              isExpanded: true,
              isDense: true,
              items: [
                for (final edition in list)
                  DropdownMenuItem(
                    value: edition.id,
                    child: Text(
                      '${edition.name} · ${edition.language}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (next) {
                if (next != null) onChanged(next);
              },
            ),
          ),
        );
      },
    );
  }
}

class _TranslationTab extends StatelessWidget {
  const _TranslationTab({
    required this.content,
    required this.controller,
    required this.onEditionChanged,
    required this.settings,
  });

  final AyahContent? content;
  final ScrollController controller;
  final ValueChanged<int> onEditionChanged;
  final WaraqSettings settings;

  @override
  Widget build(BuildContext context) {
    final translations = content?.translations ?? const <VerseTranslation>[];
    final current = translations
        .where((item) => item.edition == settings.translationEdition)
        .toList();
    final selected = current.isEmpty
        ? (translations.isEmpty ? null : translations.first)
        : current.first;

    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _EditionPicker(
          kind: 'translation',
          value: settings.translationEdition,
          onChanged: onEditionChanged,
        ),
        const SizedBox(height: 14),
        if (selected == null)
          const _EmptyTab()
        else ...[
          SelectableText(
            selected.text,
            style: const TextStyle(fontSize: 16, height: 1.55),
          ),
          for (final note in selected.footNotes) ...[
            const SizedBox(height: 10),
            Text(
              note,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ],
    );
  }
}

class _TafsirTab extends StatelessWidget {
  const _TafsirTab({
    required this.content,
    required this.controller,
    required this.onEditionChanged,
    required this.settings,
  });

  final AyahContent? content;
  final ScrollController controller;
  final ValueChanged<int> onEditionChanged;
  final WaraqSettings settings;

  @override
  Widget build(BuildContext context) {
    final tafsir = content?.tafsir;
    final edition = settings.tafsirEditionFor(settings.uiLanguage);
    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _EditionPicker(
          kind: 'tafsir',
          value: edition,
          onChanged: onEditionChanged,
        ),
        const SizedBox(height: 14),
        if (tafsir == null)
          const _EmptyTab()
        else ...[
          if (tafsir.isGrouped)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                '${tafsir.groupFrom} – ${tafsir.groupTo}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          SelectableText(
            tafsir.text,
            style: const TextStyle(fontSize: 15.5, height: 1.65),
          ),
        ],
      ],
    );
  }
}

class _WordTab extends StatelessWidget {
  const _WordTab({
    required this.content,
    required this.controller,
    required this.onPlayWord,
  });

  final AyahContent? content;
  final ScrollController controller;
  final ValueChanged<WordGloss> onPlayWord;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final words = content?.words ?? const <WordGloss>[];
    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        if (words.isEmpty)
          const _EmptyTab()
        else
          for (final word in words)
            InkWell(
              onTap: () => onPlayWord(word),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        word.arabic ?? '',
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontSize: 21, height: 1.6),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (word.transliteration != null)
                            Text(
                              word.transliteration!,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          Text(
                            word.gloss ?? '',
                            style: const TextStyle(fontSize: 14.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        const SizedBox(height: 18),
        Text(
          l10n.grammarSoon,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _EmptyTab extends StatelessWidget {
  const _EmptyTab();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Center(
        child: Text(
          l10n.noContent,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Material(
      color: Theme.of(context).colorScheme.errorContainer,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${l10n.offline} ($error)',
                maxLines: 3,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onErrorContainer,
                  fontSize: 12.5,
                ),
              ),
            ),
            TextButton(
              onPressed: onRetry,
              child: Text(l10n.retry),
            ),
          ],
        ),
      ),
    );
  }
}
