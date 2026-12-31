import 'package:flutter/material.dart';
import 'package:forui/forui.dart';

import 'app_icons.dart';

/// Compact icon-only Forui button used in toolbars and sheets.
class ForuiIconButton extends StatelessWidget {
  const ForuiIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.size = 20,
    this.buttonSize = FButtonSizeVariant.xs,
    this.color,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;
  final FButtonSizeVariant buttonSize;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: tooltip,
      child: FButton(
        variant: FButtonVariant.ghost,
        size: buttonSize,
        mainAxisSize: MainAxisSize.min,
        onPress: onPressed,
        child: Icon(icon, size: size, color: color),
      ),
    );
  }
}

/// Shows a short Forui toast instead of a Material SnackBar.
void showForuiToast(
  BuildContext context,
  String message, {
  bool error = false,
}) {
  showFToast(
    context: context,
    title: Text(message),
    icon: Icon(
      error ? FLucideIcons.circleAlert : AppIcons.info,
      size: 18,
    ),
  );
}
