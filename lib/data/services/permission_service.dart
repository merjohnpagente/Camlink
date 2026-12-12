import 'package:permission_handler/permission_handler.dart';

enum PermState { granted, denied, permanentlyDenied }

class MediaPermissions {
  const MediaPermissions(this.camera, this.microphone);
  final PermState camera;
  final PermState microphone;

  bool get allGranted =>
      camera == PermState.granted && microphone == PermState.granted;
  bool get anyPermanentlyDenied =>
      camera == PermState.permanentlyDenied ||
      microphone == PermState.permanentlyDenied;
}

/// Runtime permissions. CamLink only asks when the user starts an action that
/// needs the permission, and explains why in the UI first.
class PermissionService {
  PermState _map(PermissionStatus s) {
    if (s.isGranted || s.isLimited) return PermState.granted;
    if (s.isPermanentlyDenied || s.isRestricted) {
      return PermState.permanentlyDenied;
    }
    return PermState.denied;
  }

  Future<MediaPermissions> status() async => MediaPermissions(
        _map(await Permission.camera.status),
        _map(await Permission.microphone.status),
      );

  Future<MediaPermissions> requestCameraAndMicrophone() async {
    final result =
        await [Permission.camera, Permission.microphone].request();
    return MediaPermissions(
      _map(result[Permission.camera] ?? PermissionStatus.denied),
      _map(result[Permission.microphone] ?? PermissionStatus.denied),
    );
  }

  Future<PermState> requestCamera() async =>
      _map(await Permission.camera.request());

  Future<PermState> requestMicrophone() async =>
      _map(await Permission.microphone.request());

  Future<PermState> notificationStatus() async =>
      _map(await Permission.notification.status);

  Future<PermState> requestNotifications() async =>
      _map(await Permission.notification.request());

  Future<bool> openSettings() => openAppSettings();
}
