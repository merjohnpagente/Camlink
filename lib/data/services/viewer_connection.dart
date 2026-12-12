import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../core/config/app_config.dart';
import '../../domain/models/connection_quality.dart';
import '../../domain/models/stream_session.dart';
import '../repositories/signaling_repository.dart';

enum LinkState { idle, connecting, live, reconnecting, failed, closed }

/// Viewer-side WebRTC engine for ONE camera. It never shows a "live" state
/// until the peer connection is really connected.
class ViewerConnection {
  ViewerConnection({
    required this.cameraId,
    required this.viewerUid,
    required this.viewerName,
    required this.signaling,
    required this.config,
  });

  final String cameraId;
  final String viewerUid;
  final String viewerName;
  final SignalingRepository signaling;
  final AppConfig config;

  static const offerTimeout = Duration(seconds: 15);
  static const disconnectGrace = Duration(seconds: 12);

  final RTCVideoRenderer renderer = RTCVideoRenderer();

  void Function(LinkState state, String? reason)? onState;
  void Function(ConnectionQuality quality)? onQuality;
  void Function(Map<String, dynamic> message)? onControl;

  LinkState _state = LinkState.idle;
  LinkState get state => _state;

  RTCPeerConnection? _pc;
  String? _sessionId;
  MediaStream? _remoteStream;
  RTCDataChannel? _control;
  RTCRtpSender? _audioSender;
  MediaStream? _micStream;
  MediaStreamTrack? _micTrack;

  StreamSubscription<StreamSession?>? _sessionSub;
  StreamSubscription<Map<String, dynamic>>? _candSub;
  Timer? _offerTimer;
  Timer? _graceTimer;
  Timer? _statsTimer;

  bool _gotOffer = false;
  bool _closing = false;
  bool _speakerMuted = false;

  // stats deltas
  int? _prevLost;
  int? _prevRecv;
  int? _prevBytes;
  DateTime? _prevAt;

  bool _rendererReady = false;

  MediaStreamTrack? get videoTrack {
    final t = _remoteStream?.getVideoTracks();
    return (t == null || t.isEmpty) ? null : t.first;
  }

  bool get hasVideo => videoTrack != null;

  Future<void> initRenderer() async {
    if (_rendererReady) return;
    await renderer.initialize();
    _rendererReady = true;
  }

  // -------------------------------------------------------------- connect

  Future<void> connect() async {
    if (_state == LinkState.connecting || _state == LinkState.live) return;
    _closing = false;
    _gotOffer = false;
    _resetStats();
    _setState(LinkState.connecting);
    try {
      await initRenderer();
      await Helper.setSpeakerphoneOn(true);
      final sessionId = await signaling.createSession(
        cameraId: cameraId,
        viewerUid: viewerUid,
        viewerName: viewerName,
      );
      _sessionId = sessionId;

      final pc = await createPeerConnection({
        'iceServers': config.iceServers,
        'sdpSemantics': 'unified-plan',
      });
      _pc = pc;

      pc.onTrack = (RTCTrackEvent e) {
        if (e.streams.isNotEmpty) {
          _remoteStream = e.streams.first;
          renderer.srcObject = _remoteStream;
          _applySpeaker();
        }
      };
      pc.onIceCandidate = (c) {
        if (c.candidate == null) return;
        signaling.addCandidate(
          cameraId: cameraId,
          sessionId: sessionId,
          from: 'viewer',
          candidate: {
            'candidate': c.candidate,
            'sdpMid': c.sdpMid,
            'sdpMLineIndex': c.sdpMLineIndex,
          },
        );
      };
      pc.onConnectionState = _onConnectionState;
      pc.onDataChannel = (ch) {
        _control = ch;
        ch.onMessage = (m) {
          try {
            onControl?.call(jsonDecode(m.text) as Map<String, dynamic>);
          } catch (_) {}
        };
      };

      _sessionSub = signaling.watchSession(cameraId, sessionId).listen(
            _onSession,
            onError: (Object e) => _fail('Signaling error: $e'),
          );
      _offerTimer = Timer(offerTimeout, () {
        if (!_gotOffer) {
          _fail('The camera did not respond. It may be offline or not streaming.');
        }
      });
    } catch (e) {
      _fail('Could not start connection: $e');
    }
  }

  Future<void> _onSession(StreamSession? s) async {
    if (_closing) return;
    if (s == null || s.state == 'closed') {
      if (_state != LinkState.failed && _state != LinkState.closed) {
        _fail('The camera ended the session.');
      }
      return;
    }
    if (s.offer != null && !_gotOffer) {
      _gotOffer = true;
      _offerTimer?.cancel();
      await _answer(s.offer!);
    }
  }

  Future<void> _answer(Map<String, dynamic> offer) async {
    final pc = _pc;
    final sessionId = _sessionId;
    if (pc == null || sessionId == null) return;
    try {
      await pc.setRemoteDescription(RTCSessionDescription(
          offer['sdp'] as String?, offer['type'] as String?));

      // Allow two-way audio: the sender stays empty (no microphone access)
      // until the user explicitly starts talking.
      for (final t in await pc.getTransceivers()) {
        if (t.receiver.track?.kind == 'audio') {
          await t.setDirection(TransceiverDirection.SendRecv);
          _audioSender = t.sender;
        }
      }

      final answer = await pc.createAnswer();
      await pc.setLocalDescription(answer);
      await signaling.setAnswer(
          cameraId, sessionId, {'sdp': answer.sdp, 'type': answer.type});

      _candSub = signaling
          .watchCandidates(
              cameraId: cameraId, sessionId: sessionId, from: 'camera')
          .listen((m) {
        pc.addCandidate(RTCIceCandidate(
          m['candidate'] as String?,
          m['sdpMid'] as String?,
          (m['sdpMLineIndex'] as num?)?.toInt(),
        ));
      });
    } catch (e) {
      _fail('Could not negotiate the connection: $e');
    }
  }

  void _onConnectionState(RTCPeerConnectionState st) {
    if (_closing) return;
    switch (st) {
      case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
        _graceTimer?.cancel();
        _setState(LinkState.live);
        _statsTimer ??=
            Timer.periodic(const Duration(seconds: 2), (_) => _pollStats());
      case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
        _setState(LinkState.reconnecting);
        _graceTimer?.cancel();
        _graceTimer = Timer(disconnectGrace, () {
          if (_state == LinkState.reconnecting) _fail('Connection lost.');
        });
      case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        _fail('Connection failed. Check that both phones have network access.');
      default:
        break;
    }
  }

  // ------------------------------------------------------------- controls

  /// Mute / unmute the camera's audio on this phone.
  void setSpeakerMuted(bool muted) {
    _speakerMuted = muted;
    _applySpeaker();
  }

  void _applySpeaker() {
    for (final t in _remoteStream?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      t.enabled = !_speakerMuted;
    }
  }

  /// Two-way talk. The microphone is only opened while talking and released
  /// again as soon as the user stops.
  Future<void> setTalking(bool on) async {
    if (on) {
      if (_audioSender == null) {
        throw StateError('Two-way audio is not available on this connection.');
      }
      if (_micTrack == null) {
        _micStream = await navigator.mediaDevices.getUserMedia({
          'audio': {
            'echoCancellation': true,
            'noiseSuppression': true,
            'autoGainControl': true,
          },
          'video': false,
        });
        _micTrack = _micStream!.getAudioTracks().first;
        await _audioSender!.replaceTrack(_micTrack);
      }
      _micTrack!.enabled = true;
      _send({'t': 'talk', 'on': true});
    } else {
      _send({'t': 'talk', 'on': false});
      await _releaseMic();
    }
  }

  Future<void> _releaseMic() async {
    try {
      await _audioSender?.replaceTrack(null);
    } catch (_) {}
    await _micTrack?.stop();
    await _micStream?.dispose();
    _micTrack = null;
    _micStream = null;
  }

  /// Ask the camera phone to switch between front and rear camera.
  void requestSwitchCamera() => _send({'t': 'switch'});

  void _send(Map<String, dynamic> msg) {
    final ch = _control;
    if (ch == null || ch.state != RTCDataChannelState.RTCDataChannelOpen) return;
    ch.send(RTCDataChannelMessage(jsonEncode(msg)));
  }

  /// Captures the current real frame, or null if no video is playing.
  Future<Uint8List?> captureFrame() async {
    final t = videoTrack;
    if (t == null || _state != LinkState.live) return null;
    try {
      final buf = await t.captureFrame();
      return buf.asUint8List();
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------- stats

  void _resetStats() {
    _prevLost = _prevRecv = _prevBytes = null;
    _prevAt = null;
  }

  double? _num(Object? v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  Future<void> _pollStats() async {
    final pc = _pc;
    if (pc == null || _state != LinkState.live) return;
    try {
      final reports = await pc.getStats();
      final byId = {for (final r in reports) r.id: r};
      double? rtt;
      double? fps;
      int? lost;
      int? recv;
      int? bytes;
      String? localCandidateId;

      for (final r in reports) {
        final v = r.values;
        if (r.type == 'inbound-rtp' &&
            (v['kind'] == 'video' || v['mediaType'] == 'video')) {
          lost = _num(v['packetsLost'])?.toInt();
          recv = _num(v['packetsReceived'])?.toInt();
          bytes = _num(v['bytesReceived'])?.toInt();
          fps = _num(v['framesPerSecond']);
        } else if (r.type == 'candidate-pair' &&
            (v['nominated'] == true || v['state'] == 'succeeded')) {
          final t = _num(v['currentRoundTripTime']);
          if (t != null) {
            rtt = t * 1000;
            localCandidateId = v['localCandidateId']?.toString();
          }
        }
      }

      final now = DateTime.now();
      double? lossPct;
      double? kbps;
      if (lost != null && recv != null && _prevLost != null && _prevRecv != null) {
        final dLost = lost - _prevLost!;
        final dRecv = recv - _prevRecv!;
        final total = dLost + dRecv;
        if (total > 0) lossPct = (dLost / total * 100).clamp(0, 100).toDouble();
      }
      if (bytes != null && _prevBytes != null && _prevAt != null) {
        final secs = now.difference(_prevAt!).inMilliseconds / 1000;
        if (secs > 0) kbps = (bytes - _prevBytes!) * 8 / secs / 1000;
      }
      _prevLost = lost;
      _prevRecv = recv;
      _prevBytes = bytes;
      _prevAt = now;

      final relay = localCandidateId != null &&
          byId[localCandidateId]?.values['candidateType'] == 'relay';

      onQuality?.call(ConnectionQuality(
        level: ConnectionQuality.classify(
            rttMs: rtt, lossPercent: lossPct, fps: fps),
        rttMs: rtt,
        lossPercent: lossPct,
        bitrateKbps: kbps,
        fps: fps,
        usesRelay: relay,
      ));
    } catch (_) {}
  }

  // ------------------------------------------------------------- teardown

  void _setState(LinkState s, [String? reason]) {
    if (_state == s && reason == null) return;
    _state = s;
    onState?.call(s, reason);
  }

  void _fail(String reason) {
    if (_state == LinkState.failed || _state == LinkState.closed) return;
    _teardown(deleteSession: true);
    _setState(LinkState.failed, reason);
  }

  Future<void> disconnect() async {
    _closing = true;
    await _teardown(deleteSession: true);
    _setState(LinkState.closed);
  }

  Future<void> _teardown({required bool deleteSession}) async {
    _offerTimer?.cancel();
    _graceTimer?.cancel();
    _statsTimer?.cancel();
    _statsTimer = null;
    await _sessionSub?.cancel();
    await _candSub?.cancel();
    _sessionSub = null;
    _candSub = null;
    await _releaseMic();
    try {
      await _control?.close();
    } catch (_) {}
    _control = null;
    try {
      await _pc?.close();
    } catch (_) {}
    _pc = null;
    _audioSender = null;
    renderer.srcObject = null;
    _remoteStream = null;
    final sid = _sessionId;
    _sessionId = null;
    if (deleteSession && sid != null) {
      await signaling.deleteSession(cameraId, sid);
    }
  }

  Future<void> dispose() async {
    _closing = true;
    await _teardown(deleteSession: true);
    if (_rendererReady) {
      await renderer.dispose();
      _rendererReady = false;
    }
  }
}
