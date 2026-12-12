import 'package:cloud_firestore/cloud_firestore.dart';

/// A phone registered as a camera. Online-ness is derived from a heartbeat, so a
/// camera that crashed or lost network is never shown as online.
class CameraDevice {
  const CameraDevice({
    required this.id,
    required this.ownerUid,
    required this.name,
    required this.status,
    required this.authorizedViewers,
    this.viewerNames = const {},
    this.heartbeat,
    this.lastActive,
    this.createdAt,
  });

  static const heartbeatInterval = Duration(seconds: 20);
  static const heartbeatTimeout = Duration(seconds: 60);

  final String id;
  final String ownerUid;
  final String name;
  final String status; // 'online' | 'offline' (as last written by the camera)
  final List<String> authorizedViewers;

  /// uid -> display name, so the owner can see who has access.
  final Map<String, String> viewerNames;
  final DateTime? heartbeat;
  final DateTime? lastActive;
  final DateTime? createdAt;

  bool isOnline([DateTime? now]) {
    if (status != 'online' || heartbeat == null) return false;
    return (now ?? DateTime.now()).difference(heartbeat!) < heartbeatTimeout;
  }

  factory CameraDevice.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    DateTime? ts(String k) => (d[k] as Timestamp?)?.toDate();
    return CameraDevice(
      id: doc.id,
      ownerUid: d['ownerUid'] as String? ?? '',
      name: d['name'] as String? ?? 'Camera',
      status: d['status'] as String? ?? 'offline',
      authorizedViewers:
          List<String>.from(d['authorizedViewers'] as List? ?? const []),
      viewerNames: ((d['viewerNames'] as Map?) ?? const {})
          .map((k, v) => MapEntry(k.toString(), v.toString())),
      heartbeat: ts('heartbeat'),
      lastActive: ts('lastActive'),
      createdAt: ts('createdAt'),
    );
  }
}
