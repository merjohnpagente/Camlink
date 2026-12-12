import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/design/app_icons.dart';
import '../../../core/design/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/models/activity_item.dart';
import '../../../domain/models/camera_device.dart';
import '../../state/activity_controller.dart';
import '../../state/auth_controller.dart';
import '../../state/camera_mode_controller.dart';
import '../../state/cameras_controller.dart';
import '../../widgets/buttons.dart';
import '../../widgets/camera_tile.dart';
import '../../widgets/helpers.dart';
import '../../widgets/layout_widgets.dart';
import '../../widgets/state_views.dart';
import '../../widgets/status_widgets.dart';
import '../camera_mode/camera_mode_screen.dart';
import '../cameras/activity_screen.dart';
import '../cameras/add_camera_screen.dart';
import '../live/live_view_screen.dart';
import '../shell/main_shell.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final cams = context.watch<CamerasController>();
    final mode = context.watch<CameraModeController>();
    final activity = context.watch<ActivityController>();
    final c = context.colors;

    final shown = cams.cameras.take(4).toList();
    final pending = mode.incomingRequest != null;

    String subtitle;
    if (cams.loading) {
      subtitle = 'Loading your cameras…';
    } else if (cams.cameras.isEmpty) {
      subtitle = 'No cameras connected yet.';
    } else {
      subtitle =
          '${cams.onlineCount} of ${cams.cameras.length} camera${cams.cameras.length == 1 ? '' : 's'} online.';
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: Space.xxl),
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.fromLTRB(
              Space.screenH, Space.s, Space.s, 0),
          child: Row(
            children: [
              Expanded(
                child: Text('CamLink',
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleMedium),
              ),
              Stack(
                children: [
                  ClIconButton(
                    icon: AppIcons.notifications,
                    label: 'Notifications and activity',
                    onPressed: () => Navigator.push(
                        context, appRoute(const ActivityScreen())),
                  ),
                  if (pending)
                    Positioned(
                      right: 12,
                      top: 12,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                            color: c.accent, shape: BoxShape.circle),
                      ),
                    ),
                ],
              ),
              Semantics(
                button: true,
                label: 'Profile and settings',
                child: InkResponse(
                  onTap: () => context.read<ShellTabs>().go(3),
                  radius: 28,
                  child: Padding(
                    padding: const EdgeInsets.all(Space.s),
                    child: Avatar(initials: auth.initials),
                  ),
                ),
              ),
              const SizedBox(width: Space.s),
            ],
          ),
        ),
        // Greeting
        Padding(
          padding: const EdgeInsets.fromLTRB(
              Space.screenH, Space.l, Space.screenH, Space.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${greetingFor(DateTime.now())}, ${auth.displayName.split(' ').first}',
                  style: context.text.headlineMedium),
              const SizedBox(height: 4),
              Text(subtitle, style: context.text.bodySmall),
            ],
          ),
        ),

        // This phone is streaming
        if (mode.streaming)
          Padding(
            padding: const EdgeInsets.fromLTRB(
                Space.screenH, 0, Space.screenH, Space.l),
            child: _StreamingBanner(mode: mode),
          ),

        // Cameras
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.screenH),
          child: SectionHeader(
            title: 'Cameras',
            actionLabel: cams.cameras.length > 4 ? 'See all' : null,
            onAction: () => context.read<ShellTabs>().go(1),
          ),
        ),
        if (cams.loading)
          const Padding(
            padding: EdgeInsets.all(Space.huge),
            child: LoadingView(),
          )
        else if (cams.error != null)
          SizedBox(
            height: 260,
            child: StateView(
              icon: AppIcons.wifiOff,
              title: "Couldn't load cameras",
              message: cams.error!,
              primaryLabel: 'Try again',
              onPrimary: cams.retry,
            ),
          )
        else if (cams.cameras.isEmpty)
          SizedBox(
            height: 300,
            child: StateView(
              icon: AppIcons.cameras,
              title: 'No cameras connected',
              message:
                  'Pair a camera phone to watch it live. Set one up from the Cameras tab.',
              primaryLabel: 'Add camera',
              onPrimary: () =>
                  Navigator.push(context, appRoute(const AddCameraScreen())),
              secondaryLabel: 'Set up this phone as a camera',
              onSecondary: () =>
                  Navigator.push(context, appRoute(const CameraModeScreen())),
            ),
          )
        else ...[
          for (final cam in shown)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  Space.screenH, 0, Space.screenH, Space.l),
              child: CameraTile(
                camera: cam,
                thumbnail: cams.thumbnails[cam.id],
                onOpen: () => _open(context, cam),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.screenH),
            child: ClButton(
              label: 'Add camera',
              icon: AppIcons.add,
              kind: ClButtonKind.secondary,
              onPressed: () =>
                  Navigator.push(context, appRoute(const AddCameraScreen())),
            ),
          ),
        ],

        // Recent activity
        const SizedBox(height: Space.section),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.screenH),
          child: SectionHeader(
            title: 'Recent activity',
            actionLabel: activity.items.length > 4 ? 'See all' : null,
            onAction: () =>
                Navigator.push(context, appRoute(const ActivityScreen())),
          ),
        ),
        if (activity.items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.screenH),
            child: Text(
                'Activity from this phone — pairings, streams and recordings — will appear here.',
                style: context.text.bodySmall),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.screenH),
            child: Column(
              children: [
                for (final a in activity.items.take(4)) ActivityRow(item: a),
              ],
            ),
          ),
      ],
    );
  }

  void _open(BuildContext context, CameraDevice cam) {
    Navigator.push(context, appRoute(LiveViewScreen(camera: cam)));
  }
}

class _StreamingBanner extends StatelessWidget {
  const _StreamingBanner({required this.mode});
  final CameraModeController mode;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = mode.viewers.where((v) => v.state == 'connected').length;
    return Material(
      color: c.surface,
      borderRadius: Corners.rm,
      child: InkWell(
        borderRadius: Corners.rm,
        onTap: () =>
            Navigator.push(context, appRoute(const CameraModeScreen())),
        child: Container(
          padding: const EdgeInsets.all(Space.l),
          decoration: BoxDecoration(
            borderRadius: Corners.rm,
            border: Border.all(color: c.success.withValues(alpha: 0.5)),
          ),
          child: Row(
            children: [
              const StatusPill(kind: StatusKind.live, label: 'STREAMING'),
              const SizedBox(width: Space.m),
              Expanded(
                child: Text(
                    'This phone is a live camera · $n viewer${n == 1 ? '' : 's'}',
                    style: context.text.bodySmall),
              ),
              Icon(AppIcons.forward, size: 18, color: c.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class ActivityRow extends StatelessWidget {
  const ActivityRow({super.key, required this.item});
  final ActivityItem item;

  static IconData iconFor(ActivityType t) => switch (t) {
        ActivityType.pairingApproved => AppIcons.shield,
        ActivityType.pairingRejected => AppIcons.close,
        ActivityType.cameraAdded => AppIcons.cameras,
        ActivityType.streamStarted => AppIcons.video,
        ActivityType.streamStopped => AppIcons.videoOff,
        ActivityType.viewerConnected => AppIcons.eye,
        ActivityType.viewerDisconnected => AppIcons.disconnect,
        ActivityType.recordingSaved => AppIcons.record,
        ActivityType.snapshotSaved => AppIcons.snapshot,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: Corners.rs,
              border: Border.all(color: c.divider),
            ),
            child: Icon(iconFor(item.type), size: 18, color: c.textSecondary),
          ),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, style: context.text.bodyMedium),
                if (item.detail != null && item.detail!.isNotEmpty)
                  Text(item.detail!,
                      style: context.text.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          Text(formatRelative(item.at), style: context.text.labelSmall),
        ],
      ),
    );
  }
}
