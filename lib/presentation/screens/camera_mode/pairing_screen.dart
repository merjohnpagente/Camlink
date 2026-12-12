import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/design/app_icons.dart';
import '../../../core/design/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/models/pairing_session.dart';
import '../../state/camera_mode_controller.dart';
import '../../widgets/buttons.dart';
import '../../widgets/state_views.dart';
import '../../widgets/status_widgets.dart';

/// Camera side of pairing: temporary QR code + approve / decline requests.
class PairingScreen extends StatefulWidget {
  const PairingScreen({super.key});

  @override
  State<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends State<PairingScreen> {
  late final CameraModeController _mode;

  @override
  void initState() {
    super.initState();
    _mode = context.read<CameraModeController>();
    WidgetsBinding.instance.addPostFrameCallback((_) => _mode.beginPairing());
  }

  @override
  void dispose() {
    _mode.cancelPairing(notify: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mode = context.watch<CameraModeController>();
    final c = context.colors;

    Widget body;
    if (mode.pairingBusy && mode.pairing == null) {
      body = const LoadingView(label: 'Creating pairing code…');
    } else if (mode.pairingResult == PairingStatus.approved) {
      body = StateView(
        icon: AppIcons.check,
        tone: c.success,
        title: 'Viewer approved',
        message:
            'The viewer can now watch this camera whenever it is streaming.',
        primaryLabel: 'Done',
        onPrimary: () => Navigator.pop(context),
        secondaryLabel: 'Add another viewer',
        onSecondary: mode.beginPairing,
      );
    } else if (mode.pairingResult == PairingStatus.rejected) {
      body = StateView(
        icon: AppIcons.close,
        tone: c.error,
        title: 'Request declined',
        message: 'The viewer was not given access.',
        primaryLabel: 'Show a new code',
        onPrimary: mode.beginPairing,
      );
    } else if (mode.pairing == null) {
      body = StateView(
        icon: AppIcons.warning,
        tone: c.warning,
        title: "Couldn't create a code",
        message: mode.error ?? 'Check your connection and try again.',
        primaryLabel: 'Try again',
        onPrimary: mode.beginPairing,
      );
    } else if (mode.incomingRequest != null) {
      final r = mode.incomingRequest!;
      body = Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Space.screenH),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Allow this viewer?', style: context.text.headlineMedium),
              const SizedBox(height: Space.s),
              Text(
                '${r.viewerName ?? 'A viewer'} scanned your code and wants to watch and listen to "${r.cameraName}".',
                style: context.text.bodyMedium
                    ?.copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: Space.xxl),
              Container(
                padding: const EdgeInsets.all(Space.l),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: Corners.rm,
                  border: Border.all(color: c.divider),
                ),
                child: Row(
                  children: [
                    Avatar(
                        initials: (r.viewerName ?? '?').isEmpty
                            ? '?'
                            : (r.viewerName ?? '?')[0].toUpperCase()),
                    const SizedBox(width: Space.m),
                    Expanded(
                      child: Text(r.viewerName ?? 'Unknown viewer',
                          style: context.text.titleSmall),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.xxl),
              ClButton(
                label: 'Approve',
                loading: mode.pairingBusy,
                onPressed: mode.approveRequest,
              ),
              const SizedBox(height: Space.m),
              ClButton(
                label: 'Decline',
                kind: ClButtonKind.secondary,
                onPressed: mode.pairingBusy ? null : mode.rejectRequest,
              ),
            ],
          ),
        ),
      );
    } else {
      final expired = mode.pairingSecondsLeft <= 0;
      final payload = PairingPayload(
        sessionId: mode.pairing!.id,
        cameraId: mode.pairing!.cameraId,
      );
      body = ListView(
        padding: const EdgeInsets.all(Space.screenH),
        children: [
          Text('Pair a viewer', style: context.text.headlineMedium),
          const SizedBox(height: Space.s),
          Text(
              'On the viewer phone open CamLink → Add camera and scan this code. You will approve the connection here.',
              style: context.text.bodySmall),
          const SizedBox(height: Space.xxl),
          Center(
            child: Container(
              padding: const EdgeInsets.all(Space.l),
              decoration: BoxDecoration(
                color: Colors.white, // QR codes need a light quiet zone
                borderRadius: Corners.rl,
              ),
              child: Semantics(
                label: 'Pairing QR code for ${mode.pairing!.cameraName}',
                child: expired
                    ? SizedBox(
                        width: 220,
                        height: 220,
                        child: Center(
                          child: Text('Code expired',
                              style: context.text.titleSmall
                                  ?.copyWith(color: Colors.black54)),
                        ),
                      )
                    : QrImageView(
                        data: payload.encode(),
                        size: 220,
                        padding: EdgeInsets.zero,
                        eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square, color: Colors.black),
                        dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: Colors.black),
                      ),
              ),
            ),
          ),
          const SizedBox(height: Space.xl),
          Center(
            child: expired
                ? const StatusPill(kind: StatusKind.warning, label: 'Expired')
                : Text(
                    'Expires in ${formatDuration(Duration(seconds: mode.pairingSecondsLeft))}',
                    style: context.text.bodySmall),
          ),
          const SizedBox(height: Space.xxl),
          if (expired)
            ClButton(label: 'New code', onPressed: mode.beginPairing)
          else
            Row(
              children: [
                Icon(AppIcons.lock, size: 16, color: c.textMuted),
                const SizedBox(width: Space.s),
                Expanded(
                  child: Text(
                      'Single-use code. It stops working after 5 minutes or once a viewer scans it.',
                      style: context.text.bodySmall),
                ),
              ],
            ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Add viewer'),
        leading: ClIconButton(
          icon: AppIcons.back,
          label: 'Back',
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: AnimatedSwitcher(duration: Motion.normal, child: body),
    );
  }
}
