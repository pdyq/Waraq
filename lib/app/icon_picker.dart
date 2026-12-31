import 'package:flutter/material.dart';
import 'package:forui/forui.dart';

import '../data/settings.dart';
import '../l10n/app_localizations.dart';

const _pickerOrder = [
  AppIconChoice.daylight,
  AppIconChoice.sunset,
  AppIconChoice.evening,
  AppIconChoice.midnight,
];

String appIconAsset(AppIconChoice choice) =>
    'assets/images/app_icons/${choice.name}.png';

String appIconLabel(AppLocalizations l10n, AppIconChoice choice) =>
    switch (choice) {
      AppIconChoice.sunset => l10n.sepia,
      AppIconChoice.daylight => l10n.paper,
      AppIconChoice.evening => l10n.evening,
      AppIconChoice.midnight => l10n.night,
    };

Future<AppIconChoice?> showAppIconPicker(
  BuildContext context, {
  required AppIconChoice value,
}) {
  return showFSheet<AppIconChoice>(
    context: context,
    side: FLayout.btt,
    useSafeArea: true,
    mainAxisMaxRatio: 0.6,
    builder: (ctx) {
      final theme = FTheme.of(ctx);
      final l10n = AppLocalizations.of(ctx);
      final cancelLabel = MaterialLocalizations.of(ctx).cancelButtonLabel;
      return SafeArea(
        top: false,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: theme.colors.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.appIcon,
                        style: theme.typography.display.sm.copyWith(
                          fontWeight: FontWeight.w600,
                          color: theme.colors.foreground,
                        ),
                      ),
                    ),
                    FButton(
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.sm,
                      mainAxisSize: MainAxisSize.min,
                      onPress: () => Navigator.of(ctx).pop(),
                      child: Text(cancelLabel),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Flexible(
                  child: SingleChildScrollView(
                    child: FTileGroup(
                      divider: FItemDivider.indented,
                      children: [
                        for (final choice in _pickerOrder)
                          FTile(
                            prefix: ClipRRect(
                              borderRadius: BorderRadius.circular(9),
                              child: Image.asset(
                                appIconAsset(choice),
                                width: 32,
                                height: 32,
                                filterQuality: FilterQuality.medium,
                              ),
                            ),
                            title: Text(appIconLabel(l10n, choice)),
                            selected: choice == value,
                            suffix: choice == value
                                ? Icon(FLucideIcons.check, size: 18)
                                : null,
                            onPress: () => Navigator.of(ctx).pop(choice),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
