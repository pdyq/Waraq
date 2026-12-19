import 'package:flutter/cupertino.dart' show CupertinoListTile;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../l10n/locale_names.dart';
import 'adaptive.dart';
import 'adaptive_menu.dart';
import 'app_icons.dart';
import 'choice_sheet.dart';
import 'providers.dart';
import 'theme.dart';

/// The interface-language control shared by Settings and the welcome page.
/// On Apple platforms it is a row that opens the same one-step choice sheet;
/// on Android it is the Material dropdown menu.
class LanguagePickerTile extends ConsumerWidget {
  const LanguagePickerTile({super.key, this.contentPadding});

  /// Overrides the Cupertino row padding when placed inside an already padded
  /// card. The Material dropdown ignores this.
  final EdgeInsetsGeometry? contentPadding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final uiLanguage = normalizeUiLanguage(
      settings.uiLanguage,
      includeExperimental: settings.experimentalUiTranslation,
    );
    final codes = availableUiLocaleIds(
      includeExperimental: settings.experimentalUiTranslation,
    );

    void choose(String? language) {
      if (language == null) return;
      ref
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(uiLanguage: language));
    }

    if (!useCupertino) {
      return AdaptiveMenuField<String>(
        value: uiLanguage,
        items: codes,
        labelOf: nativeLanguageName,
        onChanged: (language) => choose(language),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return CupertinoListTile(
      leading: const _LanguageIconTile(),
      padding: contentPadding ??
          const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
      title: Text(l10n.language),
      subtitle: Text(
        nativeLanguageName(uiLanguage),
        style: TextStyle(
          fontFamily: uiLanguage == 'ar' ? kArabicFontFamily : null,
          color: scheme.onSurfaceVariant,
        ),
      ),
      trailing: const Icon(AppIcons.chevronForward, size: 16),
      onTap: () async {
        final picked = await showChoice<String>(
          context,
          title: l10n.language,
          values: codes,
          labelOf: nativeLanguageName,
          initialIndex: codes.indexOf(uiLanguage),
        );
        choose(picked);
      },
    );
  }
}

class _LanguageIconTile extends StatelessWidget {
  const _LanguageIconTile();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 29,
      height: 29,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Icon(AppIcons.translate, size: 17, color: scheme.onSurface),
    );
  }
}
