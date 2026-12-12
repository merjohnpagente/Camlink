import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../../core/design/app_icons.dart';
import '../../../core/design/tokens.dart';
import '../../../data/repositories/pairing_repository.dart';
import '../../../data/services/permission_service.dart';
import '../../../domain/models/activity_item.dart';
import '../../../domain/models/pairing_session.dart';
import '../../state/activity_controller.dart';
import '../../state/auth_controller.dart';
import '../../widgets/buttons.dart';
import '../../widgets/state_views.dart';

enum _Step { permission, scanning, checking, waiting, approved, rejected, expired, error }

/// Viewer side of pairing: scan the camera's QR, request access, wait for the
/// camera owner to approve it.
class AddCameraScreen extends StatefulWidget {
  const AddCameraScreen({super.key});

  @override
  State<AddCameraScreen> createState() => _AddCameraScreenState();
}

class _AddCameraScreenState extends State<AddCameraScreen> {
  final MobileScannerController _scanner = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  _Step _step = _Step.permission;
  PermState _perm = PermState.denied;
  String _message = '';
  String? _cameraName;
  StreamSubscription<PairingSession?>? _sub;
  bool _handled = false;

  @override
  void initState() {
    super.initState();
    _checkPermission();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _scanner.dispose();
    super.dispose();
  }

  Future<void> _checkPermission() async {
    final svc = context.read<PermissionService>();
    var p = (await svc.status()).camera;
    if (p != PermState.granted) p = await svc.requestCamera();
    if (!mounted) return;
    setState(() {
      _perm = p;
      _step = p == PermState.granted ? _Step.scanning : _Step.permission;
    });
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handled || _step != _Step.scanning) return;
    final raw = capture.barcodes
        .map((b) => b.rawValue)
        .firstWhere((v) => v != null, orElse: () => null);
    if (raw == null) return;
    final payload = PairingPayload.tryParse(raw);
    if (payload == null) {
      setState(() {
        _message = 'That QR code is not a CamLink pairing code.';
      });
      return;
    }
    _handled = true;
    await _scanner.stop();
    await _pair(payload);
  }

  Future<void> _pair(PairingPayload payload) async {
    setState(() => _step = _Step.checking);
    final repo = context.read<PairingRepository>();
    final auth = context.read<AuthController>();
    try {
      final session = await repo.fetchSession(payload.sessionId);
      if (!mounted) return;
      if (session == null || session.cameraId != payload.cameraId) {
        return _fail(_Step.expired,
            'This pairing code is no longer valid. Ask the camera phone for a new one.');
      }
      if (session.isExpired() || session.status != PairingStatus.pending) {
        return _fail(_Step.expired,
            'This pairing code has expired or was already used. Show a new code on the camera phone.');
      }
      _cameraName = session.cameraName;
      await repo.claim(
        sessionId: session.id,
        viewerUid: auth.uid,
        viewerName: auth.displayName,
      );
      if (!mounted) return;
      setState(() => _step = _Step.waiting);
      _sub = repo.watchSession(session.id).listen((s) {
        if (s == null) return;
        if (s.status == PairingStatus.approved) {
          _sub?.cancel();
          context
              .read<ActivityController>()
              .log(ActivityType.cameraAdded, 'Camera added', detail: s.cameraName);
          setState(() => _step = _Step.approved);
        } else if (s.status == PairingStatus.rejected) {
          _sub?.cancel();
          setState(() => _step = _Step.rejected);
        }
      }, onError: (Object _) {
        _fail(_Step.error, 'Lost connection while waiting for approval.');
      });
    } on FirebaseException catch (e) {
      if (!mounted) return;
      _fail(
          _Step.error,
          e.code == 'permission-denied'
              ? 'This code cannot be used. It may have expired or been claimed by another phone.'
              : 'Could not reach CamLink. Check your connection and try again.');
    } catch (_) {
      if (!mounted) return;
      _fail(_Step.error, 'Something went wrong while pairing.');
    }
  }

  void _fail(_Step step, String message) {
    setState(() {
      _step = step;
      _message = message;
    });
  }

  Future<void> _restart() async {
    _sub?.cancel();
    _handled = false;
    _message = '';
    await _scanner.start();
    if (mounted) setState(() => _step = _Step.scanning);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add camera'),
        leading: ClIconButton(
          icon: AppIcons.back,
          label: 'Back',
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: AnimatedSwitcher(
        duration: Motion.normal,
        child: switch (_step) {
          _Step.permission => StateView(
              key: const ValueKey('perm'),
              icon: AppIcons.cameraOff,
              title: 'Camera access needed',
              message:
                  'CamLink uses the camera only to scan the pairing code. Nothing is recorded.',
              primaryLabel: _perm == PermState.permanentlyDenied
                  ? 'Open Android settings'
                  : 'Allow camera',
              onPrimary: _perm == PermState.permanentlyDenied
                  ? () => context.read<PermissionService>().openSettings()
                  : _checkPermission,
              tone: c.warning,
            ),
          _Step.scanning => _ScanView(
              key: const ValueKey('scan'),
              controller: _scanner,
              onDetect: _onDetect,
              message: _message,
            ),
          _Step.checking => const LoadingView(
              key: ValueKey('check'), label: 'Checking pairing code…'),
          _Step.waiting => StateView(
              key: const ValueKey('wait'),
              icon: AppIcons.clock,
              title: 'Waiting for approval',
              message:
                  'Approve "${_cameraName ?? 'this viewer'}" on the camera phone to finish pairing.',
              secondaryLabel: 'Cancel',
              onSecondary: () => Navigator.pop(context),
            ),
          _Step.approved => StateView(
              key: const ValueKey('ok'),
              icon: AppIcons.check,
              tone: c.success,
              title: 'Camera connected',
              message:
                  '${_cameraName ?? 'The camera'} is now in your cameras. It appears online when it is streaming.',
              primaryLabel: 'Done',
              onPrimary: () => Navigator.pop(context),
            ),
          _Step.rejected => StateView(
              key: const ValueKey('no'),
              icon: AppIcons.close,
              tone: c.error,
              title: 'Request declined',
              message: 'The camera owner declined this pairing request.',
              primaryLabel: 'Scan again',
              onPrimary: _restart,
            ),
          _Step.expired || _Step.error => StateView(
              key: const ValueKey('err'),
              icon: AppIcons.warning,
              tone: c.warning,
              title: _step == _Step.expired ? 'Code not valid' : "Couldn't pair",
              message: _message,
              primaryLabel: 'Scan again',
              onPrimary: _restart,
              secondaryLabel: 'Close',
              onSecondary: () => Navigator.pop(context),
            ),
        },
      ),
    );
  }
}

class _ScanView extends StatelessWidget {
  const _ScanView({
    super.key,
    required this.controller,
    required this.onDetect,
    required this.message,
  });

  final MobileScannerController controller;
  final void Function(BarcodeCapture) onDetect;
  final String message;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(Space.screenH),
            child: ClipRRect(
              borderRadius: Corners.rl,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(controller: controller, onDetect: onDetect),
                  Center(
                    child: Container(
                      width: 240,
                      height: 240,
                      decoration: BoxDecoration(
                        borderRadius: Corners.rl,
                        border: Border.all(color: c.accent, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
              Space.screenH, 0, Space.screenH, Space.xxl),
          child: Column(
            children: [
              Text('Scan the code on the camera phone',
                  style: context.text.titleSmall),
              const SizedBox(height: 4),
              Text(
                message.isEmpty
                    ? 'On that phone open CamLink → Cameras → Set up as camera → Add viewer.'
                    : message,
                textAlign: TextAlign.center,
                style: context.text.bodySmall
                    ?.copyWith(color: message.isEmpty ? null : c.warning),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
