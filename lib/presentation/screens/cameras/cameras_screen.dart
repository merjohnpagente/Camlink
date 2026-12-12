import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/design/app_icons.dart';
import '../../../core/design/tokens.dart';
import '../../../domain/models/camera_device.dart';
import '../../state/camera_mode_controller.dart';
import '../../state/cameras_controller.dart';
import '../../widgets/buttons.dart';
import '../../widgets/camera_tile.dart';
import '../../widgets/helpers.dart';
import '../../widgets/layout_widgets.dart';
import '../../widgets/state_views.dart';
import '../../widgets/status_widgets.dart';
import '../camera_mode/camera_mode_screen.dart';
import '../live/live_view_screen.dart';
import 'add_camera_screen.dart';

class CamerasScreen extends StatelessWidget {
  const CamerasScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cams = context.watch<CamerasController>();
    final mode = context.watch<CameraModeController>();

    return ListView(
      padding: const EdgeInsets.only(bottom: Space.xxl),
      children: [
        ScreenHeader(
          title: 'Cameras',
          subtitle: 'Viewer and camera modes',
          trailing: ClIconButton(
            icon: AppIcons.add,
            label: 'Add camera',
            onPressed: () =>
                Navigator.push(context, appRoute(const AddCameraScreen())),
          ),
        ),

        // Camera mode entry
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.screenH),
          child: SettingsSection(
            title: 'This phone',
            children: [
              SettingsTile(
                icon: AppIcons.smartphone,
                title: mode.isRegistered
                    ? mode.camera!.name
                    : 'Set up as camera',
                subtitle: mode.streaming
                    ? 'Streaming now'
                    : mode.isRegistered
                        ? 'Camera mode · not streaming'
                        : 'Use this phone as a security camera',
                trailing: mode.streaming
                    ? const StatusPill(kind: StatusKind.live, label: 'LIVE')
                    : null,
                onTap: () => Navigator.push(
                    context, appRoute(const CameraModeScreen())),
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.section),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.screenH),
          child: const SectionHeader(title: 'Viewing'),
        ),
        if (cams.loading)
          const Padding(
              padding: EdgeInsets.all(Space.huge), child: LoadingView())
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
            height: 280,
            child: StateView(
              icon: AppIcons.cameras,
              title: 'No cameras connected',
              message:
                  'On the camera phone choose Set up as camera, then scan its code here.',
              primaryLabel: 'Add camera',
              onPrimary: () =>
                  Navigator.push(context, appRoute(const AddCameraScreen())),
            ),
          )
        else ...[
          for (final cam in cams.cameras)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  Space.screenH, 0, Space.screenH, Space.l),
              child: CameraTile(
                camera: cam,
                thumbnail: cams.thumbnails[cam.id],
                onOpen: () =>
                    Navigator.push(context, appRoute(LiveViewScreen(camera: cam))),
                onLongPress: () => _options(context, cam),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.screenH),
            child: Text('Long-press a camera to remove it from this phone.',
                style: context.text.bodySmall),
          ),
        ],
      ],
    );
  }

  Future<void> _options(BuildContext context, CameraDevice cam) async {
    final cams = context.read<CamerasController>();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Space.screenH),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(cam.name, style: ctx.text.titleMedium),
              const SizedBox(height: Space.l),
              ClButton(
                label: 'Remove from my cameras',
                icon: AppIcons.trash,
                kind: ClButtonKind.destructive,
                onPressed: () => Navigator.pop(ctx, true),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    final sure = await confirmDialog(
      context,
      title: 'Remove ${cam.name}?',
      message:
          'You will lose access to this camera. It must be paired again to watch it.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!sure) return;
    try {
      await cams.remove(cam);
      if (context.mounted) showToast(context, '${cam.name} removed');
    } catch (_) {
      if (context.mounted) {
        showToast(context, 'Could not remove the camera.', error: true);
      }
    }
  }
}
