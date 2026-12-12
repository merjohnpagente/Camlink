import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../core/config/app_config.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/services/notification_service.dart';

class AuthController extends ChangeNotifier {
  AuthController(this._repo, this._notifications, this._config) {
    _sub = _repo.userChanges.listen((u) {
      user = u;
      initialised = true;
      if (u != null && _config.notificationsEnabled) {
        _notifications.register(u.uid);
      }
      notifyListeners();
    });
  }

  final AuthRepository _repo;
  final NotificationService _notifications;
  final AppConfig _config;
  StreamSubscription<User?>? _sub;

  User? user;
  bool initialised = false;
  bool busy = false;
  String? error;

  bool get signedIn => user != null;
  String get uid => user!.uid;

  String get displayName {
    final n = user?.displayName;
    if (n != null && n.trim().isNotEmpty) return n.trim();
    final e = user?.email;
    if (e != null && e.contains('@')) return e.split('@').first;
    return 'You';
  }

  String get initials {
    final parts = displayName.split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final letters = parts.take(2).map((p) => p[0].toUpperCase()).join();
    return letters.isEmpty ? '?' : letters;
  }

  Future<bool> _run(Future<void> Function() action) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
      return true;
    } catch (e) {
      error = AuthRepository.isCancelled(e) ? null : AuthRepository.messageFor(e);
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<bool> signIn(String email, String password) =>
      _run(() => _repo.signIn(email, password));

  Future<bool> signInWithGoogle() => _run(_repo.signInWithGoogle);

  Future<bool> register(String name, String email, String password) =>
      _run(() => _repo.register(name: name, email: email, password: password));

  Future<bool> resetPassword(String email) =>
      _run(() => _repo.sendPasswordReset(email));

  Future<bool> changePassword(String current, String next) =>
      _run(() => _repo.changePassword(current, next));

  Future<bool> updateName(String name) =>
      _run(() => _repo.updateDisplayName(name));

  Future<void> signOut() async {
    final u = user;
    if (u != null) await _notifications.unregister(u.uid);
    await _repo.signOut();
  }

  void clearError() {
    error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
