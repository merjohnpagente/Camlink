import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/design/app_icons.dart';
import '../../../core/design/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/models/recording_item.dart';
import '../../state/recordings_controller.dart';
import '../../widgets/helpers.dart';
import '../../widgets/layout_widgets.dart';
import '../../widgets/state_views.dart';
import 'playback_screen.dart';

Future<void> exportRecording(BuildContext context, RecordingItem item) async {
  try {
    await Share.shareXFiles(
      [XFile(item.videoPath, mimeType: 'video/mp4')],
      subject: '${item.cameraName} recording',
    );
  } catch (_) {
    if (context.mounted) {
      showToast(context, 'Could not export this recording.', error: true);
    }
  }
}

Future<void> deleteRecording(BuildContext context, RecordingItem item) async {
  final ok = await confirmDialog(
    context,
    title: 'Delete recording?',
    message:
        '${item.cameraName} · ${formatDateTime(item.startedAt)} will be permanently removed from this phone.',
    confirmLabel: 'Delete',
    destructive: true,
  );
  if (!ok || !context.mounted) return;
  await context.read<RecordingsController>().delete(item);
  if (context.mounted) showToast(context, 'Recording deleted');
}

class RecordingsScreen extends StatelessWidget {
  const RecordingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<RecordingsController>();

    Widget body;
    if (ctrl.loading && ctrl.items.isEmpty) {
      body = const LoadingView();
    } else if (ctrl.error != null) {
      body = StateView(
        icon: AppIcons.warning,
        title: "Couldn't load recordings",
        message: ctrl.error!,
        primaryLabel: 'Try again',
        onPrimary: ctrl.load,
      );
    } else if (ctrl.items.isEmpty) {
      body = const StateView(
        icon: AppIcons.recordings,
        title: 'No recordings yet',
        message:
            'While watching a camera, tap Record to save video to this phone.',
      );
    } else {
      body = RefreshIndicator(
        onRefresh: ctrl.load,
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(
              Space.screenH, 0, Space.screenH, Space.xxl),
          itemCount: ctrl.items.length,
          separatorBuilder: (_, __) => const SizedBox(height: Space.l),
          itemBuilder: (_, i) => _RecordingRow(item: ctrl.items[i]),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ScreenHeader(
          title: 'Recordings',
          subtitle: ctrl.items.isEmpty
              ? 'Saved on this phone'
              : '${ctrl.items.length} on this phone · ${formatBytes(ctrl.recordingsBytes)}',
        ),
        Expanded(child: body),
      ],
    );
  }
}

class _RecordingRow extends StatelessWidget {
  const _RecordingRow({required this.item});
  final RecordingItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label:
          'Recording from ${item.cameraName}, ${formatDateTime(item.startedAt)}, ${formatDuration(item.duration)}. Play.',
      excludeSemantics: true,
      child: Material(
        color: c.surface,
        borderRadius: Corners.rm,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
              context, appRoute(PlaybackScreen(item: item))),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: Corners.rm,
              border: Border.all(color: c.divider),
            ),
            padding: const EdgeInsets.all(Space.m),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: Corners.rs,
                  child: SizedBox(
                    width: 104,
                    height: 66,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (item.thumbnailPath != null)
                          Image.file(File(item.thumbnailPath!),
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  Container(color: c.elevated))
                        else
                          Container(
                            color: c.elevated,
                            child: Icon(AppIcons.play,
                                size: 20, color: c.textMuted),
                          ),
                        Positioned(
                          right: 4,
                          bottom: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(formatDuration(item.duration),
                                style: context.text.labelSmall
                                    ?.copyWith(color: Colors.white)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: Space.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.cameraName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleSmall),
                      const SizedBox(height: 2),
                      Text(formatDateTime(item.startedAt),
                          style: context.text.bodySmall),
                      Text(formatBytes(item.sizeBytes),
                          style: context.text.labelSmall),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Recording options',
                  color: c.elevated,
                  icon: Icon(Icons.more_vert, color: c.textSecondary, size: 20),
                  onSelected: (v) {
                    if (v == 'export') exportRecording(context, item);
                    if (v == 'delete') deleteRecording(context, item);
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'export',
                      child: Row(children: [
                        Icon(AppIcons.share, size: 18, color: c.textPrimary),
                        const SizedBox(width: Space.m),
                        const Text('Export'),
                      ]),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(children: [
                        Icon(AppIcons.trash, size: 18, color: c.error),
                        const SizedBox(width: Space.m),
                        Text('Delete', style: TextStyle(color: c.error)),
                      ]),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
