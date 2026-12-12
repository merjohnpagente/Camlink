import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Single place that maps semantic icon names to Lucide line icons, so every
/// screen uses one consistent family and icon names can be changed in one file.
class AppIcons {
  AppIcons._();

  static const double size = 22; // standard icon size
  static const double sizeSmall = 16;

  // Navigation
  static const IconData home = LucideIcons.house;
  static const IconData cameras = LucideIcons.video;
  static const IconData recordings = LucideIcons.film;
  static const IconData settings = LucideIcons.settings;

  // Actions
  static const IconData add = LucideIcons.plus;
  static const IconData back = LucideIcons.chevronLeft;
  static const IconData forward = LucideIcons.chevronRight;
  static const IconData close = LucideIcons.x;
  static const IconData check = LucideIcons.check;
  static const IconData notifications = LucideIcons.bell;
  static const IconData user = LucideIcons.user;
  static const IconData camera = LucideIcons.camera;
  static const IconData cameraOff = LucideIcons.cameraOff;
  static const IconData switchCamera = LucideIcons.refreshCw;
  static const IconData mic = LucideIcons.mic;
  static const IconData micOff = LucideIcons.micOff;
  static const IconData speaker = LucideIcons.volume2;
  static const IconData speakerOff = LucideIcons.volumeX;
  static const IconData record = LucideIcons.circleDot;
  static const IconData stop = LucideIcons.square;
  static const IconData snapshot = LucideIcons.aperture;
  static const IconData fullscreen = LucideIcons.maximize;
  static const IconData exitFullscreen = LucideIcons.minimize;
  static const IconData disconnect = LucideIcons.phoneOff;
  static const IconData play = LucideIcons.play;
  static const IconData trash = LucideIcons.trash2;
  static const IconData share = LucideIcons.share2;
  static const IconData qr = LucideIcons.qrCode;
  static const IconData scan = LucideIcons.scanLine;
  static const IconData wifi = LucideIcons.wifi;
  static const IconData wifiOff = LucideIcons.wifiOff;
  static const IconData battery = LucideIcons.battery;
  static const IconData storage = LucideIcons.hardDrive;
  static const IconData shield = LucideIcons.shieldCheck;
  static const IconData lock = LucideIcons.lock;
  static const IconData eye = LucideIcons.eye;
  static const IconData warning = LucideIcons.triangleAlert;
  static const IconData info = LucideIcons.info;
  static const IconData logout = LucideIcons.logOut;
  static const IconData theme = LucideIcons.sunMoon;
  static const IconData network = LucideIcons.network;
  static const IconData video = LucideIcons.video;
  static const IconData videoOff = LucideIcons.videoOff;
  static const IconData smartphone = LucideIcons.smartphone;
  static const IconData clock = LucideIcons.clock;
  static const IconData refresh = LucideIcons.rotateCw;
  static const IconData edit = LucideIcons.pencil;
  static const IconData users = LucideIcons.users;
  static const IconData mail = LucideIcons.mail;
}
