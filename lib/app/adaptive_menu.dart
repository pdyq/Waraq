import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// A single-value menu that follows the platform: a Cupertino pull-down menu on
/// Apple platforms and a Material dropdown elsewhere.
class AdaptiveMenuField<T> extends StatelessWidget {
  const AdaptiveMenuField({
    super.key,
    required this.value,
    required this.items,
    required this.labelOf,
    required this.onChanged,
    this.enabled = true,
  });

  final T value;
  final List<T> items;
  final String Function(T value) labelOf;
  final ValueChanged<T> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return FSelect<T>(
      control: FSelectControl<T>.lifted(
        value: items.contains(value) ? value : null,
        onChange: (next) {
          if (next != null) onChanged(next);
        },
      ),
      items: {for (final item in items) labelOf(item): item},
      enabled: enabled,
      expands: true,
      autoHide: true,
      contentConstraints: const FAutoWidthPortalConstraints(maxHeight: 340),
    );
  }
}
