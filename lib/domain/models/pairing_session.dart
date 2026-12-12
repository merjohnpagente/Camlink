import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

enum PairingStatus { pending, requested, approved, rejected, cancelled }

/// The content of the pairing QR code. The [sessionId] is a 192-bit random
/// capability; it is the Firestore document id, expires after a few minutes and
/// can be claimed by exactly one viewer, who must still be approved on the
/// camera phone.
class PairingPayload {
  const PairingPayload({required this.sessionId, required this.cameraId});

  static const scheme = 'camlink';
  static const version = 1;

  final String sessionId;
  final String cameraId;

  String encode() => jsonEncode({
        'app': scheme,
        'v': version,
        's': sessionId,
        'c': cameraId,
      });

  /// Returns null for anything that is not a valid CamLink pairing code.
  static PairingPayload? tryParse(String raw) {
    try {
      final m = jsonDecode(raw);
      if (m is! Map) return null;
      if (m['app'] != scheme || m['v'] != version) return null;
      final s = m['s'];
      final c = m['c'];
      if (s is! String || c is! String || s.length < 20 || c.isEmpty) {
        return null;
      }
      return PairingPayload(sessionId: s, cameraId: c);
    } catch (_) {
      return null;
    }
  }
}

class PairingSession {
  const PairingSession({
    required this.id,
    required this.cameraId,
    required this.cameraName,
    required this.ownerUid,
    required this.status,
    required this.expiresAt,
    this.viewerUid,
    this.viewerName,
  });

  final String id;
  final String cameraId;
  final String cameraName;
  final String ownerUid;
  final PairingStatus status;
  final DateTime expiresAt;
  final String? viewerUid;
  final String? viewerName;

  bool isExpired([DateTime? now]) => (now ?? DateTime.now()).isAfter(expiresAt);

  factory PairingSession.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return PairingSession(
      id: doc.id,
      cameraId: d['cameraId'] as String? ?? '',
      cameraName: d['cameraName'] as String? ?? 'Camera',
      ownerUid: d['ownerUid'] as String? ?? '',
      status: PairingStatus.values.firstWhere(
        (s) => s.name == d['status'],
        orElse: () => PairingStatus.cancelled,
      ),
      expiresAt: (d['expiresAt'] as Timestamp?)?.toDate() ??
          DateTime.fromMillisecondsSinceEpoch(0),
      viewerUid: d['viewerUid'] as String?,
      viewerName: d['viewerName'] as String?,
    );
  }
}
