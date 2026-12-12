import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../audio/mini_player.dart';
import '../../ayah/ayah_sheet.dart';
import '../../core/refs.dart';
import '../../data/settings.dart';
import '../engine/mushaf_engine.dart';
import '../spread_math.dart';
import 'chrome_overlay.dart';
import 'mushaf_page_slot.dart';

class MushafScreen extends ConsumerStatefulWidget {
  const MushafScreen({super.key});

  @override
  ConsumerState<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends ConsumerState<MushafScreen> {
  late final PageController _controller;

  @override
  void initState() {
    super.initState();
    final page = ref.read(readerProvider).page;
    _controller = PageController(initialPage: spreadIndexForPage(page));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateToPage(int page) {
    if (!_controller.hasClients) return;
    _controller.animateToPage(
      spreadIndexForPage(page),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = ref.watch(mushafReadyProvider);
    final reader = ref.watch(readerProvider);
    final settings = ref.watch(settingsProvider);
    final palette = paletteFor(settings.theme);

    ref.listen<int?>(jumpRequestProvider, (previous, next) {
      if (next == null) return;
      _animateToPage(next);
      ref.read(jumpRequestProvider.notifier).state = null;
    });

    return Scaffold(
      backgroundColor: palette.paper,
      body: ready.when(
        loading: () => const _BootScreen(),
        error: (error, stack) => _BootError(error: error),
        data: (_) => SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return PageView.builder(
                      controller: _controller,
                      reverse: true,
                      itemCount: spreadCount(),
                      onPageChanged: (index) => ref
                          .read(readerProvider.notifier)
                          .setPage(firstPageOfSpreadIndex(index)),
                      itemBuilder: (context, index) {
                        final pages = pagesForSpreadIndex(index);
                        return _SpreadView(
                          pages: pages,
                          palette: palette,
                          settings: settings,
                          activeAyah: reader.activeAyah,
                          onToggleChrome: () =>
                              ref.read(readerProvider.notifier).toggleChrome(),
                          onAyahLongPress: (hit) => _openAyah(hit),
                        );
                      },
                    );
                  },
                ),
              ),
              ChromeOverlay(
                palette: palette,
                visible: reader.chromeVisible,
                pages: pagesForSpreadIndex(reader.spreadIndex),
              ),
              const Align(
                alignment: Alignment.bottomCenter,
                child: MiniPlayer(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openAyah(AyahHit hit) {
    ref.read(readerProvider.notifier).selectAyah(hit.ayah);
    showAyahSheet(context, ref, hit.ayah);
  }
}

class _SpreadView extends StatelessWidget {
  const _SpreadView({
    required this.pages,
    required this.palette,
    required this.settings,
    required this.activeAyah,
    required this.onToggleChrome,
    required this.onAyahLongPress,
  });

  final List<int> pages;
  final MushafPalette palette;
  final WaraqSettings settings;
  final AyahRef? activeAyah;
  final VoidCallback onToggleChrome;
  final ValueChanged<AyahHit> onAyahLongPress;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isSpread = pages.length == 2;
    final spec = MushafViewSpec(
      padTop: size.height * 0.055,
      padBottom: size.height * 0.045,
      padSide: isSpread ? 10 : size.width * 0.035,
      fillHeight: true,
      paper: palette.paper,
      ink: palette.ink,
    );

    Widget slot(int page) => MushafPageSlot(
          page: page,
          spec: spec,
          activeAyah: activeAyah,
          showPageNumber: settings.alwaysShowPageNumber,
          palette: palette,
          onTap: onToggleChrome,
          onAyahLongPress: onAyahLongPress,
        );

    if (!isSpread) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          textDirection: TextDirection.rtl,
          children: [
            Expanded(child: slot(pages.first)),
            const SizedBox.shrink(),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          Expanded(child: slot(pages[0])),
          const _Gutter(),
          Expanded(child: slot(pages[1])),
        ],
      ),
    );
  }
}

class _Gutter extends StatelessWidget {
  const _Gutter();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      margin: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerRight,
          end: Alignment.centerLeft,
          colors: [
            Colors.black.withValues(alpha: 0.07),
            Colors.transparent,
            Colors.black.withValues(alpha: 0.07),
          ],
        ),
      ),
    );
  }
}

class _BootScreen extends StatelessWidget {
  const _BootScreen();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SizedBox(
        width: 28,
        height: 28,
        child: CircularProgressIndicator(strokeWidth: 2.4),
      ),
    );
  }
}

class _BootError extends ConsumerWidget {
  const _BootError({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'The mushaf could not be opened.',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            '$error',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => ref.invalidate(mushafReadyProvider),
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}
