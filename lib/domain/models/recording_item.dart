import 'dart:convert';
import 'dart:io';

/// A recording saved on this device (viewer side). Metadata lives in a sidecar
/// `<file>.json` next to the video so recordings stay self-describing.
class RecordingItem {
  const RecordingItem({
    required this.videoPath,
    required this.cameraId,
    required this.cameraName,
    required this.startedAt,
    required this.duration,
    required this.sizeBytes,
    this.thumbnailPath,
  });

  final String videoPath;
  final String cameraId;
  final String cameraName;
  final DateTime startedAt;
  final Duration duration;
  final int sizeBytes;
  final String? thumbnailPath;

  String get metaPath => '$videoPath.json';

  Map<String, dynamic> toMeta() => {
        'cameraId': cameraId,
        'cameraName': cameraName,
        'startedAt': startedAt.toIso8601String(),
        'durationMs': duration.inMilliseconds,
      };

  static RecordingItem? fromFile(File video, {String? thumbnailPath}) {
    try {
      final meta = File('${video.path}.json');
      if (!video.existsSync()) return null;
      Map<String, dynamic> m = const {};
      if (meta.existsSync()) {
        m = jsonDecode(meta.readAsStringSync()) as Map<String, dynamic>;
      }
      return RecordingItem(
        videoPath: video.path,
        cameraId: m['cameraId'] as String? ?? '',
        cameraName: m['cameraName'] as String? ?? 'Camera',
        startedAt: DateTime.tryParse(m['startedAt'] as String? ?? '') ??
            video.lastModifiedSync(),
        duration: Duration(milliseconds: (m['durationMs'] as int?) ?? 0),
        sizeBytes: video.lengthSync(),
        thumbnailPath: thumbnailPath,
      );
    } catch (_) {
      return null;
    }
  }

  RecordingItem withThumbnail(String? path) => RecordingItem(
        videoPath: videoPath,
        cameraId: cameraId,
        cameraName: cameraName,
        startedAt: startedAt,
        duration: duration,
        sizeBytes: sizeBytes,
        thumbnailPath: path,
      );
}
