import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/utils/formatters.dart';
import '../../domain/models/camera_device.dart';
import '../../domain/models/pairing_session.dart';

/// Temporary pairing sessions: `pairingSessions/{sessionId}`.
///
/// Security model:
///  * sessionId is 192 bits from a CSPRNG and only ever shown in the QR code.
///  * It expires after [ttl] and is single-use (status must be `pending`).
///  * Scanning only creates a *request*; the camera owner must approve it on
///    the camera phone before the viewer is added to `authorizedViewers`.
///  * Firestore rules enforce all of this server-side (see firestore.rules).
class PairingRepository {
  PairingRepository(this._db);

  final FirebaseFirestore _db;

  static const ttl = Duration(minutes: 5);

  CollectionReference<Map<String, dynamic>> get _sessions =>
      _db.collection('pairingSessions');

  /// Camera side: create a fresh pairing code.
  Future<PairingSession> createSession(CameraDevice camera) async {
    final id = secureToken(24);
    final expires = DateTime.now().add(ttl);
    await _sessions.doc(id).set({
      'cameraId': camera.id,
      'cameraName': camera.name,
      'ownerUid': camera.ownerUid,
      'status': PairingStatus.pending.name,
      'expiresAt': Timestamp.fromDate(expires),
      'createdAt': FieldValue.serverTimestamp(),
      'viewerUid': null,
      'viewerName': null,
    });
    return PairingSession(
      id: id,
      cameraId: camera.id,
      cameraName: camera.name,
      ownerUid: camera.ownerUid,
      status: PairingStatus.pending,
      expiresAt: expires,
    );
  }

  Stream<PairingSession?> watchSession(String id) => _sessions
      .doc(id)
      .snapshots()
      .map((d) => d.exists ? PairingSession.fromDoc(d) : null);

  /// Viewer side: look up a scanned code.
  Future<PairingSession?> fetchSession(String id) async {
    final d = await _sessions.doc(id).get();
    return d.exists ? PairingSession.fromDoc(d) : null;
  }

  /// Viewer side: ask to be paired. Fails server-side if the code expired or
  /// was already claimed.
  Future<void> claim({
    required String sessionId,
    required String viewerUid,
    required String viewerName,
  }) =>
      _sessions.doc(sessionId).update({
        'status': PairingStatus.requested.name,
        'viewerUid': viewerUid,
        'viewerName': viewerName,
      });

  /// Camera side: approve the request. Adds the viewer to the camera and marks
  /// the session approved in one atomic batch.
  Future<void> approve(PairingSession s) async {
    final viewerUid = s.viewerUid;
    if (viewerUid == null) {
      throw StateError('No viewer has requested this pairing session.');
    }
    final batch = _db.batch();
    batch.update(_db.collection('cameras').doc(s.cameraId), {
      'authorizedViewers': FieldValue.arrayUnion([viewerUid]),
      'viewerNames.$viewerUid': s.viewerName ?? 'Viewer',
    });
    batch.update(_sessions.doc(s.id), {'status': PairingStatus.approved.name});
    await batch.commit();
  }

  Future<void> reject(String sessionId) =>
      _sessions.doc(sessionId).update({'status': PairingStatus.rejected.name});

  Future<void> cancel(String sessionId) async {
    try {
      await _sessions.doc(sessionId).delete();
    } catch (_) {
      // Best effort: the code expires on its own.
    }
  }
}
