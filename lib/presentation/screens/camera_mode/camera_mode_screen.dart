import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:provider/provider.dart';

import '../../../core/design/app_icons.dart';
import '../../../core/design/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../state/camera_mode_controller.dart';
import '../../widgets/buttons.dart';
import '../../widgets/helpers.dart';
import '../../widgets/inputs.dart';
import '../../widgets/layout_widgets.dart';
import '../../widgets/live_control_button.dart';
import '../../widgets/state_views.dart';
import '../../widgets/status_widgets.dart';
import 'pairing_screen.dart';

/// Camera mode: set up this phone, then stream with an unmistakable
/// "streaming" interface and an always-available Stop button.
class CameraModeScreen extends StatefulWidget {
  const CameraModeScreen({super.key});

  @override
  State<CameraModeScreen> createState() => _CameraModeScreenState();
}

class _CameraModeScreenState extends State<CameraModeScreen> {
  final _name = TextEditingController(text: 'My camera');

  @override
  void initState() {
    super.initState();
    final mode = context.read<CameraModeController>();
    mode.refreshPermissions();
    mode.loadDeviceInfo();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mode = context.watch<CameraModeController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Camera mode'),
        leading: ClIconButton(
          icon: AppIcons.back,
          label: 'Back',
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: mode.loadingCamera
          ? const LoadingView()
          : !mode.isRegistered
              ? _Setup(controller: _name)
              : _Streaming(mode: mode),
    );
  }
}

// ---------------------------------------------------------------------------
// Setup (name this camera)
// ---------------------------------------------------------------------------

class _Setup extends StatefulWidget {
  const _Setup({required this.controller});
  final TextEditingController controller;

  @override
  State<_Setup> createState() => _SetupState();
}

class _SetupState extends State<_Setup> {
  bool _busy = false;

  Future<void> _create() async {
    final name = widget.controller.text.trim();
    if (name.isEmpty) return;
    setState(() => _busy = true);
    final mode = context.read<CameraModeController>();
    final ok = await mode.registerCamera(name);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) showToast(context, mode.error ?? 'Could not set up camera', error: true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const steps = [
      'Name this camera.',
      'Allow camera and microphone access.',
      'Show the pairing code to your viewer phone.',
      'Approve the connection on this phone.',
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(
          Space.screenH, Space.s, Space.screenH, Space.xxl),
      children: [
        Text('Set up as camera', style: context.text.headlineMedium),
        const SizedBox(height: Space.s),
        Text(
            'This phone will stream its camera and microphone to viewers you approve. A notification and an on-screen indicator are always visible while it streams.',
            style: context.text.bodySmall),
        const SizedBox(height: Space.section),
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.m),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.divider),
                  ),
                  child: Text('${i + 1}', style: context.text.labelSmall),
                ),
                const SizedBox(width: Space.m),
                Expanded(child: Text(steps[i], style: context.text.bodyMedium)),
              ],
            ),
          ),
        const SizedBox(height: Space.l),
        ClTextField(
          label: 'Camera name',
          hint: 'e.g. Front door',
          controller: widget.controller,
          maxLength: 40,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _create(),
        ),
        const SizedBox(height: Space.xxl),
        ClButton(label: 'Continue', loading: _busy, onPressed: _create),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Registered camera: preview, status, viewers, controls
// ---------------------------------------------------------------------------

class _Streaming extends StatelessWidget {
  const _Streaming({required this.mode});
  final CameraModeController mode;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final perms = mode.permissions;
    final denied = perms != null && !perms.allGranted;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
          Space.screenH, Space.s, Space.screenH, Space.xxl),
      children: [
        // Preview
        ClipRRect(
          borderRadius: Corners.rl,
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(color: Colors.black),
                if (mode.streaming)
                  RTCVideoView(
                    mode.previewRenderer,
                    objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                    mirror: !mode.isRear,
                  )
                else
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(AppIcons.cameraOff,
                            size: 28, color: Colors.white54),
                        const SizedBox(height: Space.s),
                        Text('Camera is not streaming',
                            style: context.text.bodySmall
                                ?.copyWith(color: Colors.white70)),
                      ],
                    ),
                  ),
                if (mode.streaming)
                  const Positioned(
                    left: Space.m,
                    top: Space.m,
                    child: VideoBadge(
                        kind: StatusKind.live, label: 'STREAMING'),
                  ),
                if (mode.streaming)
                  Positioned(
                    right: Space.m,
                    top: Space.m,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(Corners.s),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                              mode.micEnabled
                                  ? AppIcons.mic
                                  : AppIcons.micOff,
                              size: 14,
                              color: mode.micEnabled
                                  ? Colors.white
                                  : c.warning),
                          const SizedBox(width: 6),
                          Text(mode.micEnabled ? 'Mic on' : 'Mic muted',
                              style: context.text.labelSmall
                                  ?.copyWith(color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Space.l),

        // Identity + status
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(mode.camera!.name, style: context.text.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                      mode.streaming
                          ? 'Visible to approved viewers'
                          : 'Not visible to anyone',
                      style: context.text.bodySmall),
                ],
              ),
            ),
            StatusPill(
              kind: mode.streaming
                  ? StatusKind.live
                  : mode.starting
                      ? StatusKind.connecting
                      : StatusKind.offline,
              label: mode.streaming
                  ? 'Streaming'
                  : mode.starting
                      ? 'Starting'
                      : 'Stopped',
            ),
          ],
        ),
        const SizedBox(height: Space.l),

        if (denied) ...[
          InlineBanner(
            message: perms.anyPermanentlyDenied
                ? 'Camera or microphone access is blocked. Enable both in Android settings to stream.'
                : 'CamLink needs camera and microphone access to stream.',
            actionLabel:
                perms.anyPermanentlyDenied ? 'Open settings' : 'Allow access',
            onAction: perms.anyPermanentlyDenied
                ? mode.openSystemSettings
                : mode.requestPermissions,
          ),
          const SizedBox(height: Space.l),
        ],
        if (mode.error != null) ...[
          InlineBanner(
            message: mode.error!,
            kind: StatusKind.error,
            actionLabel: 'Dismiss',
            onAction: mode.clearError,
          ),
          const SizedBox(height: Space.l),
        ],

        // Primary action
        if (mode.streaming)
          SizedBox(
            height: Space.buttonHeight + 2,
            child: FilledButton.icon(
              onPressed: () => _confirmStop(context, mode),
              style: FilledButton.styleFrom(
                backgroundColor: c.error,
                foregroundColor: c.background,
                minimumSize: const Size.fromHeight(Space.buttonHeight + 2),
              ),
              icon: Icon(AppIcons.stop, size: 18),
              label: const Text('Stop streaming'),
            ),
          )
        else
          ClButton(
            label: 'Start streaming',
            icon: AppIcons.video,
            loading: mode.starting,
            onPressed: mode.startStreaming,
          ),

        const SizedBox(height: Space.xxl),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            LiveControlButton(
              icon: mode.micEnabled ? AppIcons.mic : AppIcons.micOff,
              label: mode.micEnabled ? 'Mute mic' : 'Unmute mic',
              active: !mode.micEnabled,
              onPressed: mode.streaming ? mode.toggleMic : null,
            ),
            LiveControlButton(
              icon: AppIcons.switchCamera,
              label: mode.isRear ? 'Use front' : 'Use rear',
              onPressed: mode.streaming ? mode.switchCamera : null,
            ),
            LiveControlButton(
              icon: AppIcons.qr,
              label: 'Add viewer',
              onPressed: () =>
                  Navigator.push(context, appRoute(const PairingScreen())),
            ),
          ],
        ),

        const SizedBox(height: Space.section),
        const SectionHeader(title: 'Connected viewers'),
        if (mode.anyViewerTalking)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.m),
            child: InlineBanner(
              message: 'A viewer is speaking through this phone’s speaker.',
              kind: StatusKind.warning,
            ),
          ),
        if (!mode.streaming)
          Text('Start streaming to accept viewers.',
              style: context.text.bodySmall)
        else if (mode.viewers.isEmpty)
          Text('No one is watching right now.', style: context.text.bodySmall)
        else
          for (final v in mode.viewers)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.s),
              child: Row(
                children: [
                  Avatar(
                      initials: v.name.isEmpty ? '?' : v.name[0].toUpperCase()),
                  const SizedBox(width: Space.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(v.name, style: context.text.bodyMedium),
                        Text('Since ${formatRelative(v.since)}',
                            style: context.text.bodySmall),
                      ],
                    ),
                  ),
                  if (v.talking)
                    Padding(
                      padding: const EdgeInsets.only(right: Space.m),
                      child: Icon(AppIcons.mic, size: 16, color: c.warning),
                    ),
                  StatusPill(
                    kind: v.state == 'connected'
                        ? StatusKind.online
                        : StatusKind.connecting,
                    label: v.state == 'connected'
                        ? 'Connected'
                        : v.state == 'reconnecting'
                            ? 'Reconnecting'
                            : 'Connecting',
                  ),
                ],
              ),
            ),

        const SizedBox(height: Space.section),
        const SectionHeader(title: 'This phone'),
        InfoRow(
          icon: AppIcons.battery,
          label: 'Battery',
          value: mode.batteryLevel == null
              ? '—'
              : '${mode.batteryLevel}%${mode.charging ? ' · charging' : ''}',
        ),
        InfoRow(
          icon: AppIcons.storage,
          label: 'Free storage',
          value: mode.storage == null
              ? '—'
              : '${formatBytes(mode.storage!.freeBytes)} of ${formatBytes(mode.storage!.totalBytes)}',
        ),
        InfoRow(
          icon: AppIcons.mic,
          label: 'Microphone',
          value: !mode.streaming
              ? 'Off'
              : mode.micEnabled
                  ? 'Live'
                  : 'Muted',
        ),
      ],
    );
  }

  Future<void> _confirmStop(
      BuildContext context, CameraModeController mode) async {
    // Stopping must always be one tap away; confirm only when someone watches.
    if (mode.viewers.isEmpty) {
      await mode.stopStreaming();
      return;
    }
    final ok = await confirmDialog(
      context,
      title: 'Stop streaming?',
      message:
          '${mode.viewers.length} viewer${mode.viewers.length == 1 ? ' is' : 's are'} watching. They will be disconnected.',
      confirmLabel: 'Stop',
      destructive: true,
    );
    if (ok) await mode.stopStreaming();
  }
}
