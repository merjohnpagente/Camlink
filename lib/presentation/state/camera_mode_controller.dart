import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/repositories/camera_repository.dart';
import '../../data/repositories/pairing_repository.dart';
import '../../data/services/camera_publisher.dart';
import '../../data/services/device_info_service.dart';
import '../../data/services/foreground_stream_service.dart';
import '../../data/services/permission_service.dart';
import '../../domain/models/activity_item.dart';
import '../../domain/models/camera_device.dart';
import '../../domain/models/pairing_session.dart';
import '../../domain/models/stream_session.dart';
import 'activity_controller.dart';
import 'auth_controller.dart';

/// This phone acting as a camera: registration, permissions, pairing,
/// streaming, connected viewers and device health. App-scoped so streaming
/// survives navigation (the foreground service keeps it alive in background).
class CameraModeController extends ChangeNotifier {
  CameraModeController({
    required this.publisher,
    required CameraRepository cameras,
    required PairingRepository pairing,
    required PermissionService permissions,
    required ForegroundStreamService foreground,
    required DeviceInfoService deviceInfo,
    required AuthController auth,
    required ActivityController activity,
    required SharedPreferences prefs,
  })  : _cameras = cameras,
        _pairing = pairing,
        _permissions = permissions,
        _foreground = foreground,
        _deviceInfo = deviceInfo,
        _auth = auth,
        _activity = activity,
        _prefs = prefs {
    publisher.onError = (m) {
      error = m;
      notifyListeners();
    };
    publisher.statusExtras = () => {'battery': batteryLevel, 'charging': charging};
    _viewersSub = publisher.viewers.listen(_onViewers);
    _auth.addListener(_onAuth);
    _onAuth();
  }

  static const _prefKey = 'this_camera_id';

  final CameraPublisher publisher;
  final CameraRepository _cameras;
  final PairingRepository _pairing;
  final PermissionService _permissions;
  final ForegroundStreamService _foreground;
  final DeviceInfoService _deviceInfo;
  final AuthController _auth;
  final ActivityController _activity;
  final SharedPreferences _prefs;

  final RTCVideoRenderer previewRenderer = RTCVideoRenderer();
  bool _rendererReady = false;

  StreamSubscription<CameraDevice?>? _cameraSub;
  StreamSubscription<List<ConnectedViewer>>? _viewersSub;
  StreamSubscription<PairingSession?>? _pairingSub;
  Timer? _heartbeat;
  Timer? _deviceTimer;
  Timer? _pairingTimer;

  // ---- registration
  CameraDevice? camera;
  bool loadingCamera = true;

  // ---- permissions
  MediaPermissions? permissions;

  // ---- streaming
  bool starting = false;
  bool streaming = false;
  String? error;
  List<ConnectedViewer> viewers = const [];

  // ---- device health
  int? batteryLevel;
  bool charging = false;
  StorageInfo? storage;

  // ---- pairing
  PairingSession? pairing;
  PairingSession? incomingRequest;
  int pairingSecondsLeft = 0;
  bool pairingBusy = false;
  PairingStatus? pairingResult; // approved / rejected after a request

  bool get isRegistered => camera != null;
  bool get isRear => publisher.isRear;
  bool get micEnabled => publisher.micEnabled;
  bool get anyViewerTalking => viewers.any((v) => v.talking);

  // ---------------------------------------------------------------- setup

  void _onAuth() {
    _cameraSub?.cancel();
    final uid = _auth.user?.uid;
    if (uid == null) {
      if (streaming) stopStreaming(); // uses `camera` below, so call it first
      camera = null;
      loadingCamera = false;
      notifyListeners();
      return;
    }
    final id = _prefs.getString('${_prefKey}_$uid');
    if (id == null) {
      camera = null;
      loadingCamera = false;
      notifyListeners();
      return;
    }
    loadingCamera = true;
    notifyListeners();
    _cameraSub = _cameras.watchCamera(id).listen((c) {
      camera = c;
      loadingCamera = false;
      notifyListeners();
    }, onError: (Object _) {
      loadingCamera = false;
      error = 'Could not load this camera. Check your connection.';
      notifyListeners();
    });
  }

  Future<void> refreshPermissions() async {
    permissions = await _permissions.status();
    notifyListeners();
  }

  Future<MediaPermissions> requestPermissions() async {
    permissions = await _permissions.requestCameraAndMicrophone();
    notifyListeners();
    return permissions!;
  }

  Future<void> openSystemSettings() => _permissions.openSettings();

  Future<bool> registerCamera(String name) async {
    error = null;
    try {
      final c = await _cameras.registerCamera(ownerUid: _auth.uid, name: name);
      await _prefs.setString('${_prefKey}_${_auth.uid}', c.id);
      camera = c;
      _onAuth();
      _activity.log(ActivityType.cameraAdded, 'This phone set up as a camera',
          detail: c.name);
      return true;
    } catch (_) {
      error = 'Could not register this camera. Check your connection and try again.';
      notifyListeners();
      return false;
    }
  }

  Future<void> rename(String name) async {
    final c = camera;
    if (c == null) return;
    await _cameras.rename(c.id, name);
  }

  // ------------------------------------------------------------- streaming

  Future<bool> startStreaming() async {
    final c = camera;
    if (c == null || starting || streaming) return false;
    starting = true;
    error = null;
    notifyListeners();
    try {
      final p = await requestPermissions();
      if (!p.allGranted) {
        error = 'Camera and microphone permissions are required to stream.';
        return false;
      }
      final fgOk = await _foreground.start();
      if (!fgOk) {
        error =
            'Android did not allow the streaming notification. Allow notifications for CamLink and try again.';
        return false;
      }
      await publisher.start(cameraId: c.id);
      if (!_rendererReady) {
        await previewRenderer.initialize();
        _rendererReady = true;
      }
      previewRenderer.srcObject = publisher.localStream;
      await _cameras.setOnline(c.id, true);
      streaming = true;
      _startTimers(c.id);
      _activity.log(ActivityType.streamStarted, 'Streaming started', detail: c.name);
      return true;
    } catch (e) {
      error = 'Could not start streaming: $e';
      await _cleanupStream(c.id);
      return false;
    } finally {
      starting = false;
      notifyListeners();
    }
  }

  Future<void> stopStreaming() async {
    final c = camera;
    if (!streaming && !publisher.isRunning) return;
    final id = c?.id;
    streaming = false;
    notifyListeners();
    if (id != null) await _cleanupStream(id);
    if (c != null) {
      _activity.log(ActivityType.streamStopped, 'Streaming stopped', detail: c.name);
    }
    notifyListeners();
  }

  Future<void> _cleanupStream(String cameraId) async {
    _heartbeat?.cancel();
    _deviceTimer?.cancel();
    try {
      await publisher.stop();
    } catch (_) {}
    previewRenderer.srcObject = null;
    try {
      await _cameras.setOnline(cameraId, false);
    } catch (_) {}
    await _foreground.stop();
    viewers = const [];
  }

  void _startTimers(String cameraId) {
    _heartbeat?.cancel();
    _heartbeat = Timer.periodic(CameraDevice.heartbeatInterval, (_) async {
      try {
        await _cameras.heartbeat(cameraId);
      } catch (_) {
        // Network blip: viewers will see the camera as offline once the
        // heartbeat is stale, which is the honest state.
      }
    });
    _refreshDevice();
    _deviceTimer?.cancel();
    _deviceTimer =
        Timer.periodic(const Duration(seconds: 30), (_) => _refreshDevice());
  }

  Future<void> _refreshDevice() async {
    batteryLevel = await _deviceInfo.batteryLevel();
    charging = await _deviceInfo.isCharging();
    storage = await _deviceInfo.storage();
    notifyListeners();
    publisher.broadcastStatus();
  }

  Future<void> loadDeviceInfo() => _refreshDevice();

  Future<void> switchCamera() async {
    try {
      await publisher.switchCamera();
    } catch (_) {
      error = 'Could not switch cameras.';
    }
    notifyListeners();
  }

  void toggleMic() {
    publisher.setMicEnabled(!publisher.micEnabled);
    notifyListeners();
  }

  Future<void> disconnectAllViewers() async {
    await publisher.disconnectAllViewers();
  }

  void _onViewers(List<ConnectedViewer> list) {
    final before = viewers.map((v) => v.sessionId).toSet();
    final after = list.map((v) => v.sessionId).toSet();
    for (final v in list.where((v) => !before.contains(v.sessionId))) {
      _activity.log(ActivityType.viewerConnected, 'Viewer connected', detail: v.name);
    }
    for (final id in before.difference(after)) {
      final gone = viewers.firstWhere((v) => v.sessionId == id);
      _activity.log(ActivityType.viewerDisconnected, 'Viewer disconnected',
          detail: gone.name);
    }
    viewers = list;
    final n = list.where((v) => v.state == 'connected').length;
    if (streaming) {
      _foreground.updateText(n == 0
          ? 'Camera and microphone are active. No viewers connected.'
          : 'Camera and microphone are active. $n viewer${n == 1 ? '' : 's'} watching.');
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------- pairing

  Future<bool> beginPairing() async {
    final c = camera;
    if (c == null) return false;
    pairingBusy = true;
    error = null;
    pairingResult = null;
    incomingRequest = null;
    notifyListeners();
    try {
      final p = await requestPermissions();
      if (!p.allGranted) {
        error = 'Camera and microphone permissions are required to pair.';
        return false;
      }
      await cancelPairing(notify: false);
      final s = await _pairing.createSession(c);
      pairing = s;
      _watchPairing(s);
      return true;
    } catch (_) {
      error = 'Could not create a pairing code. Check your connection.';
      return false;
    } finally {
      pairingBusy = false;
      notifyListeners();
    }
  }

  void _watchPairing(PairingSession s) {
    _pairingSub?.cancel();
    _pairingTimer?.cancel();
    pairingSecondsLeft = s.expiresAt.difference(DateTime.now()).inSeconds;
    _pairingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final left = pairing?.expiresAt.difference(DateTime.now()).inSeconds ?? 0;
      pairingSecondsLeft = left < 0 ? 0 : left;
      if (left <= 0 && incomingRequest == null) {
        _pairingTimer?.cancel();
        // Expired and unclaimed: remove the code so it cannot be used.
        final id = pairing?.id;
        if (id != null) _pairing.cancel(id);
      }
      notifyListeners();
    });
    _pairingSub = _pairing.watchSession(s.id).listen((session) {
      if (session == null) return;
      pairing = session;
      if (session.status == PairingStatus.requested) {
        incomingRequest = session;
      }
      notifyListeners();
    });
  }

  Future<void> approveRequest() async {
    final r = incomingRequest;
    if (r == null) return;
    pairingBusy = true;
    notifyListeners();
    try {
      await _pairing.approve(r);
      pairingResult = PairingStatus.approved;
      incomingRequest = null;
      _activity.log(ActivityType.pairingApproved, 'Viewer approved',
          detail: r.viewerName);
    } catch (_) {
      error = 'Could not approve this request. The code may have expired.';
    } finally {
      pairingBusy = false;
      notifyListeners();
    }
  }

  Future<void> rejectRequest() async {
    final r = incomingRequest;
    if (r == null) return;
    try {
      await _pairing.reject(r.id);
      pairingResult = PairingStatus.rejected;
      incomingRequest = null;
      _activity.log(ActivityType.pairingRejected, 'Viewer request declined',
          detail: r.viewerName);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> cancelPairing({bool notify = true}) async {
    _pairingSub?.cancel();
    _pairingTimer?.cancel();
    final id = pairing?.id;
    pairing = null;
    incomingRequest = null;
    if (id != null) await _pairing.cancel(id);
    if (notify) notifyListeners();
  }

  void clearError() {
    error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuth);
    _cameraSub?.cancel();
    _viewersSub?.cancel();
    _pairingSub?.cancel();
    _heartbeat?.cancel();
    _deviceTimer?.cancel();
    _pairingTimer?.cancel();
    previewRenderer.dispose();
    publisher.dispose();
    super.dispose();
  }
}
