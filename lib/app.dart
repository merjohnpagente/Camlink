import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/config/app_config.dart';
import 'core/design/theme.dart';
import 'data/repositories/activity_repository.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/camera_repository.dart';
import 'data/repositories/pairing_repository.dart';
import 'data/repositories/recording_repository.dart';
import 'data/repositories/signaling_repository.dart';
import 'data/services/camera_publisher.dart';
import 'data/services/device_info_service.dart';
import 'data/services/foreground_stream_service.dart';
import 'data/services/notification_service.dart';
import 'data/services/permission_service.dart';
import 'presentation/screens/auth/auth_screen.dart';
import 'presentation/screens/auth/onboarding_screen.dart';
import 'presentation/screens/shell/main_shell.dart';
import 'presentation/screens/splash/splash_screen.dart';
import 'presentation/state/activity_controller.dart';
import 'presentation/state/auth_controller.dart';
import 'presentation/state/camera_mode_controller.dart';
import 'presentation/state/cameras_controller.dart';
import 'presentation/state/recordings_controller.dart';
import 'presentation/widgets/state_views.dart';

class CamLinkApp extends StatelessWidget {
  const CamLinkApp({super.key, required this.config, required this.prefs});

  final AppConfig config;
  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppConfig>.value(value: config),
        Provider<SharedPreferences>.value(value: prefs),

        // Repositories
        Provider<AuthRepository>(
            create: (_) => AuthRepository(
                FirebaseAuth.instance, FirebaseFirestore.instance)),
        Provider<CameraRepository>(
            create: (_) => CameraRepository(FirebaseFirestore.instance)),
        Provider<PairingRepository>(
            create: (_) => PairingRepository(FirebaseFirestore.instance)),
        Provider<SignalingRepository>(
            create: (_) => SignalingRepository(FirebaseFirestore.instance)),
        Provider<RecordingRepository>(create: (_) => RecordingRepository()),
        Provider<ActivityRepository>(create: (_) => ActivityRepository(prefs)),

        // Services
        Provider<PermissionService>(create: (_) => PermissionService()),
        Provider<DeviceInfoService>(create: (_) => DeviceInfoService()),
        Provider<ForegroundStreamService>(
            create: (_) => ForegroundStreamService()),
        Provider<NotificationService>(
            create: (_) => NotificationService(
                FirebaseMessaging.instance, FirebaseFirestore.instance)),

        // State
        ChangeNotifierProvider<ActivityController>(
            create: (c) => ActivityController(c.read<ActivityRepository>())),
        ChangeNotifierProvider<AuthController>(
            create: (c) => AuthController(c.read<AuthRepository>(),
                c.read<NotificationService>(), config)),
        ChangeNotifierProvider<CamerasController>(
            create: (c) => CamerasController(c.read<CameraRepository>(),
                c.read<RecordingRepository>(), c.read<AuthController>())),
        ChangeNotifierProvider<CameraModeController>(
          create: (c) => CameraModeController(
            publisher: CameraPublisher(
                signaling: c.read<SignalingRepository>(), config: config),
            cameras: c.read<CameraRepository>(),
            pairing: c.read<PairingRepository>(),
            permissions: c.read<PermissionService>(),
            foreground: c.read<ForegroundStreamService>(),
            deviceInfo: c.read<DeviceInfoService>(),
            auth: c.read<AuthController>(),
            activity: c.read<ActivityController>(),
            prefs: prefs,
          ),
        ),
        ChangeNotifierProvider<RecordingsController>(
            create: (c) => RecordingsController(c.read<RecordingRepository>())),
      ],
      child: Consumer<AppConfig>(
        builder: (context, cfg, _) => MaterialApp(
          title: 'CamLink',
          debugShowCheckedModeBanner: false,
          theme: buildCamTheme(Brightness.light),
          darkTheme: buildCamTheme(Brightness.dark),
          themeMode: cfg.themeMode,
          home: _RootGate(prefs: prefs),
        ),
      ),
    );
  }
}

class _RootGate extends StatefulWidget {
  const _RootGate({required this.prefs});
  final SharedPreferences prefs;

  @override
  State<_RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<_RootGate> {
  late bool _onboarded = widget.prefs.getBool('onboarded') ?? false;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final Widget child;
    if (!auth.initialised) {
      child = const Scaffold(
          key: ValueKey('boot'), body: LoadingView(label: 'Starting CamLink…'));
    } else if (auth.signedIn) {
      child = const MainShell(key: ValueKey('shell'));
    } else if (!_onboarded) {
      child = OnboardingScreen(
        key: const ValueKey('onboarding'),
        onDone: () async {
          await widget.prefs.setBool('onboarded', true);
          if (mounted) setState(() => _onboarded = true);
        },
      );
    } else {
      child = const AuthScreen(key: ValueKey('auth'));
    }
    return SplashHost(
      ready: auth.initialised,
      child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200), child: child),
    );
  }
}
