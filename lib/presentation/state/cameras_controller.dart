import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../data/repositories/camera_repository.dart';
import '../../data/repositories/recording_repository.dart';
import '../../domain/models/camera_device.dart';
import 'auth_controller.dart';

/// Cameras this account may view (viewer mode). Online status is derived from
/// the camera's heartbeat and re-evaluated every few seconds.
class CamerasController extends ChangeNotifier {
  CamerasController(this._repo, this._recordings, this._auth) {
    _auth.addListener(_onAuth);
    _onAuth();
    _ticker = Timer.periodic(const Duration(seconds: 10), (_) => notifyListeners());
  }

  final CameraRepository _repo;
  final RecordingRepository _recordings;
  final AuthController _auth;

  StreamSubscription<List<CameraDevice>>? _sub;
  Timer? _ticker;
  String? _boundUid;

  List<CameraDevice> cameras = const [];
  final Map<String, File> thumbnails = {};
  bool loading = true;
  String? error;

  int get onlineCount => cameras.where((c) => c.isOnline()).length;

  void _onAuth() {
    final uid = _auth.user?.uid;
    if (uid == _boundUid) return;
    _boundUid = uid;
    _sub?.cancel();
    cameras = const [];
    thumbnails.clear();
    error = null;
    if (uid == null) {
      loading = false;
      notifyListeners();
      return;
    }
    loading = true;
    notifyListeners();
    _sub = _repo.watchViewableCameras(uid).listen((list) {
      cameras = list;
      loading = false;
      error = null;
      notifyListeners();
      _loadThumbs();
    }, onError: (Object e) {
      loading = false;
      error = 'Could not load your cameras. Check your connection and try again.';
      notifyListeners();
    });
  }

  Future<void> _loadThumbs() async {
    for (final c in cameras) {
      final f = await _recordings.cameraThumbnail(c.id);
      if (f != null) thumbnails[c.id] = f;
    }
    notifyListeners();
  }

  /// Called after a new real frame has been saved for [cameraId].
  Future<void> reloadThumbnail(String cameraId) async {
    final f = await _recordings.cameraThumbnail(cameraId);
    if (f == null) return;
    await FileImage(f).evict();
    thumbnails[cameraId] = f;
    notifyListeners();
  }

  void retry() {
    _boundUid = null;
    _onAuth();
  }

  CameraDevice? byId(String id) {
    for (final c in cameras) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<void> remove(CameraDevice camera) async {
    await _repo.leaveCamera(camera.id, _auth.uid);
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuth);
    _sub?.cancel();
    _ticker?.cancel();
    super.dispose();
  }
}
