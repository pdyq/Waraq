import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/adaptive.dart';
import '../app/providers.dart';
import '../l10n/app_localizations.dart';

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final client = ref.watch(qfClientProvider);
    final theme = Theme.of(context);

    return AdaptiveScaffold(
      title: l10n.about,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Text('Waraq', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(
            'Mushaf-first Quran reader · Version 0.1.1 beta',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 24),
          Text('Built in the open', style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(
            'Waraq is completely vibe-coded: every screen, engine adapter and test '
            'in this app was written by an AI agent from the maintainer\'s prompts.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          SelectableText(
            'https://github.com/pdyq/Waraq',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 4),
          SelectableText(
            'Report an issue: https://github.com/pdyq/Waraq/issues',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 10),
          SelectableText(
            'Waraq is free software, licensed under the GNU General Public '
            'License v3.0.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          SelectableText(
            'https://www.gnu.org/licenses/gpl-3.0.html',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 4),
          SelectableText(
            'https://waraq-qf.pdyq.fyi/privacy',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 24),
          Text(l10n.sources, style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          SelectableText(
            l10n.attributionLine,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 4),
          SelectableText(
            'https://quran.foundation/',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 16),
          SelectableText(l10n.engineCredit, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 4),
          SelectableText(
            'https://quran.ws/',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 8),
          SelectableText(
            'Letter division by DigitalKhatt medinamushafanalyzer (commit 056191f), '
            'MIT licence. Copyright (c) 2023-2026 Digitalkhatt.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          SelectableText(
            'https://github.com/DigitalKhatt/medinamushafanalyzer',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 8),
          SelectableText(l10n.fontCredit, style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          SelectableText(
            'Grammar data: Quranic Arabic Corpus, morphology v0.4 '
            '(GPL-3.0, © 2011 Kais Dukes), reformatted and extended with a '
            'per-letter root/affix pattern and segment list (modified 2026-12-15). '
            'Underlying text: Tanzil Quran Text, Uthmani 1.0.2 (CC BY-ND 3.0).',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          SelectableText(
            'http://corpus.quran.com',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 20),
          _CreditsBlock(
            title: l10n.translation,
            lines: const [
              'Saheeh International (English)',
              'The Quran Foundation edition catalogue provides names and authors for every translation.',
            ],
          ),
          _CreditsBlock(
            title: l10n.tafsir,
            lines: const [
              "Al-Sa'di (Arabic, edition 91)",
              'Ibn Kathir, abridged (English, edition 169)',
              "Ma'arif al-Qur'an (English, edition 168)",
              'Tazkirul Quran (English, edition 817)',
            ],
          ),
          _CreditsBlock(
            title: l10n.reciter,
            lines: const [
              'Mishary Rashid Alafasy',
              'Abdul Basit Abdul Samad',
              'Abdurrahman As-Sudais',
              'Abu Bakr Ash-Shatri',
              'Mahmoud Khalil Al-Husary',
            ],
          ),
          _CreditsBlock(
            title: 'Mushaf',
            lines: const [
              'King Fahd Glorious Quran Printing Complex, Madani mushaf, Hafs, 1441 AH.',
              'Rendered as vectors by Quran Engine (quran.ws); pages are used under CC BY 4.0 with the in-app attribution waiver.',
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Quran Foundation content is displayed unaltered, with each edition credited above. '
            'Offline copies are maintained through the Content Sync API and refreshed at least weekly.',
            style: theme.textTheme.bodySmall,
          ),
          if (!client.isConfigured) ...[
            const SizedBox(height: 16),
            Text(
              'This build has no content service configured, so translation, tafsir and audio '
              'are limited to whatever is already cached.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CreditsBlock extends StatelessWidget {
  const _CreditsBlock({required this.title, required this.lines});

  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 0.2),
          ),
          const SizedBox(height: 6),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: SelectableText(line, style: theme.textTheme.bodySmall),
            ),
        ],
      ),
    );
  }
}
