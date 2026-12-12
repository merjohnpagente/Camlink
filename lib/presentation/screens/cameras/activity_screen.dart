import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/design/app_icons.dart';
import '../../../core/design/tokens.dart';
import '../../../domain/models/pairing_session.dart';
import '../../state/activity_controller.dart';
import '../../state/camera_mode_controller.dart';
import '../../widgets/buttons.dart';
import '../../widgets/helpers.dart';
import '../../widgets/state_views.dart';
import '../camera_mode/pairing_screen.dart';
import '../home/home_screen.dart';

/// Notifications = pending pairing requests (actionable) + recent real activity.
class ActivityScreen extends StatelessWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final activity = context.watch<ActivityController>();
    final mode = context.watch<CameraModeController>();
    final c = context.colors;
    final pending = mode.incomingRequest;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Activity'),
        leading: ClIconButton(
          icon: AppIcons.back,
          label: 'Back',
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (activity.items.isNotEmpty)
            TextButton(onPressed: activity.clear, child: const Text('Clear')),
        ],
      ),
      body: (pending == null && activity.items.isEmpty)
          ? const StateView(
              icon: AppIcons.notifications,
              title: 'Nothing yet',
              message:
                  'Pairing requests, streams and recordings on this phone will show up here.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                  Space.screenH, Space.s, Space.screenH, Space.xxl),
              children: [
                if (pending != null &&
                    pending.status == PairingStatus.requested) ...[
                  Container(
                    padding: const EdgeInsets.all(Space.l),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: Corners.rm,
                      border: Border.all(color: c.accent.withValues(alpha: 0.6)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Pairing request',
                            style: context.text.titleSmall),
                        const SizedBox(height: 4),
                        Text(
                            '${pending.viewerName ?? 'A viewer'} wants to watch ${pending.cameraName}.',
                            style: context.text.bodySmall),
                        const SizedBox(height: Space.l),
                        ClButton(
                          label: 'Review request',
                          onPressed: () => Navigator.push(
                              context, appRoute(const PairingScreen())),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.section),
                ],
                for (final a in activity.items) ActivityRow(item: a),
              ],
            ),
    );
  }
}
