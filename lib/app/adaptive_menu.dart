import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'adaptive.dart';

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
    if (!useCupertino) {
      return _MaterialMenuField<T>(
        value: value,
        items: items,
        labelOf: labelOf,
        onChanged: onChanged,
        enabled: enabled,
      );
    }
    return CupertinoMenuAnchor(
      useRootOverlay: true,
      constraints: const BoxConstraints(maxHeight: 420, maxWidth: 320),
      menuChildren: [
        for (final item in items)
          CupertinoMenuItem(
            onPressed: () => onChanged(item),
            trailing: item == value
                ? const Icon(CupertinoIcons.checkmark, size: 16)
                : null,
            child: Text(
              labelOf(item),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      builder: (context, controller, child) => _MenuButton(
        label: labelOf(value),
        enabled: enabled,
        onTap: () {
          if (controller.isOpen) {
            controller.close();
          } else {
            controller.open();
          }
        },
      ),
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fill = CupertinoDynamicColor.resolve(
      CupertinoColors.secondarySystemFill,
      context,
    );
    final ink = CupertinoDynamicColor.resolve(CupertinoColors.label, context);
    final muted = CupertinoDynamicColor.resolve(
      CupertinoColors.secondaryLabel,
      context,
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onTap : null,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  color: enabled ? ink : muted,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Icon(CupertinoIcons.chevron_down, size: 12, color: muted),
          ],
        ),
      ),
    );
  }
}

class _MaterialMenuField<T> extends StatelessWidget {
  const _MaterialMenuField({
    required this.value,
    required this.items,
    required this.labelOf,
    required this.onChanged,
    required this.enabled,
  });

  final T value;
  final List<T> items;
  final String Function(T value) labelOf;
  final ValueChanged<T> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: const InputDecoration(
        isDense: true,
        border: OutlineInputBorder(),
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          isDense: true,
          items: [
            for (final item in items)
              DropdownMenuItem(
                value: item,
                child: Text(
                  labelOf(item),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: enabled
              ? (next) {
                  if (next != null) onChanged(next);
                }
              : null,
        ),
      ),
    );
  }
}
