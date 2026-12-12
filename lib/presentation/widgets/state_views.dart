import 'package:flutter/material.dart';

import '../../core/design/tokens.dart';
import 'buttons.dart';

/// Centered empty / error / permission state. One layout for all of them so
/// they feel like part of the same product.
class StateView extends StatelessWidget {
  const StateView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.tone,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
            horizontal: Space.huge, vertical: Space.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: Corners.rl,
                border: Border.all(color: c.divider),
              ),
              child: Icon(icon, size: 24, color: tone ?? c.textSecondary),
            ),
            const SizedBox(height: Space.xxl),
            Text(title,
                textAlign: TextAlign.center, style: context.text.titleMedium),
            const SizedBox(height: Space.s),
            Text(message,
                textAlign: TextAlign.center, style: context.text.bodySmall),
            if (primaryLabel != null) ...[
              const SizedBox(height: Space.xxl),
              ClButton(
                  label: primaryLabel!, onPressed: onPrimary, expand: false),
            ],
            if (secondaryLabel != null) ...[
              const SizedBox(height: Space.s),
              ClButton(
                label: secondaryLabel!,
                onPressed: onSecondary,
                kind: ClButtonKind.text,
                expand: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.label});
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          if (label != null) ...[
            const SizedBox(height: Space.l),
            Text(label!, style: context.text.bodySmall),
          ],
        ],
      ),
    );
  }
}
