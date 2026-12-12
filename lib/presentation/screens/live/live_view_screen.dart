import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/design/app_icons.dart';
import '../../../core/design/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/repositories/camera_repository.dart';
import '../../../data/repositories/recording_repository.dart';
import '../../../data/repositories/signaling_repository.dart';
import '../../../data/services/permission_service.dart';
import '../../../data/services/viewer_connection.dart';
import '../../../domain/models/camera_device.dart';
import '../../../domain/models/connection_quality.dart';
import '../../state/activity_controller.dart';
import '../../state/auth_controller.dart';
import '../../state/cameras_controller.dart';
import '../../state/live_view_controller.dart';
import '../../widgets/buttons.dart';
import '../../widgets/helpers.dart';
import '../../widgets/layout_widgets.dart';
import '../../widgets/live_control_button.dart';
import '../../widgets/status_widgets.dart';

/// The live camera screen: real WebRTC video, honest connection states and
/// every control from design.md (sound, talk, record, snapshot, switch camera,
/// full screen, disconnect).
class LiveViewScreen extends StatefulWidget {
  const LiveViewScreen({super.key, required this.camera});
  final CameraDevice camera;

  @override
  State<LiveViewScreen> createState() => _LiveViewScreenState();
}

class _LiveViewScreenState extends State<LiveViewScreen> {
  late final LiveViewController _ctrl;
  bool _fullscreen = false;

  @override
  void initState() {
    super.initState();
    final cams = context.read<CamerasController>();
    _ctrl = LiveViewController(
      camera: widget.camera,
      auth: context.read<AuthController>(),
      signaling: context.read<SignalingRepository>(),
      cameras: context.read<CameraRepository>(),
      recordings: context.read<RecordingRepository>(),
      permissions: context.read<PermissionService>(),
      activity: context.read<ActivityController>(),
      config: context.read<AppConfig>(),
      onThumbnailSaved: cams.reloadThumbnail,
    );
    _ctrl.onMessage = (m, e) {
      if (mounted) showToast(context, m, error: e);
    };
    _ctrl.start();
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _toggleFullscreen() async {
    final next = !_fullscreen;
    setState(() => _fullscreen = next);
    if (next) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  Future<void> _leave() async {
    await _ctrl.disconnect();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_fullscreen) {
          await _toggleFullscreen();
        } else {
          await _leave();
        }
      },
      child: ListenableBuilder(
        listenable: _ctrl,
        builder: (context, _) {
          if (_fullscreen) return _buildFullscreen(context);
          return _buildPortrait(context);
        },
      ),
    );
  }

  // ------------------------------------------------------------- portrait

  Widget _buildPortrait(BuildContext context) {
    final c = context.colors;
    final ctrl = _ctrl;
    return Scaffold(
      appBar: AppBar(
        leading: ClIconButton(
            icon: AppIcons.back, label: 'Back', onPressed: _leave),
        title: Text(ctrl.camera.name, overflow: TextOverflow.ellipsis),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: Space.screenH),
            child: Center(child: _headerStatus(ctrl)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            Space.screenH, Space.s, Space.screenH, Space.xxl),
        children: [
          ClipRRect(
            borderRadius: Corners.rl,
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: _VideoArea(
                ctrl: ctrl,
                fullscreen: false,
                onFullscreen: _toggleFullscreen,
              ),
            ),
          ),
          if (ctrl.isLive && ctrl.quality.level == QualityLevel.poor) ...[
            const SizedBox(height: Space.m),
            const InlineBanner(
              message:
                  'Poor network connection. Video may stutter or freeze. Move closer to Wi-Fi or reduce the quality in Settings.',
            ),
          ],
          const SizedBox(height: Space.xxl),
          _ControlGrid(ctrl: ctrl, onLeave: _leave),
          const SizedBox(height: Space.section),
          const SectionHeader(title: 'Connection'),
          InfoRow(
            icon: AppIcons.network,
            label: 'Route',
            value: !ctrl.isLive
                ? '—'
                : ctrl.quality.usesRelay
                    ? 'Relayed (TURN)'
                    : 'Direct',
          ),
          InfoRow(
              icon: AppIcons.wifi,
              label: 'Quality',
              value: ctrl.isLive ? ctrl.quality.label : '—'),
          InfoRow(
            icon: AppIcons.clock,
            label: 'Latency',
            value: ctrl.isLive && ctrl.quality.rttMs != null
                ? '${ctrl.quality.rttMs!.round()} ms'
                : '—',
          ),
          InfoRow(
            icon: AppIcons.video,
            label: 'Video',
            value: ctrl.isLive && ctrl.quality.bitrateKbps != null
                ? '${ctrl.quality.fps?.round() ?? '—'} fps · ${(ctrl.quality.bitrateKbps! / 1000).toStringAsFixed(1)} Mbps'
                : '—',
          ),
          if (ctrl.isLive && ctrl.remoteFacing != null) ...[
            const SizedBox(height: Space.l),
            const SectionHeader(title: 'Camera phone'),
            InfoRow(
              icon: AppIcons.camera,
              label: 'Lens',
              value: ctrl.remoteFacing == 'rear' ? 'Rear' : 'Front',
            ),
            if (ctrl.remoteBattery != null)
              InfoRow(
                  icon: AppIcons.battery,
                  label: 'Battery',
                  value: '${ctrl.remoteBattery}%'),
          ],
          const SizedBox(height: Space.l),
          Row(
            children: [
              Icon(AppIcons.lock, size: 14, color: c.textMuted),
              const SizedBox(width: Space.s),
              Expanded(
                child: Text(
                    'The camera phone shows an on-screen indicator and notification while you watch.',
                    style: context.text.bodySmall),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _headerStatus(LiveViewController ctrl) {
    switch (ctrl.link) {
      case LinkState.live:
        return const StatusPill(kind: StatusKind.live);
      case LinkState.connecting:
      case LinkState.reconnecting:
        return const StatusPill(kind: StatusKind.connecting);
      case LinkState.failed:
        return StatusPill(
            kind: ctrl.failureReason == 'offline'
                ? StatusKind.offline
                : StatusKind.error,
            label: ctrl.failureReason == 'offline' ? 'Offline' : 'Disconnected');
      default:
        return const StatusPill(kind: StatusKind.offline, label: 'Idle');
    }
  }

  // ----------------------------------------------------------- fullscreen

  Widget _buildFullscreen(BuildContext context) {
    final ctrl = _ctrl;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          _VideoArea(
              ctrl: ctrl, fullscreen: true, onFullscreen: _toggleFullscreen),
          Positioned(
            left: 0,
            right: 0,
            bottom: Space.l,
            child: SafeArea(
              child: _ControlRow(ctrl: ctrl, onLeave: _leave, onDark: true),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Video + state overlays
// ---------------------------------------------------------------------------

class _VideoArea extends StatelessWidget {
  const _VideoArea({
    required this.ctrl,
    required this.fullscreen,
    required this.onFullscreen,
  });

  final LiveViewController ctrl;
  final bool fullscreen;
  final VoidCallback onFullscreen;

  @override
  Widget build(BuildContext context) {
    final live = ctrl.isLive;
    return Container(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Real video only while the peer connection is really connected.
          if (live)
            RTCVideoView(
              ctrl.connection.renderer,
              objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitContain,
            ),
          if (!live) _StateOverlay(ctrl: ctrl),
          if (live) ...[
            Positioned(
              left: Space.m,
              top: Space.m,
              child: Wrap(
                spacing: Space.s,
                children: [
                  const VideoBadge(kind: StatusKind.live),
                  if (ctrl.recording)
                    VideoBadge(
                      kind: StatusKind.recording,
                      label: 'REC ${formatDuration(ctrl.recordElapsed)}',
                    ),
                ],
              ),
            ),
            Positioned(
              right: Space.m,
              top: Space.m,
              child: QualityBars(quality: ctrl.quality),
            ),
            Positioned(
              left: Space.m,
              bottom: Space.m,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(Corners.s),
                ),
                child: Text(ctrl.camera.name,
                    style: context.text.labelSmall
                        ?.copyWith(color: Colors.white)),
              ),
            ),
            Positioned(
              right: Space.s,
              bottom: Space.s,
              child: Semantics(
                button: true,
                label: fullscreen ? 'Exit full screen' : 'Full screen',
                excludeSemantics: true,
                child: SizedBox(
                  width: Space.minTouch,
                  height: Space.minTouch,
                  child: IconButton(
                    onPressed: onFullscreen,
                    icon: Icon(
                        fullscreen
                            ? AppIcons.exitFullscreen
                            : AppIcons.fullscreen,
                        color: Colors.white,
                        size: 20),
                  ),
                ),
              ),
            ),
          ],
          if (!live && fullscreen)
            Positioned(
              right: Space.s,
              top: Space.s,
              child: SafeArea(
                child: ClIconButton(
                  icon: AppIcons.exitFullscreen,
                  label: 'Exit full screen',
                  color: Colors.white,
                  onPressed: onFullscreen,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StateOverlay extends StatelessWidget {
  const _StateOverlay({required this.ctrl});
  final LiveViewController ctrl;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = context.text.bodySmall?.copyWith(color: Colors.white70);
    final title = context.text.titleSmall?.copyWith(color: Colors.white);

    Widget content;
    switch (ctrl.link) {
      case LinkState.idle:
      case LinkState.connecting:
        content = _Centered(
          leading: const _Spinner(),
          title: ctrl.autoReconnecting
              ? 'Reconnecting (${ctrl.reconnectAttempt}/${LiveViewController.maxReconnects})'
              : 'Connecting to camera',
          message: 'Negotiating a secure connection…',
          titleStyle: title,
          messageStyle: style,
        );
      case LinkState.reconnecting:
        content = _Centered(
          leading: const _Spinner(),
          title: ctrl.reconnectAttempt > 0
              ? 'Reconnecting (${ctrl.reconnectAttempt}/${LiveViewController.maxReconnects})'
              : 'Connection interrupted',
          message: 'Trying to restore the stream…',
          titleStyle: title,
          messageStyle: style,
        );
      case LinkState.failed:
        final offline = ctrl.failureReason == 'offline' || !ctrl.cameraOnline;
        if (ctrl.removed) {
          content = _Centered(
            leading: Icon(AppIcons.warning, color: c.warning, size: 26),
            title: 'Camera unavailable',
            message: 'This camera was removed or you no longer have access.',
            titleStyle: title,
            messageStyle: style,
          );
        } else if (offline) {
          content = _Centered(
            leading: Icon(AppIcons.wifiOff, color: Colors.white54, size: 26),
            title: 'Camera offline',
            message:
                '${ctrl.camera.name} is not streaming. Open CamLink on that phone and start streaming.',
            titleStyle: title,
            messageStyle: style,
            action: ClButton(
                label: 'Check again',
                expand: false,
                kind: ClButtonKind.secondary,
                onPressed: ctrl.retry),
          );
        } else {
          final giveUp =
              ctrl.reconnectAttempt >= LiveViewController.maxReconnects;
          content = _Centered(
            leading: Icon(AppIcons.warning, color: c.warning, size: 26),
            title: 'Camera disconnected',
            message: (ctrl.failureReason ?? 'The connection was lost.') +
                (giveUp ? ' Automatic retries stopped.' : ''),
            titleStyle: title,
            messageStyle: style,
            action: ClButton(
                label: 'Reconnect',
                expand: false,
                onPressed: ctrl.retry),
          );
        }
      case LinkState.closed:
        content = _Centered(
          leading: Icon(AppIcons.disconnect, color: Colors.white54, size: 26),
          title: 'Disconnected',
          message: 'You disconnected from this camera.',
          titleStyle: title,
          messageStyle: style,
          action: ClButton(
              label: 'Reconnect',
              expand: false,
              kind: ClButtonKind.secondary,
              onPressed: ctrl.retry),
        );
      case LinkState.live:
        content = const SizedBox.shrink();
    }
    return AnimatedSwitcher(duration: Motion.normal, child: content);
  }
}

class _Centered extends StatelessWidget {
  const _Centered({
    required this.leading,
    required this.title,
    required this.message,
    required this.titleStyle,
    required this.messageStyle,
    this.action,
  });

  final Widget leading;
  final String title;
  final String message;
  final TextStyle? titleStyle;
  final TextStyle? messageStyle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            leading,
            const SizedBox(height: Space.m),
            Text(title, textAlign: TextAlign.center, style: titleStyle),
            const SizedBox(height: 4),
            Text(message, textAlign: TextAlign.center, style: messageStyle),
            if (action != null) ...[
              const SizedBox(height: Space.m),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();
  @override
  Widget build(BuildContext context) => const SizedBox(
      width: 24,
      height: 24,
      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white70));
}

// ---------------------------------------------------------------------------
// Controls
// ---------------------------------------------------------------------------

class _ControlGrid extends StatelessWidget {
  const _ControlGrid({required this.ctrl, required this.onLeave});
  final LiveViewController ctrl;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final items = _controls(ctrl, onLeave, onDark: false);
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: items.take(3).toList(),
        ),
        const SizedBox(height: Space.xl),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: items.skip(3).toList(),
        ),
      ],
    );
  }
}

class _ControlRow extends StatelessWidget {
  const _ControlRow({required this.ctrl, required this.onLeave, required this.onDark});
  final LiveViewController ctrl;
  final VoidCallback onLeave;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: _controls(ctrl, onLeave, onDark: onDark),
    );
  }
}

List<Widget> _controls(LiveViewController ctrl, VoidCallback onLeave,
    {required bool onDark}) {
  final live = ctrl.isLive;
  return [
    LiveControlButton(
      icon: ctrl.speakerMuted ? AppIcons.speakerOff : AppIcons.speaker,
      label: ctrl.speakerMuted ? 'Unmute' : 'Sound',
      active: ctrl.speakerMuted,
      onDark: onDark,
      onPressed: live ? ctrl.toggleSpeaker : null,
    ),
    LiveControlButton(
      icon: ctrl.talking ? AppIcons.mic : AppIcons.micOff,
      label: ctrl.talking ? 'Talking' : 'Talk',
      active: ctrl.talking,
      busy: ctrl.talkBusy,
      onDark: onDark,
      onPressed: live ? ctrl.toggleTalk : null,
    ),
    LiveControlButton(
      icon: ctrl.recording ? AppIcons.stop : AppIcons.record,
      label: ctrl.recording ? 'Stop' : 'Record',
      danger: ctrl.recording,
      onDark: onDark,
      onPressed: live ? ctrl.toggleRecording : null,
    ),
    LiveControlButton(
      icon: AppIcons.snapshot,
      label: 'Snapshot',
      onDark: onDark,
      onPressed: live ? ctrl.takeSnapshot : null,
    ),
    LiveControlButton(
      icon: AppIcons.switchCamera,
      label: 'Switch',
      onDark: onDark,
      onPressed: live ? ctrl.switchCamera : null,
    ),
    LiveControlButton(
      icon: AppIcons.disconnect,
      label: 'Disconnect',
      danger: true,
      onDark: onDark,
      onPressed: onLeave,
    ),
  ];
}
