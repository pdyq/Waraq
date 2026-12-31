import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

import '../app/adaptive.dart';
import '../app/labels.dart';
import '../app/providers.dart';
import '../app/theme.dart';
import '../ayah/coloured_word.dart';
import '../ayah/grammar_colors.dart';
import '../ayah/tajweed_colors.dart';
import '../ayah/tajweed_text.dart';
import '../content/grammar.dart';
import '../content/quran_text.dart';
import '../content/tajweed.dart';
import '../l10n/app_localizations.dart';

class ColourGuideScreen extends ConsumerStatefulWidget {
  const ColourGuideScreen({super.key});

  /// Al-Ghashiyah 88:24. The target word at the start is shown inside the
  /// whole ayah, bounded by the suitable pauses at its beginning and end:
  /// ف and ه are attached particles, while عذب are the root letters.
  static final List<String> _exampleContext = [
    'فَيُعَذِّبُهُ',
    'ٱللَّهُ',
    'ٱلْعَذَابَ',
    'ٱلْأَكْبَرَ',
  ].map(normalizeQuranText).toList(growable: false);
  static const _exampleWord = 0;
  static const _examplePattern = 'ASRRRA';
  static const _exampleSurface = 'فيعذبه';

  static const _classSamples = {
    GrammarClass.noun: 'كِتَاب',
    GrammarClass.verb: 'عَذَّبَ',
    GrammarClass.particle: 'مِن',
  };

  @override
  ConsumerState<ColourGuideScreen> createState() => _ColourGuideScreenState();
}

class _ColourGuideScreenState extends ConsumerState<ColourGuideScreen> {
  final ValueNotifier<int> _tabs = ValueNotifier<int>(0);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final language = ref.watch(settingsProvider).uiLanguage;
    final scheme = theme.colorScheme;

    return AdaptiveScaffold(
      title: l10n.colourGuide,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: ListenableBuilder(
              listenable: _tabs,
              builder: (context, _) => Row(
                children: [
                  Expanded(
                    child: FButton(
                      variant: _tabs.value == 0
                          ? FButtonVariant.primary
                          : FButtonVariant.outline,
                      size: FButtonSizeVariant.sm,
                      onPress: () => _tabs.value = 0,
                      child: Text(l10n.guideTabTajweed),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FButton(
                      variant: _tabs.value == 1
                          ? FButtonVariant.primary
                          : FButtonVariant.outline,
                      size: FButtonSizeVariant.sm,
                      onPress: () => _tabs.value = 1,
                      child: Text(l10n.grammar),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: _tabs,
              builder: (context, _) => IndexedStack(
                index: _tabs.value,
                children: [
                  _tajweedPage(context, l10n, theme),
                  _grammarPage(context, l10n, theme, scheme, language),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tajweedPage(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
  ) {
    final rules = [
      (
        'madda',
        l10n.tajweedMadd,
        '<rule class=ham_wasl>ٱ</rule><rule class=laam_shamsiyah>ل</rule>'
            'ضّ<rule class=madda_necessary>َا</rule>ٓلّ'
            '<rule class=madda_permissible>ِي</rule>نَ',
        surahAyahLabel(context, 1, 7),
      ),
      (
        'ghunnah',
        l10n.tajweedGhunnah,
        'وَلَ<rule class=madda_normal>ـٰ</rule>كِ<rule class=ghunnah>نّ</rule>َ',
        surahAyahLabel(context, 2, 253),
      ),
      (
        'qalaqah',
        l10n.tajweedQalqalah,
        'أَحَ<rule class=qalaqah>د</rule>ٌ',
        surahAyahLabel(context, 112, 1),
      ),
      (
        'idgham',
        l10n.tajweedIdgham,
        'سِنَ<rule class=idgham_ghunnah>ةٌ</rule> '
            '<rule class=idgham_ghunnah>و</rule>َلَا '
            'نَوۡ<rule class=idgham_wo_ghunnah>مٌ\u200cۚ</rule>',
        surahAyahLabel(context, 2, 255),
      ),
      (
        'ikhafa',
        l10n.tajweedIkhfa,
        'مَ<rule class=ikhafa>ن</rule> <rule class=ikhafa>ذ</rule>َا',
        surahAyahLabel(context, 2, 255),
      ),
      (
        'iqlab',
        l10n.tajweedIqlab,
        'م<rule class=iqlab>ِنۢ</rule>',
        surahAyahLabel(context, 2, 253),
      ),
      (
        'ham_wasl',
        l10n.tajweedSilent,
        '<rule class=ham_wasl>ٱ</rule>للَّهُ',
        surahAyahLabel(context, 1, 1),
      ),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Text(l10n.tajweedHint, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 16),
        for (var i = 0; i < rules.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _TajweedRuleExample(
            rule: rules[i].$1,
            label: rules[i].$2,
            markup: rules[i].$3,
            caption: rules[i].$4,
          ),
        ],
      ],
    );
  }

  Widget _grammarPage(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    ColorScheme scheme,
    String language,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Text(l10n.colourGuideIntro, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 20),
        _ExampleCard(
          words: ColourGuideScreen._exampleContext,
          targetIndex: ColourGuideScreen._exampleWord,
          pattern: ColourGuideScreen._examplePattern,
          surface: ColourGuideScreen._exampleSurface,
        ),
        const SizedBox(height: 16),
        _LegendRow(
          color: grammarRootColorOf(context),
          label: l10n.rootLetters,
          sample: 'ع-ذ-ب',
          sampleColor: grammarRootColorOf(context),
        ),
        const SizedBox(height: 10),
        _LegendRow(
          color: grammarAffixColorOf(context),
          label: l10n.attachedParticles,
          sample: 'ف · ه',
          sampleColor: grammarAffixColorOf(context),
        ),
        const SizedBox(height: 24),
        Text(l10n.wordTypeColours, style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              for (final MapEntry(key: wordClass, value: sample)
                  in ColourGuideScreen._classSamples.entries)
                _TypeRow(
                  color: grammarClassColorOf(context, wordClass) ??
                      scheme.primary,
                  label: grammarClassLabel(wordClass, language),
                  sample: sample,
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          l10n.standaloneParticleNote,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _ExampleCard extends StatelessWidget {
  const _ExampleCard({
    required this.words,
    required this.targetIndex,
    required this.pattern,
    required this.surface,
  });

  final List<String> words;
  final int targetIndex;
  final String pattern;
  final String surface;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final style = TextStyle(
      fontFamily: kQuranFontFamily,
      fontSize: 32,
      height: 1.6,
      color: scheme.onSurface,
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Directionality(
            textDirection: TextDirection.rtl,
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 2,
              children: [
                for (var i = 0; i < words.length; i++)
                  if (i == targetIndex)
                    ColouredWord(
                      text: words[i],
                      pattern: pattern,
                      surface: surface,
                      style: style,
                      baseColor: scheme.onSurface,
                      rootColor: grammarRootColorOf(context),
                      affixColor: grammarAffixColorOf(context),
                    )
                  else
                    Text(words[i], textDirection: TextDirection.rtl, style: style),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            surahAyahLabel(context, 88, 24),
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.color,
    required this.label,
    required this.sample,
    required this.sampleColor,
  });

  final Color color;
  final String label;
  final String sample;
  final Color sampleColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
        Text(
          sample,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: kQuranFontFamily,
            fontSize: 21,
            height: 1.4,
            color: sampleColor,
          ),
        ),
      ],
    );
  }
}

class _TypeRow extends StatelessWidget {
  const _TypeRow({
    required this.color,
    required this.label,
    required this.sample,
  });

  final Color color;
  final String label;
  final String sample;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          Text(
            sample,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: kQuranFontFamily,
              fontSize: 21,
              height: 1.4,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}


class _TajweedRuleExample extends StatelessWidget {
  const _TajweedRuleExample({
    required this.rule,
    required this.label,
    required this.markup,
    required this.caption,
  });

  final String rule;
  final String label;
  final String markup;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final par = parseTajweedMarkup(markup)!;
    final dot = tajweedColorForRule(
          rule,
          dark: theme.brightness == Brightness.dark,
        ) ??
        scheme.onSurface;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
              Text(
                caption,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            label: par.text,
            child: TajweedText(
              ayah: par,
              style: const TextStyle(
                fontFamily: kQuranFontFamily,
                fontSize: 25,
                height: 1.8,
              ),
              colorOfRule: (rule) => tajweedColorOf(context, rule),
            ),
          ),
        ],
      ),
    );
  }
}
