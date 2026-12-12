import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/models/camera_device.dart';

/// Camera registry in Firestore: `cameras/{cameraId}`.
class CameraRepository {
  CameraRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _cameras =>
      _db.collection('cameras');

  /// Cameras this user has been approved to view.
  Stream<List<CameraDevice>> watchViewableCameras(String uid) {
    return _cameras
        .where('authorizedViewers', arrayContains: uid)
        .snapshots()
        .map((s) => s.docs.map(CameraDevice.fromDoc).toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())));
  }

  Stream<CameraDevice?> watchCamera(String id) => _cameras
      .doc(id)
      .snapshots()
      .map((d) => d.exists ? CameraDevice.fromDoc(d) : null);

  Future<CameraDevice?> getCamera(String id) async {
    final d = await _cameras.doc(id).get();
    return d.exists ? CameraDevice.fromDoc(d) : null;
  }

  Future<CameraDevice> registerCamera({
    required String ownerUid,
    required String name,
  }) async {
    final ref = _cameras.doc();
    await ref.set({
      'ownerUid': ownerUid,
      'name': name.trim(),
      'status': 'offline',
      'authorizedViewers': <String>[],
      'viewerNames': <String, String>{},
      'createdAt': FieldValue.serverTimestamp(),
      'heartbeat': null,
      'lastActive': null,
    });
    return CameraDevice.fromDoc(await ref.get());
  }

  Future<void> rename(String id, String name) =>
      _cameras.doc(id).update({'name': name.trim()});

  Future<void> setOnline(String id, bool online) => _cameras.doc(id).update({
        'status': online ? 'online' : 'offline',
        'heartbeat': FieldValue.serverTimestamp(),
        if (!online) 'lastActive': FieldValue.serverTimestamp(),
      });

  Future<void> heartbeat(String id) => _cameras.doc(id).update({
        'heartbeat': FieldValue.serverTimestamp(),
        'lastActive': FieldValue.serverTimestamp(),
      });

  /// Owner revokes one viewer.
  Future<void> revokeViewer(String cameraId, String viewerUid) =>
      _cameras.doc(cameraId).update({
        'authorizedViewers': FieldValue.arrayRemove([viewerUid]),
        'viewerNames.$viewerUid': FieldValue.delete(),
      });

  /// Owner revokes every viewer.
  Future<void> revokeAllViewers(String cameraId) => _cameras.doc(cameraId).update({
        'authorizedViewers': <String>[],
        'viewerNames': <String, String>{},
      });

  /// Viewer removes a camera from their own list.
  Future<void> leaveCamera(String cameraId, String viewerUid) =>
      _cameras.doc(cameraId).update({
        'authorizedViewers': FieldValue.arrayRemove([viewerUid]),
      });

  Future<void> deleteCamera(String id) => _cameras.doc(id).delete();
}
