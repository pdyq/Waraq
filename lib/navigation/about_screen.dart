import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/adaptive.dart';
import '../app/app_info.dart';
import '../app/providers.dart';
import '../l10n/app_localizations.dart';

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  Future<void> _open(BuildContext context, String url) async {
    try {
      final ok = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (ok || !context.mounted) return;
    } on Object {
      if (!context.mounted) return;
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).noContent)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final client = ref.watch(qfClientProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final body = theme.textTheme.bodyMedium?.copyWith(
      fontSize: 14.5,
      height: 1.5,
    );
    final link = body?.copyWith(
      color: scheme.primary,
      fontWeight: FontWeight.w500,
    );
    final heading = theme.textTheme.titleMedium?.copyWith(
      fontSize: 16.5,
      fontWeight: FontWeight.w600,
    );

    return AdaptiveScaffold(
      title: l10n.about,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Text(
            'Waraq',
            style: theme.textTheme.titleLarge?.copyWith(
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.aboutTagline(kWaraqVersion),
            style: body,
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FButton(
                size: FButtonSizeVariant.sm,
                mainAxisSize: MainAxisSize.min,
                prefix: const Icon(FLucideIcons.messageCircle, size: 16),
                onPress: () => _open(context, kWaraqIssuesUrl),
                child: Text(l10n.sendFeedback),
              ),
              FButton(
                variant: FButtonVariant.outline,
                size: FButtonSizeVariant.sm,
                mainAxisSize: MainAxisSize.min,
                prefix: const Icon(FLucideIcons.code, size: 16),
                onPress: () => _open(context, kWaraqRepoUrl),
                child: Text(l10n.aboutSource),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            l10n.aboutOpenTitle,
            style: heading,
          ),
          const SizedBox(height: 6),
          Text(l10n.aboutOpenBody, style: body),
          const SizedBox(height: 4),
          SelectableText(
            kWaraqRepoUrl,
            style: link,
          ),
          const SizedBox(height: 10),
          SelectableText(
            l10n.aboutGpl,
            style: body,
          ),
          const SizedBox(height: 4),
          SelectableText(
            kWaraqLicenseUrl,
            style: link,
          ),
          const SizedBox(height: 4),
          SelectableText(
            kWaraqPrivacyUrl,
            style: link,
          ),
          const SizedBox(height: 24),
          Text(
            l10n.sources,
            style: heading,
          ),
          const SizedBox(height: 10),
          SelectableText(
            l10n.attributionLine,
            style: body,
          ),
          const SizedBox(height: 4),
          SelectableText(
            'https://quran.foundation/',
            style: link,
          ),
          const SizedBox(height: 16),
          SelectableText(l10n.engineCredit, style: body),
          const SizedBox(height: 4),
          SelectableText(
            'https://quran.ws/',
            style: link,
          ),
          const SizedBox(height: 8),
          SelectableText(
            l10n.aboutDigitalKhatt,
            style: body,
          ),
          const SizedBox(height: 4),
          SelectableText(
            'https://github.com/DigitalKhatt/medinamushafanalyzer',
            style: link,
          ),
          const SizedBox(height: 8),
          SelectableText(l10n.aboutPageTurn, style: body),
          const SizedBox(height: 4),
          SelectableText(
            'https://github.com/resengi/page_turn_animation',
            style: link,
          ),
          const SizedBox(height: 8),
          SelectableText(l10n.aboutGruvbox, style: body),
          const SizedBox(height: 4),
          SelectableText(
            'https://github.com/morhetz/gruvbox',
            style: link,
          ),
          const SizedBox(height: 8),
          SelectableText(l10n.aboutFlexoki, style: body),
          const SizedBox(height: 4),
          SelectableText(
            'https://github.com/kepano/flexoki',
            style: link,
          ),
          const SizedBox(height: 8),
          SelectableText(l10n.fontCredit, style: body),
          const SizedBox(height: 8),
          SelectableText(
            l10n.aboutGrammar,
            style: body,
          ),
          const SizedBox(height: 4),
          SelectableText(
            'http://corpus.quran.com',
            style: link,
          ),
          const SizedBox(height: 20),
          _CreditsBlock(
            title: l10n.translation,
            lines: [
              'Saheeh International (English)',
              l10n.aboutFoundationCatalogue,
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
            title: l10n.mushafTitle,
            lines: [
              l10n.aboutMushafLine1,
              l10n.aboutMushafLine2,
            ],
          ),
          const SizedBox(height: 16),
          Text(
            l10n.aboutQfNote,
            style: body,
          ),
          if (!client.isConfigured) ...[
            const SizedBox(height: 16),
            Text(
              l10n.aboutNoService,
              style: body?.copyWith(color: scheme.error),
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
    final body = theme.textTheme.bodyMedium?.copyWith(
      fontSize: 14.5,
      height: 1.5,
    );
    final heading = theme.textTheme.titleMedium?.copyWith(
      fontSize: 16.5,
      fontWeight: FontWeight.w600,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: heading),
          const SizedBox(height: 6),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: SelectableText(line, style: body),
            ),
        ],
      ),
    );
  }
}
