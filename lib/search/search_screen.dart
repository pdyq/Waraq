import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

import '../app/adaptive.dart';
import '../app/labels.dart';
import '../app/numerals.dart';
import '../app/providers.dart';
import '../app/theme.dart';
import '../core/quran_meta.dart';
import '../core/refs.dart';
import '../l10n/app_localizations.dart';
import '../search/search_repository.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';
  List<SearchHit> _hits = const [];
  List<SurahMeta> _surahs = const [];
  List<String> _history = const [];
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _history = ref.read(searchRepositoryProvider).history();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 240), () => _run(value));
  }

  Future<void> _run(String value) async {
    final query = value.trim();
    if (query.isEmpty) {
      setState(() {
        _query = '';
        _hits = const [];
        _surahs = const [];
        _searching = false;
      });
      return;
    }
    setState(() {
      _query = query;
      _searching = true;
    });
    final repository = ref.read(searchRepositoryProvider);
    final surahs = searchSurahs(query);
    final hits = await Future<List<SearchHit>>(
      () => repository.search(query),
    );
    if (!mounted || _query != query) return;
    setState(() {
      _surahs = surahs;
      _hits = hits;
      _searching = false;
    });
  }

  void _recordHistory(String value) {
    final repository = ref.read(searchRepositoryProvider);
    repository.addHistory(value);
    final history = repository.history();
    if (mounted) setState(() => _history = history);
  }

  void _submit(String value) {
    _recordHistory(value);
    _run(value);
  }

  void _open(SearchHit hit) {
    _recordHistory(_query);
    final ayah = AyahRef.parse(hit.ayahKey);
    ref.read(readerProvider.notifier).setPage(hit.page);
    ref.read(readerProvider.notifier).selectAyah(ayah);
    ref.read(jumpRequestProvider.notifier).state = JumpRequest(hit.page);
    Navigator.of(context).pop();
  }

  void _openHistory(String query) {
    _controller.text = query;
    _controller.selection =
        TextSelection.collapsed(offset: _controller.text.length);
    _submit(query);
  }

  void _openSurah(SurahMeta surah) {
    _recordHistory(_query);
    final page =
        ref.read(mushafEngineProvider).atlas.pageOfSurah(surah.number);
    ref.read(readerProvider.notifier).setPage(page);
    ref.read(jumpRequestProvider.notifier).state = JumpRequest(page);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final searchField = FTextField(
      control: FTextFieldControl.managed(
        controller: _controller,
        onChange: (value) => _onChanged(value.text),
      ),
      hint: l10n.searchHint,
      autofocus: true,
      clearable: (value) => value.text.isNotEmpty,
      onSubmit: _submit,
    );
    return AdaptiveScaffold(
      middle: searchField,
      actions: const [],
      body: _buildBody(l10n),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Text(
          text,
          style: FTheme.of(context).typography.display.xs.copyWith(
                color: FTheme.of(context).colors.mutedForeground,
              ),
        ),
      );

  Widget _buildBody(AppLocalizations l10n) {
    final theme = FTheme.of(context);
    if (_query.isEmpty) {
      if (_history.isEmpty) {
        return Center(
          child: Text(
            l10n.searchHint,
            style: theme.typography.body.sm.copyWith(
              color: theme.colors.mutedForeground,
            ),
          ),
        );
      }
      return _historyList(l10n);
    }
    if (_searching) {
      return const Center(child: FCircularProgress());
    }
    if (_hits.isEmpty && _surahs.isEmpty) {
      return Center(child: Text(l10n.noResults));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        if (_surahs.isNotEmpty) ...[
          _sectionTitle(l10n.surah),
          FTileGroup(
            divider: FItemDivider.indented,
            children: [
              for (final surah in _surahs.take(6))
                FTile(
                  prefix: Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: theme.colors.secondary,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      formatNumerals(context, surah.number),
                      textAlign: TextAlign.center,
                      textHeightBehavior: const TextHeightBehavior(
                        applyHeightToFirstAscent: false,
                        applyHeightToLastDescent: false,
                      ),
                      style: theme.typography.body.sm.copyWith(
                        color: theme.colors.secondaryForeground,
                        fontWeight: FontWeight.w600,
                        height: 1,
                      ),
                    ),
                  ),
                  title: Text(surahDisplayName(context, surah.number)),
                  subtitle: isArabicUi(context)
                      ? null
                      : Text(
                          surah.arabic,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(fontFamily: kArabicFontFamily),
                        ),
                  suffix: const Icon(FLucideIcons.chevronRight, size: 18),
                  onPress: () => _openSurah(surah),
                ),
            ],
          ),
        ],
        if (_hits.isNotEmpty) ...[
          _sectionTitle(l10n.ayahRange),
          FTileGroup(
            divider: FItemDivider.indented,
            children: [
              for (final hit in _hits)
                FTile(
                  title: Text(
                    hit.text,
                    textDirection: TextDirection.rtl,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: kArabicFontFamily,
                      fontSize: 18,
                      height: 1.7,
                    ),
                  ),
                  subtitle: Text(
                    localizeNumerals(
                      context,
                      l10n.ayahWithPage(
                        hit.ayahKey,
                        l10n.pageLabel('${hit.page}'),
                      ),
                    ),
                  ),
                  onPress: () => _open(hit),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _historyList(AppLocalizations l10n) {
    final repository = ref.read(searchRepositoryProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Row(
          children: [
            Expanded(child: _sectionTitle(l10n.recentSearches)),
            FButton(
              variant: FButtonVariant.ghost,
              size: FButtonSizeVariant.sm,
              mainAxisSize: MainAxisSize.min,
              onPress: () {
                repository.clearHistory();
                setState(() => _history = const []);
              },
              child: Text(l10n.clearHistory),
            ),
          ],
        ),
        FTileGroup(
          divider: FItemDivider.indented,
          children: [
            for (final query in _history)
              FTile(
                prefix: const Icon(FLucideIcons.history, size: 18),
                title: Text(query),
                suffix: FButton(
                  variant: FButtonVariant.ghost,
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  onPress: () {
                    repository.removeHistory(query);
                    setState(() => _history = repository.history());
                  },
                  child: const Icon(FLucideIcons.x, size: 16),
                ),
                onPress: () => _openHistory(query),
              ),
          ],
        ),
      ],
    );
  }
}

