import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/services.dart';

class StorageInfo {
  const StorageInfo(this.freeBytes, this.totalBytes);
  final int freeBytes;
  final int totalBytes;
  double get usedFraction =>
      totalBytes == 0 ? 0 : (totalBytes - freeBytes) / totalBytes;
}

/// Battery level and free storage of this phone (real values from Android).
class DeviceInfoService {
  final Battery _battery = Battery();
  static const _channel = MethodChannel('camlink/device');

  Future<int?> batteryLevel() async {
    try {
      return await _battery.batteryLevel;
    } catch (_) {
      return null;
    }
  }

  Future<bool> isCharging() async {
    try {
      final s = await _battery.batteryState;
      return s == BatteryState.charging || s == BatteryState.full;
    } catch (_) {
      return false;
    }
  }

  Future<StorageInfo?> storage() async {
    try {
      final m = await _channel.invokeMapMethod<String, dynamic>('storage');
      if (m == null) return null;
      return StorageInfo(
          (m['free'] as num).toInt(), (m['total'] as num).toInt());
    } catch (_) {
      return null;
    }
  }
}
