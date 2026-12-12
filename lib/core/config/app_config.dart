import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum VideoQuality {
  low('Low', '480p · 15 fps', 640, 480, 15, 600),
  medium('Medium', '720p · 24 fps', 1280, 720, 24, 1800),
  high('High', '1080p · 30 fps', 1920, 1080, 30, 3500);

  const VideoQuality(
      this.label, this.detail, this.width, this.height, this.fps, this.kbps);
  final String label;
  final String detail;
  final int width;
  final int height;
  final int fps;
  final int kbps;
}

/// Device-local, persisted settings: stream quality, ICE servers (STUN/TURN),
/// optional Firebase emulator (fully local signaling), theme, notifications.
class AppConfig extends ChangeNotifier {
  AppConfig._(this._prefs) {
    _load();
  }

  static Future<AppConfig> load() async =>
      AppConfig._(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  static const defaultStun = 'stun:stun.l.google.com:19302';

  VideoQuality quality = VideoQuality.medium;
  ThemeMode themeMode = ThemeMode.dark; // dark is the default per design.md
  bool notificationsEnabled = true;
  bool autoReconnect = true;
  bool startWithRearCamera = true;
  String stunUrl = defaultStun;
  String turnUrl = '';
  String turnUsername = '';
  String turnCredential = '';
  String emulatorHost = ''; // e.g. 192.168.1.20 -> Firebase Emulator Suite on LAN

  void _load() {
    quality = VideoQuality.values.firstWhere(
      (q) => q.name == _prefs.getString('quality'),
      orElse: () => VideoQuality.medium,
    );
    themeMode = ThemeMode.values.firstWhere(
      (m) => m.name == _prefs.getString('themeMode'),
      orElse: () => ThemeMode.dark,
    );
    notificationsEnabled = _prefs.getBool('notifications') ?? true;
    autoReconnect = _prefs.getBool('autoReconnect') ?? true;
    startWithRearCamera = _prefs.getBool('rearCamera') ?? true;
    stunUrl = _prefs.getString('stunUrl') ?? defaultStun;
    turnUrl = _prefs.getString('turnUrl') ?? '';
    turnUsername = _prefs.getString('turnUsername') ?? '';
    turnCredential = _prefs.getString('turnCredential') ?? '';
    emulatorHost = _prefs.getString('emulatorHost') ?? '';
  }

  /// ICE servers for every RTCPeerConnection. TURN is optional (self-hosted
  /// coturn, see docs/TURN_SETUP.md) and only used when configured.
  List<Map<String, dynamic>> get iceServers {
    final servers = <Map<String, dynamic>>[];
    if (stunUrl.trim().isNotEmpty) {
      servers.add({'urls': stunUrl.trim()});
    }
    if (turnUrl.trim().isNotEmpty) {
      servers.add({
        'urls': turnUrl.trim(),
        'username': turnUsername.trim(),
        'credential': turnCredential,
      });
    }
    return servers;
  }

  bool get hasTurn => turnUrl.trim().isNotEmpty;

  Future<void> setQuality(VideoQuality v) async {
    quality = v;
    await _prefs.setString('quality', v.name);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode m) async {
    themeMode = m;
    await _prefs.setString('themeMode', m.name);
    notifyListeners();
  }

  Future<void> setNotifications(bool v) async {
    notificationsEnabled = v;
    await _prefs.setBool('notifications', v);
    notifyListeners();
  }

  Future<void> setAutoReconnect(bool v) async {
    autoReconnect = v;
    await _prefs.setBool('autoReconnect', v);
    notifyListeners();
  }

  Future<void> setStartWithRearCamera(bool v) async {
    startWithRearCamera = v;
    await _prefs.setBool('rearCamera', v);
    notifyListeners();
  }

  Future<void> setNetwork({
    required String stun,
    required String turn,
    required String turnUser,
    required String turnPass,
    required String emulator,
  }) async {
    stunUrl = stun;
    turnUrl = turn;
    turnUsername = turnUser;
    turnCredential = turnPass;
    emulatorHost = emulator;
    await _prefs.setString('stunUrl', stun);
    await _prefs.setString('turnUrl', turn);
    await _prefs.setString('turnUsername', turnUser);
    await _prefs.setString('turnCredential', turnPass);
    await _prefs.setString('emulatorHost', emulator);
    notifyListeners();
  }
}
