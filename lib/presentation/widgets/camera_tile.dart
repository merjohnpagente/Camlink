import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/design/app_icons.dart';
import '../../core/design/tokens.dart';
import '../../core/utils/formatters.dart';
import '../../domain/models/camera_device.dart';
import 'status_widgets.dart';

/// Camera card: last REAL frame (or an honest placeholder), name, status,
/// last-active time and a quick view action. It never shows a fake live feed.
class CameraTile extends StatelessWidget {
  const CameraTile({
    super.key,
    required this.camera,
    required this.onOpen,
    this.thumbnail,
    this.onLongPress,
  });

  final CameraDevice camera;
  final File? thumbnail;
  final VoidCallback onOpen;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final online = camera.isOnline();
    final last = online ? 'Active now' : 'Last active ${formatRelative(camera.lastActive ?? camera.heartbeat)}';

    return Semantics(
      button: true,
      label:
          '${camera.name}, ${online ? 'online' : 'offline'}. $last. Open camera.',
      excludeSemantics: true,
      child: Material(
        color: c.surface,
        borderRadius: Corners.rm,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          onLongPress: onLongPress,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: Corners.rm,
              border: Border.all(color: c.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: _Thumb(file: thumbnail, dimmed: !online),
                ),
                Padding(
                  padding: const EdgeInsets.all(Space.l),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(camera.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.titleSmall),
                            const SizedBox(height: 6),
                            StatusPill(
                                kind: online
                                    ? StatusKind.online
                                    : StatusKind.offline),
                            const SizedBox(height: 4),
                            Text(last, style: context.text.bodySmall),
                          ],
                        ),
                      ),
                      const SizedBox(width: Space.m),
                      Container(
                        height: 40,
                        padding:
                            const EdgeInsets.symmetric(horizontal: Space.l),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: online ? c.accent : c.elevated,
                          borderRadius: Corners.rs,
                        ),
                        child: Text(
                          'View',
                          style: context.text.titleSmall?.copyWith(
                              color: online ? c.onAccent : c.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.file, required this.dimmed});
  final File? file;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (file == null) {
      return Container(
        color: c.elevated,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.videoOff, size: 24, color: c.textMuted),
            const SizedBox(height: 6),
            Text('No preview yet', style: context.text.labelSmall),
          ],
        ),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.file(file!,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => Container(color: c.elevated)),
        if (dimmed) Container(color: Colors.black.withValues(alpha: 0.45)),
        Positioned(
          left: Space.m,
          bottom: Space.m,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text('Last saved frame',
                style: context.text.labelSmall?.copyWith(color: Colors.white)),
          ),
        ),
      ],
    );
  }
}
