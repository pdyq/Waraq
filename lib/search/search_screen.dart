import 'dart:async';

import 'package:flutter/cupertino.dart'
    show
        CupertinoButton,
        CupertinoListSection,
        CupertinoListTile,
        CupertinoSearchTextField;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/adaptive.dart';
import '../app/app_icons.dart';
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
    final searchField = useCupertino
        ? CupertinoSearchTextField(
            controller: _controller,
            autofocus: true,
            placeholder: l10n.searchHint,
            onChanged: _onChanged,
            onSubmitted: _submit,
          )
        : TextField(
            controller: _controller,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: _onChanged,
            onSubmitted: _submit,
            decoration: InputDecoration(
              hintText: l10n.searchHint,
              border: InputBorder.none,
            ),
          );
    return AdaptiveScaffold(
      middle: searchField,
      actions: [
        if (!useCupertino && _controller.text.isNotEmpty)
          IconButton(
            tooltip: l10n.close,
            onPressed: () {
              _controller.clear();
              _run('');
            },
            icon: const Icon(AppIcons.clear),
          ),
      ],
      body: _buildBody(l10n),
    );
  }

  Widget _buildBody(AppLocalizations l10n) {
    if (_query.isEmpty) {
      if (_history.isEmpty) {
        return Center(
          child: Text(
            l10n.searchHint,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        );
      }
      return _historyList(l10n);
    }
    if (_searching) {
      return const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2.2),
        ),
      );
    }
    if (_hits.isEmpty && _surahs.isEmpty) {
      return Center(child: Text(l10n.noResults));
    }
    if (useCupertino) return _cupertinoResults(l10n);
    return ListView(
      children: [
        if (_surahs.isNotEmpty) ...[
          _SectionHeader(text: l10n.surah),
          for (final surah in _surahs.take(6))
            ListTile(
              leading: CircleAvatar(
                radius: 15,
                child: Text(formatNumerals(context, surah.number),
                    style: const TextStyle(fontSize: 10.5)),
              ),
              title: Text(surahDisplayName(context, surah.number)),
              subtitle: isArabicUi(context)
                  ? null
                  : Text(
                      surah.arabic,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(fontFamily: kArabicFontFamily),
                    ),
              onTap: () => _openSurah(surah),
            ),
        ],
        if (_hits.isNotEmpty) ...[
          _SectionHeader(text: l10n.ayahRange),
          for (final hit in _hits)
            ListTile(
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
              onTap: () => _open(hit),
            ),
        ],
      ],
    );
  }

  Widget _historyList(AppLocalizations l10n) {
    final repository = ref.read(searchRepositoryProvider);
    if (useCupertino) {
      return ListView(
        children: [
          CupertinoListSection.insetGrouped(
            header: Row(
              children: [
                const Spacer(),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 0),
                  onPressed: () {
                    repository.clearHistory();
                    setState(() => _history = const []);
                  },
                  child: Text(l10n.clearHistory),
                ),
              ],
            ),
            children: [
              for (final query in _history)
                CupertinoListTile(
                  leading: const Icon(AppIcons.history),
                  title: Text(query),
                  trailing: CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 0),
                    onPressed: () {
                      repository.removeHistory(query);
                      setState(() => _history = repository.history());
                    },
                    child: const Icon(AppIcons.close, size: 18),
                  ),
                  onTap: () => _openHistory(query),
                ),
            ],
          ),
        ],
      );
    }
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.recentSearches,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        letterSpacing: 0.2,
                      ),
                ),
              ),
              TextButton(
                onPressed: () {
                  repository.clearHistory();
                  setState(() => _history = const []);
                },
                child: Text(l10n.clearHistory),
              ),
            ],
          ),
        ),
        for (final query in _history)
          ListTile(
            leading: const Icon(AppIcons.history),
            title: Text(query),
            trailing: IconButton(
              tooltip: l10n.close,
              onPressed: () {
                repository.removeHistory(query);
                setState(() => _history = repository.history());
              },
              icon: const Icon(AppIcons.close, size: 18),
            ),
            onTap: () => _openHistory(query),
          ),
      ],
    );
  }

  Widget _cupertinoResults(AppLocalizations l10n) {
    return ListView(
      children: [
        if (_surahs.isNotEmpty)
          CupertinoListSection.insetGrouped(
            header: Text(l10n.surah),
            children: [
              for (final surah in _surahs.take(6))
                CupertinoListTile(
                  leading: Text(formatNumerals(context, surah.number)),
                  title: Text(surahDisplayName(context, surah.number)),
                  subtitle: isArabicUi(context)
                      ? null
                      : Text(
                          surah.arabic,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(fontFamily: kArabicFontFamily),
                        ),
                  onTap: () => _openSurah(surah),
                ),
            ],
          ),
        if (_hits.isNotEmpty)
          CupertinoListSection.insetGrouped(
            header: Text(l10n.ayahRange),
            children: [
              for (final hit in _hits)
                CupertinoListTile(
                  title: Text(
                    hit.text,
                    textDirection: TextDirection.rtl,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: kArabicFontFamily),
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
                  onTap: () => _open(hit),
                ),
            ],
          ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              letterSpacing: 0.2,
            ),
      ),
    );
  }
}
