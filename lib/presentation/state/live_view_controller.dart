import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/camera_repository.dart';
import '../../data/repositories/recording_repository.dart';
import '../../data/repositories/signaling_repository.dart';
import '../../data/services/live_recorder.dart';
import '../../data/services/permission_service.dart';
import '../../data/services/viewer_connection.dart';
import '../../core/config/app_config.dart';
import '../../domain/models/activity_item.dart';
import '../../domain/models/camera_device.dart';
import '../../domain/models/connection_quality.dart';
import '../../domain/models/recording_item.dart';
import 'activity_controller.dart';
import 'auth_controller.dart';

/// One live viewing session of one camera.
class LiveViewController extends ChangeNotifier {
  LiveViewController({
    required CameraDevice camera,
    required AuthController auth,
    required SignalingRepository signaling,
    required CameraRepository cameras,
    required RecordingRepository recordings,
    required PermissionService permissions,
    required ActivityController activity,
    required AppConfig config,
    this.onThumbnailSaved,
  })  : camera = camera,
        _cameras = cameras,
        _recordings = recordings,
        _permissions = permissions,
        _activity = activity,
        _config = config,
        connection = ViewerConnection(
          cameraId: camera.id,
          viewerUid: auth.uid,
          viewerName: auth.displayName,
          signaling: signaling,
          config: config,
        ) {
    connection.onState = _onLinkState;
    connection.onQuality = (q) {
      quality = q;
      notifyListeners();
    };
    connection.onControl = _onControl;
    _cameraSub = _cameras.watchCamera(camera.id).listen((c) {
      if (c == null) {
        removed = true;
      } else {
        this.camera = c;
      }
      _maybeReconnect();
      notifyListeners();
    });
    _ticker = Timer.periodic(const Duration(seconds: 5), (_) => notifyListeners());
  }

  static const maxReconnects = 5;

  CameraDevice camera;
  final CameraRepository _cameras;
  final RecordingRepository _recordings;
  final PermissionService _permissions;
  final ActivityController _activity;
  final AppConfig _config;
  final ViewerConnection connection;
  final LiveRecorder _recorder = LiveRecorder();
  final Future<void> Function(String cameraId)? onThumbnailSaved;

  StreamSubscription<CameraDevice?>? _cameraSub;
  Timer? _ticker;
  Timer? _reconnectTimer;
  Timer? _recordTimer;

  LinkState link = LinkState.idle;
  String? failureReason;
  ConnectionQuality quality = ConnectionQuality.unknown;
  bool removed = false; // camera deleted / access revoked

  bool speakerMuted = false;
  bool talking = false;
  bool talkBusy = false;

  bool recording = false;
  Duration recordElapsed = Duration.zero;

  // Reported by the camera over the data channel.
  String? remoteFacing; // 'rear' | 'front'
  int? remoteBattery;
  bool? remoteMicOn;

  int reconnectAttempt = 0;
  bool _userDisconnected = false;
  bool _disposed = false;

  /// UI hook for toasts: (message, isError).
  void Function(String message, bool isError)? onMessage;

  bool get cameraOnline => camera.isOnline();
  bool get isLive => link == LinkState.live;
  bool get isBusy => link == LinkState.connecting || link == LinkState.reconnecting;
  bool get autoReconnecting => reconnectAttempt > 0 && isBusy;

  // -------------------------------------------------------------- lifecycle

  Future<void> start() async {
    _userDisconnected = false;
    reconnectAttempt = 0;
    failureReason = null;
    if (!camera.isOnline()) {
      link = LinkState.failed;
      failureReason = 'offline';
      notifyListeners();
      return;
    }
    await connection.connect();
  }

  Future<void> retry() async {
    _reconnectTimer?.cancel();
    await start();
  }

  Future<void> disconnect() async {
    _userDisconnected = true;
    _reconnectTimer?.cancel();
    await _finishRecording();
    await _saveThumbnail();
    await connection.disconnect();
  }

  void _onLinkState(LinkState state, String? reason) {
    link = state;
    if (state == LinkState.live) {
      reconnectAttempt = 0;
      failureReason = null;
      quality = ConnectionQuality.unknown;
    }
    if (state == LinkState.failed) {
      failureReason = reason;
      talking = false;
      _finishRecording();
      _scheduleReconnect();
    }
    notifyListeners();
  }

  // -------------------------------------------------------------- recovery

  void _scheduleReconnect() {
    if (_userDisconnected || _disposed || !_config.autoReconnect) return;
    if (reconnectAttempt >= maxReconnects) return;
    if (!camera.isOnline()) return; // wait for camera heartbeat (see below)
    _reconnectTimer?.cancel();
    final delay = Duration(seconds: [2, 4, 8, 16, 30][reconnectAttempt]);
    _reconnectTimer = Timer(delay, () {
      if (_userDisconnected || _disposed) return;
      reconnectAttempt++;
      link = LinkState.reconnecting;
      notifyListeners();
      connection.connect();
    });
  }

  /// When the camera comes back online after a failure, try again.
  void _maybeReconnect() {
    if (link == LinkState.failed &&
        camera.isOnline() &&
        !_userDisconnected &&
        _config.autoReconnect &&
        reconnectAttempt < maxReconnects &&
        !(_reconnectTimer?.isActive ?? false)) {
      _scheduleReconnect();
    }
  }

  // --------------------------------------------------------------- controls

  void toggleSpeaker() {
    speakerMuted = !speakerMuted;
    connection.setSpeakerMuted(speakerMuted);
    notifyListeners();
  }

  /// Two-way talk on/off (microphone is only open while on).
  Future<void> toggleTalk() async {
    if (talkBusy || !isLive) return;
    talkBusy = true;
    notifyListeners();
    try {
      if (!talking) {
        final p = await _permissions.requestMicrophone();
        if (p != PermState.granted) {
          onMessage?.call(
              p == PermState.permanentlyDenied
                  ? 'Microphone access is blocked. Enable it in Android settings to talk.'
                  : 'Microphone permission is needed to talk.',
              true);
          return;
        }
        await connection.setTalking(true);
        talking = true;
      } else {
        await connection.setTalking(false);
        talking = false;
      }
    } catch (e) {
      talking = false;
      onMessage?.call('Two-way talk is unavailable: $e', true);
    } finally {
      talkBusy = false;
      notifyListeners();
    }
  }

  void switchCamera() {
    if (!isLive) return;
    connection.requestSwitchCamera();
    onMessage?.call('Asked the camera to switch lenses', false);
  }

  Future<void> takeSnapshot() async {
    final bytes = await connection.captureFrame();
    if (bytes == null) {
      onMessage?.call('No live video to capture yet.', true);
      return;
    }
    try {
      await _recordings.saveSnapshot(camera.name, bytes);
      await _recordings.saveCameraThumbnail(camera.id, bytes);
      await onThumbnailSaved?.call(camera.id);
      _activity.log(ActivityType.snapshotSaved, 'Snapshot saved', detail: camera.name);
      onMessage?.call('Snapshot saved', false);
    } catch (_) {
      onMessage?.call('Could not save the snapshot.', true);
    }
  }

  Future<void> toggleRecording() async {
    if (recording) {
      await _finishRecording(notify: true);
    } else {
      await _startRecording();
    }
  }

  Future<void> _startRecording() async {
    final track = connection.videoTrack;
    if (!isLive || track == null) {
      onMessage?.call('Recording starts once live video is playing.', true);
      return;
    }
    try {
      final path = await _recordings.newRecordingPath(DateTime.now());
      await _recorder.start(path, track);
      recording = true;
      recordElapsed = Duration.zero;
      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        final s = _recorder.startedAt;
        if (s != null) {
          recordElapsed = DateTime.now().difference(s);
          notifyListeners();
        }
      });
      notifyListeners();
    } catch (e) {
      recording = false;
      onMessage?.call('Could not start recording: $e', true);
      notifyListeners();
    }
  }

  Future<void> _finishRecording({bool notify = false}) async {
    if (!recording) return;
    recording = false;
    _recordTimer?.cancel();
    notifyListeners();
    try {
      final r = await _recorder.stop();
      if (r == null) return;
      final item = RecordingItem(
        videoPath: r.path,
        cameraId: camera.id,
        cameraName: camera.name,
        startedAt: r.startedAt,
        duration: r.duration,
        sizeBytes: 0,
      );
      await _recordings.writeMeta(item);
      _activity.log(ActivityType.recordingSaved, 'Recording saved', detail: camera.name);
      if (notify) onMessage?.call('Recording saved', false);
    } catch (_) {
      if (notify) onMessage?.call('The recording could not be saved.', true);
    }
  }

  Future<void> _saveThumbnail() async {
    if (!isLive) return;
    final bytes = await connection.captureFrame();
    if (bytes == null) return;
    try {
      await _recordings.saveCameraThumbnail(camera.id, bytes);
      await onThumbnailSaved?.call(camera.id);
    } catch (_) {}
  }

  void _onControl(Map<String, dynamic> m) {
    if (m['t'] != 'status') return;
    remoteFacing = m['facing'] as String?;
    remoteBattery = (m['battery'] as num?)?.toInt();
    remoteMicOn = m['mic'] as bool?;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cameraSub?.cancel();
    _ticker?.cancel();
    _reconnectTimer?.cancel();
    _recordTimer?.cancel();
    _recorder.stop();
    connection.dispose();
    super.dispose();
  }
}
