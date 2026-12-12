import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/models/stream_session.dart';

enum ChangeKind { added, modified, removed }

class SessionChange {
  const SessionChange(this.kind, this.session);
  final ChangeKind kind;
  final StreamSession session;
}

/// WebRTC signaling over Firestore. Only SDP and ICE text is stored here;
/// audio and video travel peer-to-peer (or via TURN), never through Firebase.
///
/// `cameras/{cameraId}/sessions/{sessionId}`
///   `candidates/{auto}`  { from: 'camera'|'viewer', candidate, sdpMid, sdpMLineIndex }
class SignalingRepository {
  SignalingRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _sessions(String cameraId) =>
      _db.collection('cameras').doc(cameraId).collection('sessions');

  // ---------------------------------------------------------------- viewer

  Future<String> createSession({
    required String cameraId,
    required String viewerUid,
    required String viewerName,
  }) async {
    final ref = _sessions(cameraId).doc();
    await ref.set({
      'viewerUid': viewerUid,
      'viewerName': viewerName,
      'state': 'requested',
      'createdAt': FieldValue.serverTimestamp(),
      'offer': null,
      'answer': null,
    });
    return ref.id;
  }

  Future<void> setAnswer(String cameraId, String sessionId, Map<String, dynamic> sdp) =>
      _sessions(cameraId).doc(sessionId).update({'answer': sdp, 'state': 'answered'});

  // ---------------------------------------------------------------- camera

  /// Stream of session changes for one camera.
  Stream<List<SessionChange>> watchSessions(String cameraId) {
    return _sessions(cameraId).snapshots().map((snap) => snap.docChanges
        .map((c) => SessionChange(
              switch (c.type) {
                DocumentChangeType.added => ChangeKind.added,
                DocumentChangeType.modified => ChangeKind.modified,
                DocumentChangeType.removed => ChangeKind.removed,
              },
              StreamSession.fromDoc(cameraId, c.doc),
            ))
        .toList());
  }

  Future<void> setOffer(String cameraId, String sessionId, Map<String, dynamic> sdp) =>
      _sessions(cameraId).doc(sessionId).update({'offer': sdp, 'state': 'offered'});

  // ---------------------------------------------------------------- shared

  Stream<StreamSession?> watchSession(String cameraId, String sessionId) =>
      _sessions(cameraId).doc(sessionId).snapshots().map(
          (d) => d.exists ? StreamSession.fromDoc(cameraId, d) : null);

  Future<void> setState(String cameraId, String sessionId, String state) async {
    try {
      await _sessions(cameraId).doc(sessionId).update({'state': state});
    } catch (_) {
      // The session may already have been removed.
    }
  }

  Future<void> addCandidate({
    required String cameraId,
    required String sessionId,
    required String from,
    required Map<String, dynamic> candidate,
  }) =>
      _sessions(cameraId)
          .doc(sessionId)
          .collection('candidates')
          .add({...candidate, 'from': from});

  /// New ICE candidates sent by [from] ('camera' or 'viewer').
  Stream<Map<String, dynamic>> watchCandidates({
    required String cameraId,
    required String sessionId,
    required String from,
  }) {
    return _sessions(cameraId)
        .doc(sessionId)
        .collection('candidates')
        .where('from', isEqualTo: from)
        .snapshots()
        .expand((snap) => snap.docChanges
            .where((c) => c.type == DocumentChangeType.added)
            .map((c) => c.doc.data() ?? const <String, dynamic>{}));
  }

  /// Deletes a session and its candidates (best effort).
  Future<void> deleteSession(String cameraId, String sessionId) async {
    try {
      final ref = _sessions(cameraId).doc(sessionId);
      final cands = await ref.collection('candidates').get();
      final batch = _db.batch();
      for (final d in cands.docs) {
        batch.delete(d.reference);
      }
      batch.delete(ref);
      await batch.commit();
    } catch (_) {}
  }

  /// Camera start-up: remove leftovers from a previous run.
  Future<void> purgeSessions(String cameraId) async {
    try {
      final all = await _sessions(cameraId).get();
      for (final d in all.docs) {
        await deleteSession(cameraId, d.id);
      }
    } catch (_) {}
  }
}
