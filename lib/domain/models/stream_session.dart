import 'package:cloud_firestore/cloud_firestore.dart';

/// Signaling document: `cameras/{cameraId}/sessions/{sessionId}`.
///
/// Lifecycle: viewer writes `requested` -> camera writes `offer` -> viewer
/// writes `answer` -> both exchange ICE candidates -> `connected` -> `closed`.
/// Only metadata + SDP/ICE text lives here; media flows peer-to-peer.
class StreamSession {
  const StreamSession({
    required this.id,
    required this.cameraId,
    required this.viewerUid,
    required this.viewerName,
    required this.state,
    this.offer,
    this.answer,
    this.createdAt,
  });

  final String id;
  final String cameraId;
  final String viewerUid;
  final String viewerName;
  final String state; // requested | offered | answered | connected | closed
  final Map<String, dynamic>? offer;
  final Map<String, dynamic>? answer;
  final DateTime? createdAt;

  factory StreamSession.fromDoc(
      String cameraId, DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return StreamSession(
      id: doc.id,
      cameraId: cameraId,
      viewerUid: d['viewerUid'] as String? ?? '',
      viewerName: d['viewerName'] as String? ?? 'Viewer',
      state: d['state'] as String? ?? 'closed',
      offer: (d['offer'] as Map?)?.cast<String, dynamic>(),
      answer: (d['answer'] as Map?)?.cast<String, dynamic>(),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// A viewer currently attached to a camera, shown on the camera device.
class ConnectedViewer {
  ConnectedViewer({
    required this.sessionId,
    required this.name,
    required this.since,
    this.state = 'connecting',
    this.talking = false,
  });

  final String sessionId;
  final String name;
  final DateTime since;
  String state; // connecting | connected | reconnecting
  bool talking;
}
