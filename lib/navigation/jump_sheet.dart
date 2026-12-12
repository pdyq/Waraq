import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers.dart';
import '../core/quran_meta.dart';
import '../core/refs.dart';
import '../l10n/app_localizations.dart';
import '../mushaf/spread_math.dart';

Future<void> showJumpSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => const _JumpSheet(),
  );
}

class _JumpSheet extends ConsumerStatefulWidget {
  const _JumpSheet();

  @override
  ConsumerState<_JumpSheet> createState() => _JumpSheetState();
}

class _JumpSheetState extends ConsumerState<_JumpSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);
  final TextEditingController _pageController = TextEditingController();
  int _surah = 1;
  int _ayah = 1;

  @override
  void initState() {
    super.initState();
    final page = ref.read(readerProvider).page;
    _pageController.text = '$page';
  }

  @override
  void dispose() {
    _tabs.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _jumpTo(int page) {
    final clamped = page.clamp(1, kMadaniPageCount);
    ref.read(readerProvider.notifier).setPage(clamped);
    ref.read(jumpRequestProvider.notifier).state = clamped;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final atlas = ref.watch(mushafEngineProvider).atlas;
    final height = MediaQuery.sizeOf(context).height * 0.72;

    return SizedBox(
      height: height,
      child: Column(
        children: [
          TabBar(
            controller: _tabs,
            tabs: [
              Tab(text: l10n.page),
              Tab(text: l10n.surah),
              Tab(text: l10n.juz),
              Tab(text: l10n.ayah),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _pageTab(l10n),
                _surahTab(l10n, atlas.pageOfSurah),
                _juzTab(l10n, atlas.pagesOfJuz),
                _ayahTab(l10n, atlas.pageOfAyah),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pageTab(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _pageController,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.go,
            decoration: InputDecoration(
              labelText: l10n.pageNumber,
              border: const OutlineInputBorder(),
            ),
            onSubmitted: (value) {
              final parsed = int.tryParse(value);
              if (parsed != null) _jumpTo(parsed);
            },
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Center(
              child: Text(
                '1 — $kMadaniPageCount',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
          FilledButton(
            onPressed: () {
              final parsed = int.tryParse(_pageController.text);
              if (parsed != null) _jumpTo(parsed);
            },
            child: Text(l10n.jump),
          ),
        ],
      ),
    );
  }

  Widget _surahTab(AppLocalizations l10n, int Function(int) pageOfSurah) {
    return ListView.separated(
      itemCount: kSurahs.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final surah = kSurahs[index];
        return ListTile(
          leading: CircleAvatar(
            radius: 16,
            child: Text(
              '${surah.number}',
              style: const TextStyle(fontSize: 11),
            ),
          ),
          title: Text(surah.latin),
          subtitle: Text(surah.arabic, textDirection: TextDirection.rtl),
          trailing: Text(
            '${surah.ayahs}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          onTap: () => _jumpTo(pageOfSurah(surah.number)),
        );
      },
    );
  }

  Widget _juzTab(AppLocalizations l10n, List<int> Function(int) pagesOfJuz) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        childAspectRatio: 1.6,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: 30,
      itemBuilder: (context, index) {
        final juz = index + 1;
        return OutlinedButton(
          onPressed: () {
            final pages = pagesOfJuz(juz);
            if (pages.isNotEmpty) _jumpTo(pages.first);
          },
          child: Text('${l10n.juz} $juz'),
        );
      },
    );
  }

  Widget _ayahTab(AppLocalizations l10n, int Function(AyahRef) pageOfAyah) {
    final meta = surahMeta(_surah);
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<int>(
            initialValue: _surah,
            decoration: InputDecoration(
              labelText: l10n.surah,
              border: const OutlineInputBorder(),
            ),
            items: [
              for (final surah in kSurahs)
                DropdownMenuItem(
                  value: surah.number,
                  child: Text('${surah.number}. ${surah.latin}'),
                ),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                _surah = value;
                _ayah = 1;
              });
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              IconButton(
                onPressed: _ayah > 1 ? () => setState(() => _ayah--) : null,
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Expanded(
                child: Text(
                  '${l10n.ayah} $_ayah / ${meta.ayahs}',
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                onPressed:
                    _ayah < meta.ayahs ? () => setState(() => _ayah++) : null,
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
          const Spacer(),
          FilledButton(
            onPressed: () {
              _jumpTo(pageOfAyah(AyahRef(_surah, _ayah)));
            },
            child: Text(l10n.jump),
          ),
        ],
      ),
    );
  }
}
