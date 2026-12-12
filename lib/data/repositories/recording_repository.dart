import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fc_native_video_thumbnail/fc_native_video_thumbnail.dart';
import 'package:path_provider/path_provider.dart';

import '../../domain/models/recording_item.dart';

/// Local storage for recordings, snapshots and last-seen camera thumbnails.
class RecordingRepository {
  Future<Directory> _dir(String name) async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/$name');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  Future<Directory> recordingsDir() => _dir('recordings');
  Future<Directory> snapshotsDir() => _dir('snapshots');
  Future<Directory> _thumbsDir() => _dir('thumbs');

  /// Path for a new recording of [cameraName] starting now.
  Future<String> newRecordingPath(DateTime at) async {
    final d = await recordingsDir();
    final stamp = at.toIso8601String().replaceAll(RegExp(r'[:.]'), '-');
    return '${d.path}/rec_$stamp.mp4';
  }

  Future<void> writeMeta(RecordingItem item) async {
    await File(item.metaPath).writeAsString(jsonEncode(item.toMeta()));
  }

  Future<List<RecordingItem>> list() async {
    final d = await recordingsDir();
    final thumbs = await _thumbsDir();
    final items = <RecordingItem>[];
    for (final e in d.listSync()) {
      if (e is! File || !e.path.endsWith('.mp4')) continue;
      if (e.lengthSync() == 0) continue;
      final item = RecordingItem.fromFile(e);
      if (item == null) continue;
      final name = e.uri.pathSegments.last;
      final thumb = File('${thumbs.path}/$name.jpg');
      items.add(item.withThumbnail(thumb.existsSync() ? thumb.path : null));
    }
    items.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return items;
  }

  /// Generates (and caches) a thumbnail for [item]. Returns the new path.
  Future<String?> ensureThumbnail(RecordingItem item) async {
    if (item.thumbnailPath != null) return item.thumbnailPath;
    try {
      final thumbs = await _thumbsDir();
      final name = item.videoPath.split('/').last;
      final dest = '${thumbs.path}/$name.jpg';
      final ok = await FcNativeVideoThumbnail().saveThumbnailToFile(
        srcFile: item.videoPath,
        destFile: dest,
        width: 480,
        height: 480,
        quality: 70,
      );
      return ok ? dest : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> delete(RecordingItem item) async {
    for (final p in [item.videoPath, item.metaPath, item.thumbnailPath]) {
      if (p == null) continue;
      final f = File(p);
      if (f.existsSync()) await f.delete();
    }
  }

  Future<int> usedBytes() async {
    var total = 0;
    for (final name in ['recordings', 'snapshots', 'thumbs']) {
      final d = await _dir(name);
      for (final e in d.listSync(recursive: true)) {
        if (e is File) total += e.lengthSync();
      }
    }
    return total;
  }

  Future<int> recordingsBytes() async {
    final d = await recordingsDir();
    var total = 0;
    for (final e in d.listSync()) {
      if (e is File) total += e.lengthSync();
    }
    return total;
  }

  Future<void> deleteAll() async {
    for (final name in ['recordings', 'snapshots']) {
      final d = await _dir(name);
      for (final e in d.listSync()) {
        if (e is File) await e.delete();
      }
    }
    final t = await _thumbsDir();
    for (final e in t.listSync()) {
      if (e is File && e.path.contains('.mp4')) await e.delete();
    }
  }

  // ------------------------------------------------------------ snapshots

  Future<String> saveSnapshot(String cameraName, Uint8List bytes) async {
    final d = await snapshotsDir();
    final stamp =
        DateTime.now().toIso8601String().replaceAll(RegExp(r'[:.]'), '-');
    final safe = cameraName.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
    final f = File('${d.path}/snap_${safe}_$stamp.png');
    await f.writeAsBytes(bytes, flush: true);
    return f.path;
  }

  // ------------------------------------- last real frame per camera (card)

  Future<void> saveCameraThumbnail(String cameraId, Uint8List bytes) async {
    final d = await _thumbsDir();
    await File('${d.path}/cam_$cameraId.png').writeAsBytes(bytes, flush: true);
  }

  Future<File?> cameraThumbnail(String cameraId) async {
    final d = await _thumbsDir();
    final f = File('${d.path}/cam_$cameraId.png');
    return f.existsSync() ? f : null;
  }
}
