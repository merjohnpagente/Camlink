// PLACEHOLDER - replace by running `flutterfire configure` (see docs/FIREBASE_SETUP.md).
//
// Until it is replaced, CamLink starts into a clear "Firebase not configured"
// screen instead of pretending to work.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  /// True once `flutterfire configure` has overwritten this file.
  static const bool isConfigured = false;

  static FirebaseOptions get currentPlatform {
    throw UnsupportedError(
      'Firebase is not configured. Run `flutterfire configure` to generate '
      'lib/firebase_options.dart for your Firebase project.',
    );
  }
}
