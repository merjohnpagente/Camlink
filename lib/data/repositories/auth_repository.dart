import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthRepository {
  AuthRepository(this._auth, this._db);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  Stream<User?> get userChanges => _auth.userChanges();
  User? get currentUser => _auth.currentUser;

  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(
        email: email.trim(), password: password);
    await _touchProfile();
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(), password: password);
    await cred.user?.updateDisplayName(name.trim());
    await cred.user?.reload();
    await _touchProfile();
  }

  /// "Continue with Google" through Firebase's browser flow. It needs no SHA-1
  /// fingerprint, so it keeps working with CI debug-signed APKs.
  Future<void> signInWithGoogle() async {
    final provider = GoogleAuthProvider()
      ..addScope('email')
      ..setCustomParameters({'prompt': 'select_account'});
    await _auth.signInWithProvider(provider);
    await _touchProfile();
  }

  /// True when the user simply closed the Google sign-in window.
  static bool isCancelled(Object e) =>
      e is FirebaseAuthException &&
      (e.code == 'canceled' ||
          e.code == 'web-context-canceled' ||
          e.code == 'popup-closed-by-user');

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  Future<void> changePassword(String current, String next) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      throw FirebaseAuthException(code: 'no-current-user');
    }
    final cred =
        EmailAuthProvider.credential(email: user.email!, password: current);
    await user.reauthenticateWithCredential(cred);
    await user.updatePassword(next);
  }

  Future<void> updateDisplayName(String name) async {
    await _auth.currentUser?.updateDisplayName(name.trim());
    await _auth.currentUser?.reload();
    await _touchProfile();
  }

  Future<void> signOut() => _auth.signOut();

  Future<void> _touchProfile() async {
    final u = _auth.currentUser;
    if (u == null) return;
    await _db.collection('users').doc(u.uid).set({
      'displayName': u.displayName ?? '',
      'email': u.email ?? '',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Human-readable message for an auth failure.
  static String messageFor(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-email':
          return 'That email address is not valid.';
        case 'user-disabled':
          return 'This account has been disabled.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Incorrect email or password.';
        case 'email-already-in-use':
          return 'An account with this email already exists.';
        case 'weak-password':
          return 'Choose a stronger password (at least 6 characters).';
        case 'requires-recent-login':
          return 'Please sign in again to continue.';
        case 'network-request-failed':
          return 'No network connection. Check your internet and try again.';
        case 'account-exists-with-different-credential':
          return 'This email already uses another sign-in method. Sign in with your password instead.';
        case 'operation-not-allowed':
          return 'Google sign-in is not enabled yet in the Firebase console.';
        case 'too-many-requests':
          return 'Too many attempts. Please wait a moment and try again.';
        default:
          return e.message ?? 'Something went wrong (${e.code}).';
      }
    }
    return 'Something went wrong. Please try again.';
  }
}
