import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/quran_meta.dart';
import '../../l10n/app_localizations.dart';
import '../../navigation/jump_sheet.dart';

class ChromeOverlay extends ConsumerWidget {
  const ChromeOverlay({
    super.key,
    required this.palette,
    required this.visible,
    required this.pages,
  });

  final MushafPalette palette;
  final bool visible;
  final List<int> pages;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final info = ref.watch(pageInfoProvider(pages.first));
    final surah = info.surah == null ? null : surahMeta(info.surah!);
    final textColor = Colors.white.withValues(alpha: 0.94);

    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        child: Column(
          children: [
            _Bar(
              palette: palette,
              edge: _BarEdge.top,
              child: Row(
                children: [
                  IconButton(
                    tooltip: l10n.jump,
                    onPressed: () => showJumpSheet(context, ref),
                    icon: Icon(Icons.grid_view_rounded, color: textColor),
                  ),
                  const Spacer(),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (surah != null)
                        Text(
                          surah.arabic,
                          style: TextStyle(
                            color: textColor,
                            fontSize: 20,
                            height: 1.2,
                            fontFamily: 'UthmanicHafs',
                          ),
                          textDirection: TextDirection.rtl,
                        ),
                      if (surah != null)
                        Text(
                          surah.latin,
                          style: TextStyle(
                            color: textColor.withValues(alpha: 0.72),
                            fontSize: 11,
                            letterSpacing: 0.6,
                          ),
                        ),
                    ],
                  ),
                  const Spacer(),
                  if (info.juz != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: kWaraqGold.withValues(alpha: 0.6),
                        ),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${l10n.juz} ${info.juz}',
                        style: TextStyle(color: textColor, fontSize: 11.5),
                      ),
                    ),
                  const SizedBox(width: 10),
                ],
              ),
            ),
            const Spacer(),
            _Bar(
              palette: palette,
              edge: _BarEdge.bottom,
              child: Row(
                children: [
                  _PageLabel(
                    text: '${l10n.page} ${pages.first}',
                    color: textColor,
                  ),
                  const Spacer(),
                  if (pages.length == 2)
                    Text(
                      '${pages.first} / ${pages.last}',
                      style: TextStyle(
                        color: textColor.withValues(alpha: 0.8),
                        fontSize: 12,
                      ),
                    )
                  else
                    Text(
                      '${l10n.ayahRange} ${_range(info.firstAyah, info.lastAyah)}',
                      style: TextStyle(
                        color: textColor.withValues(alpha: 0.8),
                        fontSize: 12,
                      ),
                    ),
                  const Spacer(),
                  IconButton(
                    tooltip: l10n.search,
                    onPressed: () => GoRouter.of(context).push('/search'),
                    icon: Icon(Icons.search, color: textColor),
                  ),
                  IconButton(
                    tooltip: l10n.settings,
                    onPressed: () => GoRouter.of(context).push('/settings'),
                    icon: Icon(Icons.tune, color: textColor),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _range(int? first, int? last) {
    if (first == null || last == null) return '—';
    if (first == last) return '$first';
    return '$first–$last';
  }
}

class _PageLabel extends StatelessWidget {
  const _PageLabel({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Text(
        text,
        style: TextStyle(
          color: color.withValues(alpha: 0.8),
          fontSize: 12,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

enum _BarEdge { top, bottom }

class _Bar extends StatelessWidget {
  const _Bar({
    required this.palette,
    required this.edge,
    required this.child,
  });

  final MushafPalette palette;
  final _BarEdge edge;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isTop = edge == _BarEdge.top;
    return Container(
      padding: EdgeInsets.only(
        top: isTop ? 4 : 2,
        bottom: isTop ? 2 : 4,
        left: 4,
        right: 4,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: isTop ? Alignment.topCenter : Alignment.bottomCenter,
          end: isTop ? Alignment.bottomCenter : Alignment.topCenter,
          colors: [
            palette.chromeSurface,
            palette.chromeSurface.withValues(alpha: 0.92),
            palette.chromeSurface.withValues(alpha: 0),
          ],
          stops: const [0, 0.72, 1],
        ),
      ),
      child: SafeArea(
        top: isTop,
        bottom: !isTop,
        child: child,
      ),
    );
  }
}
