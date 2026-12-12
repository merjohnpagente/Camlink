import 'package:flutter/material.dart';

import '../../core/design/app_icons.dart';
import '../../core/design/tokens.dart';

enum ClButtonKind { primary, secondary, destructive, text }

/// The one button used across CamLink: 52px high, 12px radius.
class ClButton extends StatelessWidget {
  const ClButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.kind = ClButtonKind.primary,
    this.loading = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final ClButtonKind kind;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = onPressed != null && !loading;

    Widget content = loading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: kind == ClButtonKind.primary ? c.onAccent : c.accent,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18),
                const SizedBox(width: Space.s),
              ],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
          );

    final VoidCallback? cb = enabled ? onPressed : null;
    final Widget button;
    switch (kind) {
      case ClButtonKind.primary:
        button = FilledButton(onPressed: cb, child: content);
      case ClButtonKind.secondary:
        button = OutlinedButton(onPressed: cb, child: content);
      case ClButtonKind.destructive:
        button = OutlinedButton(
          onPressed: cb,
          style: OutlinedButton.styleFrom(
            foregroundColor: c.error,
            side: BorderSide(color: c.error.withValues(alpha: 0.5)),
          ),
          child: content,
        );
      case ClButtonKind.text:
        button = TextButton(onPressed: cb, child: content);
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: expand
          ? SizedBox(width: double.infinity, child: button)
          : button,
    );
  }
}

/// 48px icon-only button (app bars, sheets).
class ClIconButton extends StatelessWidget {
  const ClIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: label,
      iconSize: AppIcons.size,
      constraints: const BoxConstraints(
          minWidth: Space.minTouch, minHeight: Space.minTouch),
      color: color ?? context.colors.textPrimary,
      icon: Icon(icon),
    );
  }
}
