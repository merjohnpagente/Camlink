import 'package:flutter/foundation.dart';

import '../../data/repositories/recording_repository.dart';
import '../../domain/models/recording_item.dart';

class RecordingsController extends ChangeNotifier {
  RecordingsController(this._repo) {
    load();
  }

  final RecordingRepository _repo;

  List<RecordingItem> items = const [];
  bool loading = true;
  String? error;
  int usedBytes = 0;
  int recordingsBytes = 0;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      items = await _repo.list();
      usedBytes = await _repo.usedBytes();
      recordingsBytes = await _repo.recordingsBytes();
      loading = false;
      notifyListeners();
      _generateThumbnails();
    } catch (_) {
      loading = false;
      error = 'Could not read recordings from this phone.';
      notifyListeners();
    }
  }

  Future<void> _generateThumbnails() async {
    var changed = false;
    final updated = <RecordingItem>[];
    for (final i in items) {
      if (i.thumbnailPath == null) {
        final path = await _repo.ensureThumbnail(i);
        if (path != null) {
          updated.add(i.withThumbnail(path));
          changed = true;
          continue;
        }
      }
      updated.add(i);
    }
    if (changed) {
      items = updated;
      notifyListeners();
    }
  }

  Future<void> delete(RecordingItem item) async {
    await _repo.delete(item);
    await load();
  }

  Future<void> deleteAll() async {
    await _repo.deleteAll();
    await load();
  }
}
