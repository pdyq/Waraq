import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/adaptive.dart';
import '../app/glass.dart';
import '../app/app_icons.dart';
import '../app/providers.dart';
import '../app/theme.dart';
import '../app/theme_grid.dart';
import '../app/theme_glyph.dart';
import '../data/settings.dart';
import '../l10n/locale_names.dart';
import '../l10n/app_localizations.dart';

enum _GuideKind { tap, swipe, pinch, ayah, words, jump, listen, welcome }

class GestureGuideScreen extends ConsumerStatefulWidget {
  const GestureGuideScreen({super.key});

  @override
  ConsumerState<GestureGuideScreen> createState() => _GestureGuideScreenState();
}

class _GestureGuideScreenState extends ConsumerState<GestureGuideScreen> {
  final PageController _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() {
    ref.read(settingsProvider.notifier).setGestureHintsSeen(true);
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  void _startGuide() {
    _controller.nextPage(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final pages = <_GuidePage>[
      _GuidePage(_GuideKind.welcome, l10n.guideWelcomeTitle, l10n.guideWelcomeDetail),
      _GuidePage(_GuideKind.tap, l10n.guideControls, l10n.guideControlsDetail),
      _GuidePage(_GuideKind.swipe, l10n.guideSwipe, l10n.guideSwipeDetail),
      _GuidePage(_GuideKind.pinch, l10n.guidePinch, l10n.guidePinchDetail),
      _GuidePage(_GuideKind.ayah, l10n.guideAyah, l10n.guideAyahDetail),
      _GuidePage(_GuideKind.words, l10n.guideWords, l10n.guideWordsDetail),
      _GuidePage(_GuideKind.jump, l10n.guideJump, l10n.guideJumpDetail),
      _GuidePage(_GuideKind.listen, l10n.guideListen, l10n.guideListenDetail),
    ];
    final last = _index == pages.length - 1;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            if (!last)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _finish,
                      child: Text(l10n.gestureGuideSkip),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: pages.length,
                onPageChanged: (index) => setState(() => _index = index),
                itemBuilder: (context, index) {
                  final page = pages[index];
                  if (page.kind == _GuideKind.welcome) {
                    return _WelcomePage(onStart: _startGuide);
                  }
                  final isLast = index == pages.length - 1;
                  return LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: (constraints.maxHeight - 24).clamp(0, double.infinity),
                        ),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _GuideDiagram(kind: page.kind),
                              const SizedBox(height: 28),
                              Text(
                                page.title,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 10),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 420),
                                child: Text(
                                  page.detail,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                              if (isLast) ...[
                                const SizedBox(height: 24),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 460),
                                  child: SizedBox(
                                    width: double.infinity,
                                    child: FilledButton(
                                      onPressed: _finish,
                                      child: Text(l10n.gestureGuideDone),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Row(
                children: [
                  Row(
                    children: [
                      for (var i = 0; i < pages.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsetsDirectional.only(end: 5),
                          width: i == _index ? 18 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: i == _index
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant
                                    .withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                    ],
                  ),
                  const Spacer(),
                  if (!last && _index > 0)
                    FilledButton(
                      onPressed: () {
                        _controller.nextPage(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                        );
                      },
                      child: Text(l10n.gestureGuideNext),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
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

class _GuideSegment extends StatelessWidget {
  const _GuideSegment({required this.label, required this.glyph});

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

class _WelcomePage extends ConsumerWidget {
  const _WelcomePage({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);

    final labelStyle = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.1,
      color: scheme.onSurfaceVariant,
    );
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: (constraints.maxHeight - 32).clamp(0, double.infinity),
        ),
        child: Center(
          child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.guideWelcomeTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              l10n.guideWelcomeDetail,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 20),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final themes = <PaperTheme, Widget>{
                        PaperTheme.paper: _GuideSegment(
                          label: l10n.paper,
                          glyph: ThemeGlyph.sun,
                        ),
                        PaperTheme.sepia: _GuideSegment(
                          label: l10n.sepia,
                          glyph: ThemeGlyph.sunset,
                        ),
                        PaperTheme.evening: _GuideSegment(
                          label: l10n.evening,
                          glyph: ThemeGlyph.moonHorizon,
                        ),
                        PaperTheme.night: _GuideSegment(
                          label: l10n.night,
                          glyph: ThemeGlyph.moon,
                        ),
                      };
                      if (constraints.maxWidth < kThemeGridBreakpoint) {
                        return ThemeGrid(
                          value: settings.theme,
                          onChanged: controller.setTheme,
                          children: themes,
                        );
                      }
                      return FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: _glassSegment(
                          AdaptiveSegmented<PaperTheme>(
                            value: settings.theme,
                            transparentBackground: true,
                            childPadding: const EdgeInsets.symmetric(
                              vertical: 7,
                              horizontal: 4,
                            ),
                            onChanged: controller.setTheme,
                            children: themes,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: _glassSegment(
                      AdaptiveSegmented<String>(
                        value: normalizeUiLanguage(
                          settings.uiLanguage,
                          includeExperimental:
                              settings.experimentalUiTranslation,
                        ),
                        transparentBackground: true,
                        onChanged: (language) => controller.update(
                          (s) => s.copyWith(uiLanguage: language),
                        ),
                        children: {
                          for (final id in availableUiLocaleIds(
                            includeExperimental:
                                settings.experimentalUiTranslation,
                          ))
                            id: Text(
                              nativeLanguageName(id),
                              style: TextStyle(
                                fontFamily: id == 'ar'
                                    ? kArabicFontFamily
                                    : null,
                                fontSize: 17,
                              ),
                            ),
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.tajweed, style: labelStyle),
                    subtitle: Text(l10n.tajweedHint),
                    value: settings.tajweedColors,
                    onChanged: controller.setTajweedColors,
                  ),
                  if (settings.tajweedColors) ...[
                    SwitchListTile(
                      contentPadding: const EdgeInsets.only(left: 12),
                      title: Text(l10n.tajweedMushaf),
                      value: settings.tajweedMushaf,
                      onChanged: controller.setTajweedMushaf,
                    ),
                    SwitchListTile(
                      contentPadding: const EdgeInsets.only(left: 12),
                      title: Text(l10n.tajweedAyahView),
                      value: settings.tajweedAyahView,
                      onChanged: controller.setTajweedAyahView,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onStart,
                child: Text(l10n.gestureGuideStart),
              ),
            ),
          ),
        ],
          ),
        ),
      ),
      ),
    );
  }
}

class _GuidePage {
  const _GuidePage(this.kind, this.title, this.detail);
  final _GuideKind kind;
  final String title;
  final String detail;
}

class _GuideDiagram extends StatefulWidget {
  const _GuideDiagram({required this.kind});
  final _GuideKind kind;

  @override
  State<_GuideDiagram> createState() => _GuideDiagramState();
}

class _GuideDiagramState extends State<_GuideDiagram>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = reduceMotionOf(context);
    if (_reduceMotion) {
      _spin.stop();
      _spin.value = 0.45;
    } else if (!_spin.isAnimating) {
      _spin.repeat();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      height: 260,
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 420),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(28),
      ),
      clipBehavior: Clip.antiAlias,
      child: AnimatedBuilder(
        animation: _spin,
        builder: (context, _) {
          final t = _spin.value;
          return switch (widget.kind) {
            _GuideKind.tap => _tap(scheme, t),
            _GuideKind.swipe => _swipe(scheme, t),
            _GuideKind.pinch => _pinch(scheme, t),
            _GuideKind.ayah => _ayah(scheme, t),
            _GuideKind.words => _words(scheme, t),
            _GuideKind.jump => _jump(scheme, t),
            _GuideKind.listen => _listen(scheme, t),
            _GuideKind.welcome => const SizedBox.shrink(),
          };
        },
      ),
    );
  }

  Widget _pageCard(ColorScheme scheme, {double width = 150, double height = 190}) {
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.onSurface.withValues(alpha: 0.08)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 4; i++) ...[
            Container(
              height: 5,
              width: i == 3 ? 70 : null,
              decoration: BoxDecoration(
                color: scheme.onSurface.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            if (i != 3) const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }

  Widget _finger(ColorScheme scheme, {double size = 26}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.24),
        shape: BoxShape.circle,
        border: Border.all(color: scheme.primary.withValues(alpha: 0.8), width: 2),
      ),
    );
  }

  Widget _tap(ColorScheme scheme, double t) {
    final press = t < 0.35 ? Curves.easeOut.transform(t / 0.35) : 1.0;
    final ripple = t < 0.35 ? 0.0 : ((t - 0.35) / 0.65).clamp(0.0, 1.0);
    return Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          _pageCard(scheme),
          Opacity(
            opacity: (1 - ripple).clamp(0.0, 1.0),
            child: Container(
              width: 30 + ripple * 90,
              height: 30 + ripple * 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: scheme.primary, width: 2),
              ),
            ),
          ),
          Transform.translate(
            offset: Offset(0, 52 * (1 - press)),
            child: _finger(scheme),
          ),
        ],
      ),
    );
  }

  Widget _swipe(ColorScheme scheme, double t) {
    final slide = Curves.easeInOutCubic.transform(t);
    final x = -118.0 * slide;
    return Center(
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Transform.translate(
            offset: Offset(28 - 28 * slide, 0),
            child: Transform.rotate(
              angle: 0.04 * (1 - slide),
              child: _pageCard(scheme, width: 138, height: 178),
            ),
          ),
          Transform.translate(
            offset: Offset(x, 0),
            child: Transform.rotate(
              angle: -0.16 * slide,
              child: _pageCard(scheme, width: 138, height: 178),
            ),
          ),
          Positioned(
            bottom: 16,
            child: Transform.translate(
              offset: Offset(46 - 92 * slide, 0),
              child: _finger(scheme, size: 22),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pinch(ColorScheme scheme, double t) {
    final open = Curves.easeInOutCubic.transform(t);
    final scale = 0.78 + 0.18 * open;
    final gap = 44 + 30 * open;
    return Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.scale(
            scale: scale,
            child: _pageCard(scheme, width: 130, height: 184),
          ),
          Positioned(
            left: 100 - gap,
            child: _finger(scheme, size: 24),
          ),
          Positioned(
            right: 100 - gap,
            child: _finger(scheme, size: 24),
          ),
          Positioned(
            top: 14,
            child: Icon(
              open > 0.5 ? Icons.open_in_full_rounded : Icons.close_fullscreen_rounded,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _ayah(ColorScheme scheme, double t) {
    final sheet = (t - 0.52).clamp(0.0, 0.48) / 0.48;
    return Center(
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          _pageCard(scheme, width: 150, height: 190),
          Positioned(
            top: 58,
            child: Container(
              width: 108,
              height: 14,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Positioned(
            top: 86,
            child: SizedBox(
              width: 42,
              height: 42,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 42,
                    height: 42,
                    child: CircularProgressIndicator(
                      value: t < 0.5 ? t / 0.5 : 1,
                      strokeWidth: 2.4,
                    ),
                  ),
                  _finger(scheme, size: 20),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: -28 + 58 * sheet,
            child: Container(
              width: 172,
              height: 96,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: scheme.onSurface.withValues(alpha: 0.08)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 18,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 58,
                    height: 7,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (var i = 0; i < 3; i++) ...[
                    Container(
                      height: 5,
                      width: i == 2 ? 92 : null,
                      decoration: BoxDecoration(
                        color: scheme.onSurface.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    if (i != 2) const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _words(ColorScheme scheme, double t) {
    final words = ['ٱللَّهُ', 'لَآ', 'إِلَٰهَ', 'إِلَّا'];
    final active = (t * words.length).floor().clamp(0, words.length - 1);
    return Center(
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 0; i < words.length; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: i == active
                    ? scheme.primary.withValues(alpha: 0.2)
                    : scheme.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: i == active
                      ? scheme.primary
                      : scheme.onSurface.withValues(alpha: 0.08),
                ),
              ),
              child: Text(
                words[i],
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontSize: 22,
                  fontFamily: 'Amiri',
                  color: scheme.onSurface,
                ),
              ),
            ),
        ],
        ),
      ),
    );
  }

  Widget _jump(ColorScheme scheme, double t) {
    final cursor = Curves.easeInOutCubic.transform(t);
    return Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          _pageCard(scheme, width: 150, height: 190),
          Positioned(
            top: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Icon(
                Icons.menu_book_rounded,
                size: 14,
                color: scheme.onPrimary,
              ),
            ),
          ),
          Positioned(
            bottom: 12,
            child: Container(
              width: 110,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.onSurface.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Align(
                alignment: Alignment(-1 + 2 * cursor, 0),
                child: Container(
                  width: 26,
                  height: 14,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: scheme.surface, width: 2),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 6,
            child: Transform.translate(
              offset: Offset(-48 + 96 * cursor, 0),
              child: _finger(scheme, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _listen(ColorScheme scheme, double t) {
    final bars = [0.35, 0.85, 0.55, 0.95, 0.45];
    return Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          _pageCard(scheme, width: 150, height: 190),
          Positioned(
            top: 52,
            child: Container(
              width: 100,
              height: 14,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Positioned(
            bottom: 14,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    AppIcons.play,
                    color: scheme.onPrimary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 10),
                for (var i = 0; i < bars.length; i++)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    width: 4,
                    height: 10 +
                        22 *
                            bars[i] *
                            (0.55 +
                                0.45 *
                                    math.sin((t + i / bars.length) * math.pi * 2).abs()),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(4),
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
