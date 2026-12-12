import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Records the live remote video (and the audio played on this phone) to an
/// MP4 file using flutter_webrtc's native recorder.
class LiveRecorder {
  MediaRecorder? _recorder;
  DateTime? _startedAt;
  String? _path;

  bool get isRecording => _recorder != null;
  DateTime? get startedAt => _startedAt;
  String? get path => _path;

  Future<void> start(String path, MediaStreamTrack videoTrack) async {
    if (_recorder != null) return;
    final r = MediaRecorder();
    await r.start(
      path,
      videoTrack: videoTrack,
      audioChannel: RecorderAudioChannel.OUTPUT,
    );
    _recorder = r;
    _startedAt = DateTime.now();
    _path = path;
  }

  /// Stops recording. Returns the file path and how long it ran.
  Future<({String path, Duration duration, DateTime startedAt})?> stop() async {
    final r = _recorder;
    final path = _path;
    final started = _startedAt;
    _recorder = null;
    _path = null;
    _startedAt = null;
    if (r == null || path == null || started == null) return null;
    await r.stop();
    return (
      path: path,
      duration: DateTime.now().difference(started),
      startedAt: started,
    );
  }
}
