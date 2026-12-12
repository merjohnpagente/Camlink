import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/design/app_icons.dart';
import 'core/design/theme.dart';
import 'firebase_options.dart';
import 'presentation/screens/splash/splash_screen.dart';
import 'presentation/widgets/state_views.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterForegroundTask.initCommunicationPort();

  final config = await AppConfig.load();
  final prefs = await SharedPreferences.getInstance();

  String? problem;
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    final host = config.emulatorHost.trim();
    if (host.isNotEmpty) {
      FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
      await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    }
  } catch (e) {
    problem = e.toString();
  }

  if (problem != null) {
    runApp(_FirebaseSetupApp(details: problem));
  } else {
    runApp(CamLinkApp(config: config, prefs: prefs));
  }
}

/// Shown instead of a fake working app when Firebase has not been configured.
class _FirebaseSetupApp extends StatelessWidget {
  const _FirebaseSetupApp({required this.details});
  final String details;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildCamTheme(Brightness.dark),
      home: SplashHost(
        ready: true,
        child: Scaffold(
          body: SafeArea(
            child: StateView(
              icon: AppIcons.warning,
              title: 'Firebase is not configured',
              message:
                  'Run `flutterfire configure` to connect this build to your Firebase project, then rebuild. See docs/FIREBASE_SETUP.md.\n\n$details',
            ),
          ),
        ),
      ),
    );
  }
}
