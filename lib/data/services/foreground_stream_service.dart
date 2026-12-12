import 'package:flutter_foreground_task/flutter_foreground_task.dart';

/// Android foreground service that keeps camera + microphone streaming alive
/// with a persistent, visible notification (required by Android 14+ and by
/// CamLink's no-hidden-capture rule).
class ForegroundStreamService {
  static const _serviceId = 5301;
  bool _initialised = false;

  void init() {
    if (_initialised) return;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'camlink_streaming',
        channelName: 'CamLink streaming',
        channelDescription:
            'Shown while this phone is streaming its camera and microphone.',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
    _initialised = true;
  }

  Future<bool> start() async {
    init();
    final permission = await FlutterForegroundTask.checkNotificationPermission();
    if (permission != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }
    final ServiceRequestResult result;
    if (await FlutterForegroundTask.isRunningService) {
      result = await FlutterForegroundTask.restartService();
    } else {
      result = await FlutterForegroundTask.startService(
        serviceId: _serviceId,
        // v8 reads the types (camera|microphone) from the manifest service
        // entry and calls startForeground with FOREGROUND_SERVICE_TYPE_MANIFEST.
        notificationTitle: 'CamLink is streaming',
        notificationText: 'Camera and microphone are active on this phone.',
      );
    }
    return result is ServiceRequestSuccess;
  }

  Future<void> updateText(String text) async {
    if (!await FlutterForegroundTask.isRunningService) return;
    await FlutterForegroundTask.updateService(
      notificationTitle: 'CamLink is streaming',
      notificationText: text,
    );
  }

  Future<void> stop() async {
    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.stopService();
    }
  }
}
