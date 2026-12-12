import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

/// Firebase Cloud Messaging: registers this device's token under
/// `users/{uid}.fcmTokens` so a server (or Cloud Function, see docs) can send
/// pairing / offline alerts. Receiving works on the free plan; *sending*
/// requires a trusted server.
class NotificationService {
  NotificationService(this._messaging, this._db);

  final FirebaseMessaging _messaging;
  final FirebaseFirestore _db;
  StreamSubscription<String>? _refreshSub;
  String? _token;

  Stream<RemoteMessage> get foregroundMessages => FirebaseMessaging.onMessage;

  /// Returns true when notifications are authorised and the token is stored.
  Future<bool> register(String uid) async {
    try {
      final settings = await _messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        return false;
      }
      _token = await _messaging.getToken();
      if (_token != null) await _saveToken(uid, _token!);
      _refreshSub?.cancel();
      _refreshSub = _messaging.onTokenRefresh.listen((t) {
        _token = t;
        _saveToken(uid, t);
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> unregister(String uid) async {
    _refreshSub?.cancel();
    final t = _token;
    if (t == null) return;
    try {
      await _db.collection('users').doc(uid).set({
        'fcmTokens': FieldValue.arrayRemove([t]),
      }, SetOptions(merge: true));
      await _messaging.deleteToken();
    } catch (_) {}
    _token = null;
  }

  Future<void> _saveToken(String uid, String token) =>
      _db.collection('users').doc(uid).set({
        'fcmTokens': FieldValue.arrayUnion([token]),
      }, SetOptions(merge: true));
}
