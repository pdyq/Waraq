import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData, HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../app/adaptive.dart';
import '../app/adaptive_menu.dart';
import '../app/app_icons.dart';
import '../app/edition_select.dart';
import '../app/labels.dart';
import '../app/numerals.dart';
import '../app/providers.dart';
import '../app/theme.dart';
import '../content/edition_picker.dart';
import '../content/grammar.dart';
import '../content/models.dart';
import '../content/plain_text.dart';
import '../content/tajweed.dart';
import '../content/wbw_languages.dart';
import '../content/wbw_words.dart';
import '../core/quran_meta.dart';
import '../core/refs.dart';
import '../data/settings.dart';
import '../l10n/app_localizations.dart';
import 'coloured_word.dart';
import 'grammar_colors.dart';
import 'tafsir_text.dart';
import 'tajweed_colors.dart';
import 'tajweed_text.dart';

Future<void> showAyahSheet(
  BuildContext context,
  WidgetRef ref,
  AyahRef ayah,
) {
  return showAdaptiveSheet<void>(
    context,
    heightFactor: 0.9,
    builder: (context) => _AyahSheet(ayah: ayah),
  );
}

class _AyahSheet extends ConsumerStatefulWidget {
  const _AyahSheet({required this.ayah});

  final AyahRef ayah;

  @override
  ConsumerState<_AyahSheet> createState() => _AyahSheetState();
}

class _AyahSheetState extends ConsumerState<_AyahSheet> {
  AyahContent? _content;
  Object? _error;
  bool _loading = true;
  bool _words = false;
  late AyahRef _ayah;
  int _loadSeq = 0;
  int _navSeq = 0;
  AyahRef? _pendingTarget;
  final Set<String> _prefetching = {};
  double _dragDx = 0;

  @override
  void initState() {
    super.initState();
    _ayah = widget.ayah;
    _load();
    _prefetchNeighbors();
  }

  Future<void> _load() async {
    final settings = ref.read(settingsProvider);
    final repository = ref.read(contentRepositoryProvider);
    final seq = ++_loadSeq;
    final key = _ayah.key;
    setState(() {
      _loading = _content == null;
      _error = null;
    });
    try {
      final content = await repository.ayah(
        key,
        translationEdition: settings.translationEdition,
        secondTranslationEdition: settings.secondTranslationEdition,
        tafsirEdition: settings.tafsirEditionFor(settings.uiLanguage),
        language: settings.wordsLanguage,
      );
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _content = content;
        _loading = false;
      });
      _prefetchNeighbors();
    } on Object catch (error) {
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _prefetchNeighbors() async {
    final settings = ref.read(settingsProvider);
    final repository = ref.read(contentRepositoryProvider);
    for (final target in [nextAyahRef(_ayah), previousAyahRef(_ayah)]) {
      if (target == null) continue;
      final key = target.key;
      if (_prefetching.contains(key)) continue;
      _prefetching.add(key);
      unawaited(
        repository
            .ayah(
              key,
              translationEdition: settings.translationEdition,
              secondTranslationEdition: settings.secondTranslationEdition,
              tafsirEdition: settings.tafsirEditionFor(settings.uiLanguage),
              language: settings.wordsLanguage,
            )
            .then<void>((_) {}, onError: (Object _) {})
            .whenComplete(() => _prefetching.remove(key)),
      );
    }
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    _dragDx += details.primaryDelta ?? 0;
  }

  Future<void> _onHorizontalDragEnd(DragEndDetails details) async {
    final velocity = details.primaryVelocity ?? 0;
    final dx = _dragDx;
    _dragDx = 0;
    if (velocity.abs() < 250 && dx.abs() < 48) return;
    final forward = velocity.abs() >= 250 ? velocity > 0 : dx > 0;
    final base = _pendingTarget ?? _ayah;
    final target = forward ? nextAyahRef(base) : previousAyahRef(base);
    if (target == null) return;
    HapticFeedback.selectionClick();
    final seq = ++_navSeq;
    _loadSeq++;
    _pendingTarget = target;
    final settings = ref.read(settingsProvider);
    final repository = ref.read(contentRepositoryProvider);
    AyahContent? content;
    Object? error;
    try {
      content = await repository.ayah(
        target.key,
        translationEdition: settings.translationEdition,
        secondTranslationEdition: settings.secondTranslationEdition,
        tafsirEdition: settings.tafsirEditionFor(settings.uiLanguage),
        language: settings.wordsLanguage,
      );
    } on Object catch (err) {
      error = err;
    }
    if (!mounted || seq != _navSeq) return;
    _pendingTarget = null;
    setState(() {
      _ayah = target;
      _content = content;
      _error = error;
      _loading = false;
      _words = false;
    });
    _prefetchNeighbors();
  }

  Future<void> _play() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAdaptiveConfirm(
      context,
      title: l10n.startRecitation,
      message: surahAyahMessage(context, _ayah.surah, _ayah.ayah),
      confirmLabel: l10n.play,
    );
    if (!confirmed || !mounted) return;
    final settings = ref.read(settingsProvider);
    final controller = ref.read(audioControllerProvider);
    final ayah = _ayah;
    // Close the ayah sheet so the mushaf is visible, then start playback.
    Navigator.of(context).pop();
    await controller.playAyah(
      ayah.surah,
      ayah.ayah,
      reciter: settings.reciter,
    );
  }

  void _toggleBookmark() {
    HapticFeedback.selectionClick();
    int? page;
    try {
      page = ref.read(mushafEngineProvider).atlas.pageOfAyah(_ayah);
    } on Object {
      page = null;
    }
    page ??= ref
        .read(contentRepositoryProvider)
        .pageOfAyah(_ayah.key);
    if (page == null) return;
    ref.read(bookmarksProvider.notifier).toggle(_ayah, page: page);
  }

  Future<void> _showCopySheet(
    BuildContext context,
    WaraqSettings settings,
  ) {
    final text =
        ref.read(contentRepositoryProvider).ayahText(_ayah.key);
    final translations = _content?.translations ?? const <VerseTranslation>[];
    final selected = translations
        .where((item) => item.edition == settings.translationEdition)
        .toList();
    final translation = translations.isEmpty
        ? null
        : (selected.isEmpty ? translations.first : selected.first);
    final tafsir = _content?.tafsir;
    final l10n = AppLocalizations.of(context);
    final tafsirRange = tafsir != null && tafsir.isGrouped
        ? localizeNumerals(
            context,
            l10n.viewingRange(tafsir.groupFrom!, tafsir.groupTo!),
          )
        : null;
    return showAdaptivePrompt<void>(
      context,
      maxWidth: 460,
      maxHeightFactor: 0.85,
      builder: (context) => _CopySheet(
        refLabel: surahAyahLabel(context, _ayah.surah, _ayah.ayah),
        ayahText: text,
        translation:
            translation == null ? null : plainText(translation.text),
        tafsir: tafsir == null ? null : plainText(tafsir.text),
        tafsirRange: tafsirRange,
      ),
    );
  }

  void _setWordsLanguage(String code) {
    ref.read(settingsProvider.notifier).setWordsLanguage(code);
    _load();
  }

  void _setTranslation(int edition) {
    ref.read(settingsProvider.notifier).setTranslationEdition(edition);
    _load();
  }

  void _setTafsir(int edition) {
    final language = ref.read(settingsProvider).uiLanguage;
    ref.read(settingsProvider.notifier).setTafsirEdition(language, edition);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final bookmarked = ref
        .watch(bookmarksProvider)
        .any((bookmark) => bookmark.key == _ayah.key);
    final text = ref
        .watch(contentRepositoryProvider)
        .ayahText(_ayah.key);
    final Widget content;
    if (_loading) {
      content = _LoadingState(label: l10n.loadingAyah);
    } else if (_error != null && _content == null) {
      content = _OfflineState(text: text, onRetry: _load);
    } else {
      content = KeyedSubtree(
        key: ValueKey('ayah-${_ayah.key}'),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
          children: _body(context, l10n, settings, text),
        ),
      );
    }
    final column = Column(
      children: [
        Semantics(
          hint: l10n.doubleTapHint,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onDoubleTap: _words ? null : _toggleWords,
            child: _header(context, l10n, bookmarked),
          ),
        ),
        if (_error != null && !_loading && _content != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text(
              l10n.showingSavedContent,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
        Expanded(
          child: KeyedSubtree(
            key: ValueKey('sheet-page-${_ayah.key}'),
            child: content,
          ),
        ),
      ],
    );
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragUpdate: _onHorizontalDragUpdate,
      onHorizontalDragEnd: _onHorizontalDragEnd,
      child: column,
    );
  }

  void _toggleWords() {
    if (_content == null) return;
    setState(() => _words = !_words);
  }

  /// The sheet's ayah is set in the mushaf face at a comfortable reading size:
  /// roughly one and a half times the page text on a phone, growing a little
  /// on wider screens, but never so large that a long ayah stops fitting.
  double _ayahFontSize(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return (width * 0.077).clamp(26.0, 40.0);
  }

  List<Widget> _body(
    BuildContext context,
    AppLocalizations l10n,
    WaraqSettings settings,
    String text,
  ) {
    final words = wordBoxes(_content?.words ?? const <WordGloss>[]);
    final arabicSize = _ayahFontSize(context);
    final grammar =
        _words ? ref.watch(grammarProvider).valueOrNull : null;
    final tajweed = settings.tajweedColors && settings.tajweedAyahView
        ? parseTajweedMarkup(_content?.tajweed)
        : null;

    // The breakdown widget owns both the plain ayah and the word boxes, so the
    // two states cross-fade in place as one text morphing into the other.
    // Romanization belongs to the English reading experience only.
    final showTranslit =
        settings.showTransliteration && !isArabicUi(context);
    final breakdown = [
      _WbwHeader(
        visible: _words,
        value: settings.wordsLanguage,
        showTransliteration: showTranslit,
        onChanged: _setWordsLanguage,
        onToggleTransliteration: () => ref
            .read(settingsProvider.notifier)
            .setShowTransliteration(!settings.showTransliteration),
        onCollapse: _toggleWords,
      ),
      _AyahBreakdown(
        text: text,
        words: words,
        expanded: _words,
        hint: l10n.doubleTapHint,
        arabicSize: arabicSize,
        tajweed: tajweed,
        showTransliteration: showTranslit,
        onDoubleTap: _toggleWords,
        grammarFor: (position) => grammar?.forWord(_ayah.key, position),
        onWordTap: (word) {
          final wordGrammar = grammar?.forWord(_ayah.key, word.position);
          _showWord(context, word, arabicSize, wordGrammar);
        },
      ),
    ];

    final translations = _content?.translations ?? const <VerseTranslation>[];
    final selected = translations
            .where((item) => item.edition == settings.translationEdition)
            .toList();
    final translation = translations.isEmpty
        ? null
        : (selected.isEmpty ? translations.first : selected.first);
    final secondEdition = settings.secondTranslationEdition;
    final showSecond =
        secondEdition != null && secondEdition != settings.translationEdition;
    final secondTranslation = !showSecond
        ? null
        : translations
            .where((item) => item.edition == secondEdition)
            .firstOrNull;
    final editions =
        ref.watch(editionsProvider('translation')).valueOrNull ??
            const <Edition>[];
    final secondName = showSecond
        ? editionById(editions, secondEdition)?.name ?? l10n.secondTranslation
        : null;
    final tafsir = _content?.tafsir;

    return [
      ...breakdown,
      if (_words) ...[
        const SizedBox(height: 8),
        if (words.isEmpty) const _EmptySection(),
      ],
      const _Rule(),
      _EditionRow(
        kind: 'translation',
        value: settings.translationEdition,
        onChanged: _setTranslation,
      ),
      const SizedBox(height: 10),
      if (translation == null)
        const _EmptySection()
      else ...[
        SelectableText(
          plainText(translation.text),
          style: const TextStyle(fontSize: 16, height: 1.55),
        ),
        for (final note in translation.footNotes) ...[
          const SizedBox(height: 10),
          Text(note, style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
      if (showSecond) ...[
        const SizedBox(height: 16),
        Text(
          secondName!,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                letterSpacing: 0.1,
              ),
        ),
        const SizedBox(height: 6),
        if (secondTranslation == null)
          Text(
            l10n.secondTranslationUnavailable,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          )
        else ...[
          SelectableText(
            plainText(secondTranslation.text),
            style: const TextStyle(fontSize: 16, height: 1.55),
          ),
          for (final note in secondTranslation.footNotes) ...[
            const SizedBox(height: 10),
            Text(note, style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ],
      const _Rule(),
      _EditionRow(
        kind: 'tafsir',
        value: settings.tafsirEditionFor(settings.uiLanguage),
        onChanged: _setTafsir,
      ),
      const SizedBox(height: 12),
      if (tafsir == null)
        const _EmptySection()
      else ...[
        if (tafsir.isGrouped)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Center(
              child: Text(
                localizeNumerals(
                  context,
                  l10n.viewingRange(tafsir.groupFrom!, tafsir.groupTo!),
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
          ),
        TafsirText(html: tafsir.text),
      ],
    ];
  }

  Future<void> _showWord(
    BuildContext context,
    WordGloss word,
    double arabicSize,
    WordGrammar? grammar,
  ) {
    final settings = ref.read(settingsProvider);
    return showAdaptiveSheet<void>(
      context,
      heightFactor: 0.85,
      fitContent: true,
      builder: (context) => _WordDetail(
        word: word,
        grammar: grammar,
        arabicSize: arabicSize * 1.15,
        language: settings.uiLanguage,
        showTransliteration:
            settings.showTransliteration && !isArabicUi(context),
      ),
    );
  }

  Widget _header(
    BuildContext context,
    AppLocalizations l10n,
    bool bookmarked,
  ) {
    final settings = ref.watch(settingsProvider);
    final copyLabel = l10n.copy;
    final bookmarkLabel =
        bookmarked ? l10n.removeBookmark : l10n.bookmark;
    final bookmarkIcon =
        bookmarked ? AppIcons.bookmarkFilled : AppIcons.bookmark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              surahAyahLabel(context, _ayah.surah, _ayah.ayah),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
          const Spacer(),
          if (useCupertino) ...[
            _headerButton(
              label: l10n.play,
              icon: AppIcons.playCircle,
              size: 24,
              onPressed: _play,
            ),
            _headerButton(
              label: copyLabel,
              icon: AppIcons.copy,
              onPressed: () => _showCopySheet(context, settings),
            ),
            _headerButton(
              label: bookmarkLabel,
              icon: bookmarkIcon,
              onPressed: _toggleBookmark,
            ),
            _headerButton(
              label: l10n.close,
              icon: AppIcons.close,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ] else ...[
            _headerIconButton(
              tooltip: l10n.play,
              icon: AppIcons.playCircleOutline,
              onPressed: _play,
            ),
            _headerIconButton(
              tooltip: copyLabel,
              icon: AppIcons.copy,
              onPressed: () => _showCopySheet(context, settings),
            ),
            _headerIconButton(
              tooltip: bookmarkLabel,
              icon: bookmarkIcon,
              onPressed: _toggleBookmark,
            ),
            _headerIconButton(
              tooltip: l10n.close,
              icon: AppIcons.close,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _headerButton({
    required String label,
    required IconData icon,
    double size = 22,
    required VoidCallback onPressed,
  }) {
    return Semantics(
      button: true,
      label: label,
      child: CupertinoButton(
        padding: const EdgeInsets.all(7),
        onPressed: onPressed,
        child: ExcludeSemantics(
          child: Icon(icon, size: size),
        ),
      ),
    );
  }

  Widget _headerIconButton({
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      padding: const EdgeInsets.all(8),
      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
      onPressed: onPressed,
      icon: Icon(icon),
    );
  }
}

class _WbwHeader extends StatelessWidget {
  const _WbwHeader({
    required this.visible,
    required this.value,
    required this.showTransliteration,
    required this.onChanged,
    required this.onToggleTransliteration,
    required this.onCollapse,
  });

  final bool visible;
  final String value;
  final bool showTransliteration;
  final ValueChanged<String> onChanged;
  final VoidCallback onToggleTransliteration;
  final VoidCallback onCollapse;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return AnimatedSize(
      duration: reduceMotionOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: visible
          ? Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 10),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: l10n.wordByWord,
                    child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onCollapse,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.wordByWord,
                          style: theme.textTheme.labelMedium,
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          AppIcons.chevronUp,
                          size: 16,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                    ),
                  ),
                  const Spacer(),
                  if (!isArabicUi(context)) ...[
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints.tightFor(width: 34, height: 34),
                      tooltip: l10n.transliteration,
                      onPressed: onToggleTransliteration,
                      icon: Icon(
                        AppIcons.translate,
                        size: 19,
                        color: showTransliteration
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 2),
                  ],
                  SizedBox(
                    width: 168,
                    child: AdaptiveMenuField<String>(
                      value: value,
                      items: [
                        for (final language in kWbwLanguages) language.code,
                      ],
                      labelOf: wbwLanguageLabel,
                      onChanged: onChanged,
                    ),
                  ),
                ],
              ),
            )
          : const SizedBox(width: double.infinity, height: 0),
    );
  }
}

class _AyahBreakdown extends StatelessWidget {
  const _AyahBreakdown({
    required this.text,
    required this.words,
    required this.expanded,
    required this.hint,
    required this.arabicSize,
    required this.tajweed,
    required this.showTransliteration,
    required this.onDoubleTap,
    required this.grammarFor,
    required this.onWordTap,
  });

  final String text;
  final List<WordGloss> words;
  final bool expanded;
  final String hint;
  final double arabicSize;
  final TajweedAyah? tajweed;
  final bool showTransliteration;
  final VoidCallback onDoubleTap;
  final WordGrammar? Function(int position) grammarFor;
  final ValueChanged<WordGloss> onWordTap;

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotionOf(context);
    return AnimatedSize(
      duration: reduce ? Duration.zero : const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: reduce ? Duration.zero : const Duration(milliseconds: 260),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          children: [
            for (final child in previous)
              Positioned(top: 0, left: 0, right: 0, child: child),
            if (current != null) current,
          ],
        ),
        transitionBuilder: (child, animation) => SizeTransition(
          sizeFactor: animation,
          axisAlignment: -1,
          child: FadeTransition(opacity: animation, child: child),
        ),
        child: expanded
            ? _WordGrid(
                key: const ValueKey('word-grid'),
                words: words,
                arabicSize: arabicSize,
                showTransliteration: showTransliteration,
                grammarFor: grammarFor,
                onTap: onWordTap,
              )
            : _AyahText(
                key: const ValueKey('ayah-text'),
                text: text,
                hint: hint,
                arabicSize: arabicSize,
                tajweed: tajweed,
                onDoubleTap: onDoubleTap,
              ),
      ),
    );
  }
}

class _AyahText extends StatelessWidget {
  const _AyahText({
    super.key,
    required this.text,
    required this.hint,
    required this.arabicSize,
    required this.tajweed,
    required this.onDoubleTap,
  });

  final String text;
  final String hint;
  final double arabicSize;
  final TajweedAyah? tajweed;
  final VoidCallback onDoubleTap;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final style = TextStyle(
      fontFamily: kQuranFontFamily,
      fontSize: arabicSize,
      height: 1.55,
    );
    final markup = tajweed;
    final ayah = markup == null
        ? Text(
            text,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
            style: style,
          )
        : Semantics(
            label: markup.text,
            child: TajweedText(
              ayah: markup,
              style: style,
              colorOfRule: (rule) => tajweedColorOf(context, rule),
            ),
          );
    return Semantics(
      button: true,
      hint: hint,
      onTap: onDoubleTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onDoubleTap: onDoubleTap,
        child: SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                child: ayah,
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  hint,
                  style: TextStyle(fontSize: 11, color: muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditionRow extends ConsumerWidget {
  const _EditionRow({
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
      loading: () => const SizedBox(height: 36),
      error: (error, stack) => const SizedBox(height: 36),
      data: (list) => list.isEmpty
          ? const SizedBox(height: 36)
          : EditionSelect(
              editions: list,
              value: value,
              onChanged: onChanged,
            ),
    );
  }
}

class _WordGrid extends StatefulWidget {
  const _WordGrid({
    super.key,
    required this.words,
    required this.arabicSize,
    required this.showTransliteration,
    required this.grammarFor,
    required this.onTap,
  });

  final List<WordGloss> words;
  final double arabicSize;
  final bool showTransliteration;
  final WordGrammar? Function(int position) grammarFor;
  final ValueChanged<WordGloss> onTap;

  @override
  State<_WordGrid> createState() => _WordGridState();
}

class _WordGridState extends State<_WordGrid>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final words = widget.words;
    final reduce = reduceMotionOf(context);
    final step = words.length <= 1 ? 0.0 : 0.55 / (words.length - 1);
    return SizedBox(
      width: double.infinity,
      child: Align(
        alignment: Alignment.topRight,
        child: Wrap(
          alignment: WrapAlignment.start,
          textDirection: TextDirection.rtl,
          spacing: 4,
          runSpacing: 4,
          children: [
            for (var i = 0; i < words.length; i++)
              if (reduce)
                _WordCell(
                  word: words[i],
                  grammar: widget.grammarFor(words[i].position),
                  arabicSize: widget.arabicSize,
                  showTransliteration: widget.showTransliteration,
                  onTap: () => widget.onTap(words[i]),
                )
              else
                _AnimatedWord(
                  controller: _controller,
                  start: (i * step).clamp(0.0, 0.55),
                  child: _WordCell(
                    word: words[i],
                    grammar: widget.grammarFor(words[i].position),
                    arabicSize: widget.arabicSize,
                    showTransliteration: widget.showTransliteration,
                    onTap: () => widget.onTap(words[i]),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// Pops a single word box in, slightly after the previous one, so the ayah
/// reads as if the text is splitting apart into the boxes.
class _AnimatedWord extends StatelessWidget {
  const _AnimatedWord({
    required this.controller,
    required this.start,
    required this.child,
  });

  final AnimationController controller;
  final double start;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final end = (start + 0.45).clamp(0.0, 1.0);
    final fade = CurvedAnimation(
      parent: controller,
      curve: Interval(start, end, curve: Curves.easeOut),
    );
    final pop = CurvedAnimation(
      parent: controller,
      curve: Interval(start, end, curve: Curves.easeOutBack),
    );
    return FadeTransition(
      opacity: fade,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.88, end: 1).animate(pop),
        child: child,
      ),
    );
  }
}

class _WordCell extends StatelessWidget {
  const _WordCell({
    required this.word,
    required this.grammar,
    required this.arabicSize,
    required this.showTransliteration,
    required this.onTap,
  });

  final WordGloss word;
  final WordGrammar? grammar;
  final double arabicSize;
  final bool showTransliteration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final transliteration = word.transliteration;
    final gloss = word.gloss;
    final posColor = grammarColorOf(context, grammar?.pos);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: (MediaQuery.sizeOf(context).width * 0.62)
              .clamp(140.0, 360.0),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(10),
          border: posColor == null
              ? null
              : Border.all(
                  color: posColor.withValues(alpha: dark ? 0.55 : 0.38),
                  width: 1.2,
                ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IntrinsicWidth(
              child: ColouredWord(
                text: word.arabic ?? '',
                pattern: grammar?.pattern,
                surface: grammar?.surface,
                style: TextStyle(
                  fontFamily: kQuranFontFamily,
                  fontSize: arabicSize,
                  height: 1.5,
                ),
                baseColor: DefaultTextStyle.of(context).style.color ??
                    scheme.onSurface,
                rootColor: grammarRootColorOf(context),
                affixColor: grammarAffixColorOf(context),
                particleColor: grammarColorOf(context, 'P'),
                standaloneParticle: isStandaloneParticle(grammar),
              ),
            ),
            if (showTransliteration &&
                transliteration != null &&
                transliteration.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  transliteration,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (gloss != null && gloss.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  gloss,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11.5, height: 1.25),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _WordDetail extends StatelessWidget {
  const _WordDetail({
    required this.word,
    required this.grammar,
    required this.arabicSize,
    required this.language,
    required this.showTransliteration,
  });

  final WordGloss word;
  final WordGrammar? grammar;
  final double arabicSize;
  final String language;
  final bool showTransliteration;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final transliteration = word.transliteration;
    final gloss = word.gloss;
    return ListView(
      shrinkWrap: true,
      primary: false,
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      children: [
        ColouredWord(
          text: word.arabic ?? '',
          pattern: grammar?.pattern,
          surface: grammar?.surface,
          style: TextStyle(
            fontFamily: kQuranFontFamily,
            fontSize: arabicSize,
            height: 1.5,
          ),
          baseColor: scheme.onSurface,
          rootColor: grammarRootColorOf(context),
          affixColor: grammarAffixColorOf(context),
          particleColor: grammarColorOf(context, 'P'),
          standaloneParticle: isStandaloneParticle(grammar),
        ),
        if (showTransliteration &&
            transliteration != null &&
            transliteration.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            transliteration,
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ],
        if (gloss != null && gloss.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            gloss,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, height: 1.4),
          ),
        ],
        if (grammar != null && !grammar!.isEmpty) ...[
          const SizedBox(height: 20),
          _GrammarSection(
            grammar: grammar!,
            language: language,
            arabicText: word.arabic ?? '',
          ),
        ],
      ],
    );
  }
}


class _GrammarSection extends StatelessWidget {
  const _GrammarSection({
    required this.grammar,
    required this.language,
    required this.arabicText,
  });

  final WordGrammar grammar;
  final String language;
  final String arabicText;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final posColor = grammarColorOf(context, grammar.pos);
    final rootColor = grammarRootColorOf(context);
    final affixColor = grammarAffixColorOf(context);
    final particleColor = grammarColorOf(context, 'P');
    final arabicStyle = TextStyle(
      fontFamily: kQuranFontFamily,
      fontSize: 19,
      height: 1.4,
      color: rootColor,
    );
    final wordClass = grammarClassOf(grammar.pos);
    final isVerb = wordClass == GrammarClass.verb;
    final pos = grammarPosLabel(grammar.pos, language);
    final classLabel = grammarClassLabel(wordClass, language);
    final pattern = morphologicalPattern(grammar);
    final formCode = grammar.form ?? (isVerb ? 'I' : null);

    final identityRows = <Widget>[
      if (pos != null)
        _GrammarRow(
          label: l10n.partOfSpeech,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                classLabel,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: posColor ?? scheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (pos != classLabel)
                Text(
                  pos,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      if (pattern != null || formCode != null || grammar.form != null)
        _GrammarRow(
          label: l10n.grammarPattern,
          child: pattern == null
              ? Text(
                  grammarFormLabel(formCode ?? grammar.form, language) ?? '',
                )
              : isVerb && formCode != null
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(formCode),
                        Text(
                          ' · ',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                        Text(
                          pattern,
                          textDirection: TextDirection.rtl,
                          style: arabicStyle.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    )
                  : Text(
                      pattern,
                      textDirection: TextDirection.rtl,
                      style: arabicStyle.copyWith(fontWeight: FontWeight.w600),
                    ),
        ),
      if (grammarDerivationLabel(grammar.derivation, language)
          case final derivation?)
        _GrammarRow(label: l10n.grammarDerivation, child: Text(derivation)),
    ];

    final rootRows = <Widget>[
      if (formatRoot(grammar.root) case final root?)
        _GrammarRow(
          label: l10n.root,
          child: Text(
            root,
            textDirection: TextDirection.rtl,
            style: arabicStyle.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      if (grammar.lemma case final lemma?)
        _GrammarRow(
          label: l10n.lemma,
          child: Text(
            lemma,
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              fontFamily: kQuranFontFamily,
              fontSize: 19,
              height: 1.4,
            ),
          ),
        ),
    ];

    final inflectionRows = <Widget>[
      if (grammarTenseLabel(grammar.tense, language) case final tense?)
        _GrammarRow(label: l10n.grammarTense, child: Text(tense)),
      if (grammar.pos == 'V')
        if (grammarVoiceLabel(effectiveVoice(grammar), language)
            case final voice?)
          _GrammarRow(label: l10n.grammarVoice, child: Text(voice)),
      if (grammarMoodLabel(effectiveMood(grammar), language) case final mood?)
        _GrammarRow(label: l10n.grammarMood, child: Text(mood)),
      if (grammarCaseLabel(grammar.caseMarker, language) case final marker?)
        _GrammarRow(label: l10n.grammarCase, child: Text(marker)),
      if (grammarStateLabel(grammar.state, language) case final state?)
        _GrammarRow(label: l10n.grammarState, child: Text(state)),
      if (grammarPgnLabel(grammar.personGenderNumber, language)
          case final pgn?)
        _GrammarRow(label: l10n.grammarPersonNumber, child: Text(pgn)),
    ];

    final slices = splitWordSegments(arabicText, grammar);
    final segmentRows = <Widget>[
      for (final slice in slices)
        _SegmentRow(
          slice: slice,
          language: language,
          rootColor: rootColor,
          affixColor: affixColor,
          particleColor: particleColor,
          baseColor: scheme.onSurface,
          attachedPronoun: l10n.attachedPronoun,
        ),
    ];

    final wordRows = <Widget>[...identityRows, ...rootRows];
    final sections = <Widget>[
      if (wordRows.isNotEmpty) ...[
        _SectionHeading(l10n.wordSection),
        ...wordRows,
      ],
      if (inflectionRows.isNotEmpty) ...[
        _SectionHeading(l10n.inflectionSection),
        ...inflectionRows,
      ],
      if (segmentRows.isNotEmpty) ...[
        _SectionHeading(l10n.segmentsSection),
        ...segmentRows,
      ],
    ];
    if (sections.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.grammar,
            style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 0.2),
          ),
          const SizedBox(height: 4),
          ...sections,
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 6),
      child: Text(
        label,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _SegmentRow extends StatelessWidget {
  const _SegmentRow({
    required this.slice,
    required this.language,
    required this.rootColor,
    required this.affixColor,
    required this.particleColor,
    required this.baseColor,
    required this.attachedPronoun,
  });

  final WordSegmentSlice slice;
  final String language;
  final Color rootColor;
  final Color affixColor;
  final Color? particleColor;
  final Color baseColor;
  final String attachedPronoun;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final segment = slice.segment;
    final standaloneParticle = segment.kind == SegmentKind.stem &&
        grammarClassOf(segment.pos) == GrammarClass.particle &&
        !slice.pattern.contains('R');
    final posLabel = segment.kind == SegmentKind.suffix && segment.pos == 'PRON'
        ? attachedPronoun
        : grammarPosLabel(segment.pos, language) ?? segment.pos;
    final details = describeSegmentFeatures(segment, language);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 64,
            child: ColouredWord(
              text: slice.text,
              pattern: slice.pattern,
              surface: slice.surface,
              style: const TextStyle(
                fontFamily: kQuranFontFamily,
                fontSize: 22,
                height: 1.45,
              ),
              baseColor: baseColor,
              rootColor: rootColor,
              affixColor: affixColor,
              particleColor: particleColor,
              standaloneParticle: standaloneParticle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  posLabel,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (details.isNotEmpty)
                  Text(
                    details.join(' · '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GrammarRow extends StatelessWidget {
  const _GrammarRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: DefaultTextStyle.merge(
              style: theme.textTheme.bodyMedium ?? const TextStyle(),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 16,
      thickness: 0.5,
      color: Theme.of(context).colorScheme.outlineVariant,
    );
  }
}

class _EmptySection extends StatelessWidget {
  const _EmptySection();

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

class _LoadingState extends StatelessWidget {
  const _LoadingState({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            ),
            const SizedBox(height: 12),
            Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OfflineState extends StatelessWidget {
  const _OfflineState({required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        if (text.isNotEmpty) ...[
          Text(
            text,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: kQuranFontFamily,
              fontSize: 26,
              height: 1.7,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 20),
          Divider(color: scheme.outlineVariant.withValues(alpha: 0.4)),
          const SizedBox(height: 14),
        ],
        Icon(AppIcons.cloudOff, size: 30, color: scheme.onSurfaceVariant),
        const SizedBox(height: 10),
        Text(
          l10n.offlineAyahTitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.offlineAyahBody,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: FilledButton(
            onPressed: onRetry,
            child: Text(l10n.retry),
          ),
        ),
      ],
    );
  }
}

class _CopySheet extends StatelessWidget {
  const _CopySheet({
    required this.refLabel,
    required this.ayahText,
    required this.translation,
    required this.tafsir,
    this.tafsirRange,
  });

  final String refLabel;
  final String ayahText;
  final String? translation;
  final String? tafsir;
  final String? tafsirRange;

  Future<void> _copy(BuildContext context, String value) async {
    final l10n = AppLocalizations.of(context);
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.copied),
        duration: const Duration(milliseconds: 1200),
      ),
    );
  }

  Future<void> _share(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final parts = <String>[
      refLabel,
      ayahText,
      if (translation != null) '${l10n.translation}\n$translation',
      if (tafsir != null) '${l10n.tafsir}\n$tafsir',
    ];
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(
      ShareParams(
        subject: refLabel,
        text: parts.join('\n\n'),
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return ListView(
      shrinkWrap: true,
      primary: false,
      padding: const EdgeInsets.fromLTRB(22, 16, 12, 24),
      children: [
        Row(
          children: [
            const SizedBox(width: 48),
            Expanded(
              child: Text(
                l10n.copy,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              tooltip: l10n.share,
              onPressed: () => _share(context),
              icon: const Icon(AppIcons.share),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _CopySectionHeader(
          label: l10n.ayah,
          onCopy: () => _copy(context, ayahText),
        ),
        const SizedBox(height: 6),
        SelectableText(
          ayahText,
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.right,
          style: const TextStyle(
            fontFamily: kQuranFontFamily,
            fontSize: 24,
            height: 1.75,
          ),
        ),
        const _Rule(),
        _CopySectionHeader(
          label: l10n.translation,
          onCopy: translation == null
              ? null
              : () => _copy(context, translation!),
        ),
        const SizedBox(height: 6),
        if (translation == null)
          Text(l10n.noContent, style: muted)
        else
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: SelectableText(
              translation!,
              style: const TextStyle(fontSize: 16, height: 1.55),
            ),
          ),
        const _Rule(),
        _CopySectionHeader(
          label: l10n.tafsir,
          onCopy: tafsir == null ? null : () => _copy(context, tafsir!),
        ),
        const SizedBox(height: 6),
        if (tafsir == null)
          Text(l10n.noContent, style: muted)
        else ...[
          if (tafsirRange != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Center(
                child: Text(
                  tafsirRange!,
                  textAlign: TextAlign.center,
                  style: muted,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: SelectableText(
              tafsir!,
              style: const TextStyle(fontSize: 15.5, height: 1.65),
            ),
          ),
        ],
      ],
    );
  }
}

class _CopySectionHeader extends StatelessWidget {
  const _CopySectionHeader({required this.label, this.onCopy});

  final String label;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Text(label, style: theme.textTheme.labelMedium)),
        TextButton.icon(
          onPressed: onCopy,
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          icon: const Icon(AppIcons.copy, size: 15),
          label: Text(l10n.copy),
        ),
      ],
    );
  }
}
