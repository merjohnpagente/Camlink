import 'package:flutter/material.dart';

import '../../core/design/app_icons.dart';
import '../../core/design/tokens.dart';
import '../../domain/models/connection_quality.dart';

enum StatusKind { live, online, offline, connecting, warning, error, recording }

/// Dot + label. Colours carry meaning but the text always says it too.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.kind, this.label, this.compact = false});

  final StatusKind kind;
  final String? label;
  final bool compact;

  Color _color(CamColors c) => switch (kind) {
        StatusKind.live => c.success,
        StatusKind.online => c.success,
        StatusKind.offline => c.textMuted,
        StatusKind.connecting => c.warning,
        StatusKind.warning => c.warning,
        StatusKind.error => c.error,
        StatusKind.recording => c.error,
      };

  String get _defaultLabel => switch (kind) {
        StatusKind.live => 'LIVE',
        StatusKind.online => 'Online',
        StatusKind.offline => 'Offline',
        StatusKind.connecting => 'Connecting',
        StatusKind.warning => 'Attention',
        StatusKind.error => 'Error',
        StatusKind.recording => 'REC',
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = _color(c);
    final text = label ?? _defaultLabel;
    return Semantics(
      label: 'Status: $text',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: context.text.labelSmall?.copyWith(
              color: kind == StatusKind.offline ? c.textSecondary : color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Small label chip used over video (LIVE / REC).
class VideoBadge extends StatelessWidget {
  const VideoBadge({super.key, required this.kind, this.label});
  final StatusKind kind;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(Corners.s),
      ),
      child: StatusPill(kind: kind, label: label),
    );
  }
}

/// Four-bar signal indicator driven by real connection stats.
class QualityBars extends StatelessWidget {
  const QualityBars({super.key, required this.quality, this.showLabel = true});
  final ConnectionQuality quality;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = switch (quality.level) {
      QualityLevel.excellent || QualityLevel.good => c.success,
      QualityLevel.fair => c.warning,
      QualityLevel.poor => c.error,
      QualityLevel.unknown => c.textMuted,
    };
    return Semantics(
      label: 'Connection quality: ${quality.label}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(Corners.s),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 4; i++)
              Padding(
                padding: const EdgeInsets.only(right: 2),
                child: Container(
                  width: 3,
                  height: 5.0 + i * 3,
                  decoration: BoxDecoration(
                    color: i < quality.bars ? color : Colors.white24,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ),
            if (showLabel) ...[
              const SizedBox(width: 6),
              Text(quality.label,
                  style: context.text.labelSmall?.copyWith(color: Colors.white)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Inline message strip (permission hints, errors, warnings).
class InlineBanner extends StatelessWidget {
  const InlineBanner({
    super.key,
    required this.message,
    this.kind = StatusKind.warning,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final StatusKind kind;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = kind == StatusKind.error ? c.error : c.warning;
    return Container(
      padding: const EdgeInsets.all(Space.l),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: Corners.rs,
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(AppIcons.warning, size: 18, color: color),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(message, style: context.text.bodyMedium),
                if (actionLabel != null && onAction != null)
                  Padding(
                    padding: const EdgeInsets.only(top: Space.s),
                    child: GestureDetector(
                      onTap: onAction,
                      behavior: HitTestBehavior.opaque,
                      child: ConstrainedBox(
                        constraints:
                            const BoxConstraints(minHeight: Space.minTouch - 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          widthFactor: 1,
                          child: Text(actionLabel!,
                              style: context.text.titleSmall
                                  ?.copyWith(color: c.accent)),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Initials avatar.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.initials, this.size = 36});
  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.elevated,
        shape: BoxShape.circle,
        border: Border.all(color: c.divider),
      ),
      child: Text(initials,
          style: context.text.labelSmall
              ?.copyWith(color: c.textPrimary, fontWeight: FontWeight.w600)),
    );
  }
}
