import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/locale_names.dart';
import 'providers.dart';

/// Interface-language selector shared by Settings and the welcome guide.
class LanguagePickerTile extends ConsumerWidget {
  const LanguagePickerTile({super.key, this.contentPadding});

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
    return FSelect<String>(
      control: FSelectControl<String>.lifted(
        value: codes.contains(uiLanguage) ? uiLanguage : codes.first,
        onChange: (language) {
          if (language == null) return;
          ref
              .read(settingsProvider.notifier)
              .update((s) => s.copyWith(uiLanguage: language));
        },
      ),
      items: {for (final code in codes) nativeLanguageName(code): code},
      expands: true,
      autoHide: true,
      contentConstraints: const FAutoWidthPortalConstraints(maxHeight: 280),
      label: Text(l10n.language),
    );
  }
}
