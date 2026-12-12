import 'package:flutter/material.dart';

import '../../core/design/tokens.dart';

/// Round-rect control with an icon and a visible label (live view / camera
/// mode). 56px target, accessible toggle semantics.
class LiveControlButton extends StatelessWidget {
  const LiveControlButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.active = false,
    this.danger = false,
    this.busy = false,
    this.onDark = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool active;
  final bool danger;
  final bool busy;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final Color bg;
    final Color fg;
    if (danger) {
      bg = c.error.withValues(alpha: 0.16);
      fg = c.error;
    } else if (active) {
      bg = c.accent;
      fg = c.onAccent;
    } else {
      bg = onDark ? Colors.white.withValues(alpha: 0.14) : c.elevated;
      fg = onDark ? Colors.white : c.textPrimary;
    }
    final labelColor = onDark ? Colors.white : c.textSecondary;
    final enabled = onPressed != null && !busy;

    return Semantics(
      button: true,
      toggled: active,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled || busy ? 1 : 0.4,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              color: bg,
              borderRadius: Corners.rm,
              child: InkWell(
                borderRadius: Corners.rm,
                onTap: enabled ? onPressed : null,
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: Center(
                    child: busy
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: fg),
                          )
                        : AnimatedSwitcher(
                            duration: Motion.fast,
                            child: Icon(icon, key: ValueKey(icon), size: 22, color: fg),
                          ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(label,
                maxLines: 1,
                style: context.text.labelSmall?.copyWith(color: labelColor)),
          ],
        ),
      ),
    );
  }
}
