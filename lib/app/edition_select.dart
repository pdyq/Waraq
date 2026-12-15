import 'package:flutter/material.dart';

import '../content/edition_picker.dart';
import '../content/models.dart';
import 'adaptive_menu.dart';

/// Language and edition on one line each: two menus per content type instead of
/// two stacked steps.
class EditionSelect extends StatelessWidget {
  const EditionSelect({
    super.key,
    required this.editions,
    required this.value,
    required this.onChanged,
  });

  final List<Edition> editions;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final list = sortedEditions(editions);
    if (list.isEmpty) return const SizedBox.shrink();
    final current = editionById(list, value) ?? list.first;
    final languages = editionLanguages(list);
    final currentLanguage = languageKey(current.language);
    final inLanguage = [
      for (final edition in list)
        if (languageKey(edition.language) == currentLanguage) edition,
    ];
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: AdaptiveMenuField<String>(
            value: currentLanguage,
            items: languages,
            labelOf: languageLabel,
            onChanged: (language) {
              if (language == currentLanguage) return;
              for (final edition in list) {
                if (languageKey(edition.language) == language) {
                  onChanged(edition.id);
                  return;
                }
              }
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: AdaptiveMenuField<int>(
            value: current.id,
            items: [for (final edition in inLanguage) edition.id],
            labelOf: (id) => editionById(inLanguage, id)?.name ?? '',
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
