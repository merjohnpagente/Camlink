import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/activity_item.dart';

/// Recent activity: a local log of real events on this device.
class ActivityRepository {
  ActivityRepository(this._prefs);

  final SharedPreferences _prefs;
  static const _key = 'activity_log';
  static const _max = 50;

  List<ActivityItem> load() {
    final raw = _prefs.getStringList(_key) ?? const [];
    final items = <ActivityItem>[];
    for (final s in raw) {
      try {
        final item = ActivityItem.fromJson(jsonDecode(s) as Map<String, dynamic>);
        if (item != null) items.add(item);
      } catch (_) {}
    }
    items.sort((a, b) => b.at.compareTo(a.at));
    return items;
  }

  Future<void> add(ActivityItem item) async {
    final list = _prefs.getStringList(_key) ?? <String>[];
    list.insert(0, jsonEncode(item.toJson()));
    await _prefs.setStringList(_key, list.take(_max).toList());
  }

  Future<void> clear() => _prefs.remove(_key);
}
