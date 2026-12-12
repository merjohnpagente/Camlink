import 'package:flutter/foundation.dart';

import '../../data/repositories/activity_repository.dart';
import '../../domain/models/activity_item.dart';

class ActivityController extends ChangeNotifier {
  ActivityController(this._repo) {
    items = _repo.load();
  }

  final ActivityRepository _repo;
  List<ActivityItem> items = const [];

  Future<void> log(ActivityType type, String title, {String? detail}) async {
    final item =
        ActivityItem(type: type, title: title, detail: detail, at: DateTime.now());
    items = [item, ...items].take(50).toList();
    notifyListeners();
    await _repo.add(item);
  }

  Future<void> clear() async {
    items = const [];
    notifyListeners();
    await _repo.clear();
  }
}
