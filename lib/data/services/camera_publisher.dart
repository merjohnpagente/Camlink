import 'dart:async';
import 'dart:convert';

import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../core/config/app_config.dart';
import '../../domain/models/stream_session.dart';
import '../repositories/signaling_repository.dart';

class _Peer {
  _Peer(this.session, this.pc, this.viewer);
  final StreamSession session;
  final RTCPeerConnection pc;
  final ConnectedViewer viewer;
  RTCDataChannel? control;
  StreamSubscription<Map<String, dynamic>>? candidateSub;
  Timer? graceTimer;
  bool remoteSet = false;
  final List<RTCIceCandidate> pending = [];
}

/// Camera-side WebRTC engine. Captures the camera + microphone *only* after
/// [start] is called by the user, and answers viewer requests by creating one
/// RTCPeerConnection per viewer (max [maxViewers]).
class CameraPublisher {
  CameraPublisher({required this.signaling, required this.config});

  final SignalingRepository signaling;
  final AppConfig config;

  static const maxViewers = 4;
  static const _staleRequest = Duration(seconds: 90);
  static const _disconnectGrace = Duration(seconds: 15);

  MediaStream? _stream;
  String? _cameraId;
  bool _rear = true;
  bool _micEnabled = true;
  StreamSubscription<List<SessionChange>>? _sessionsSub;
  final Map<String, _Peer> _peers = {};
  final _viewersCtrl = StreamController<List<ConnectedViewer>>.broadcast();

  /// Extra fields (e.g. battery) merged into status messages to viewers.
  Map<String, dynamic> Function()? statusExtras;
  void Function(String message)? onError;

  MediaStream? get localStream => _stream;
  bool get isRear => _rear;
  bool get micEnabled => _micEnabled;
  bool get isRunning => _stream != null;
  Stream<List<ConnectedViewer>> get viewers => _viewersCtrl.stream;
  List<ConnectedViewer> get currentViewers =>
      _peers.values.map((p) => p.viewer).toList();

  Future<void> start({required String cameraId}) async {
    if (_stream != null) return;
    _cameraId = cameraId;
    _rear = config.startWithRearCamera;
    _micEnabled = true;
    final q = config.quality;
    _stream = await navigator.mediaDevices.getUserMedia({
      'audio': {
        'echoCancellation': true,
        'noiseSuppression': true,
        'autoGainControl': true,
      },
      'video': {
        'facingMode': _rear ? 'environment' : 'user',
        'width': {'ideal': q.width},
        'height': {'ideal': q.height},
        'frameRate': {'ideal': q.fps},
      },
    });
    await Helper.setSpeakerphoneOn(true);
    await signaling.purgeSessions(cameraId);
    _sessionsSub = signaling.watchSessions(cameraId).listen(
          _onChanges,
          onError: (Object e) => onError?.call('Signaling error: $e'),
        );
  }

  Future<void> stop() async {
    await _sessionsSub?.cancel();
    _sessionsSub = null;
    for (final id in _peers.keys.toList()) {
      await _drop(id, markClosed: true);
    }
    final s = _stream;
    _stream = null;
    if (s != null) {
      for (final t in s.getTracks()) {
        await t.stop();
      }
      await s.dispose();
    }
    final cameraId = _cameraId;
    if (cameraId != null) await signaling.purgeSessions(cameraId);
    _viewersCtrl.add(const []);
  }

  /// Drops every connected viewer while the camera keeps streaming.
  Future<void> disconnectAllViewers() async {
    for (final id in _peers.keys.toList()) {
      await _drop(id, markClosed: true);
    }
  }

  Future<void> dispose() async {
    await stop();
    await _viewersCtrl.close();
  }

  // ------------------------------------------------------------- controls

  Future<void> switchCamera() async {
    final tracks = _stream?.getVideoTracks();
    if (tracks == null || tracks.isEmpty) return;
    await Helper.switchCamera(tracks.first);
    _rear = !_rear;
    _broadcastStatus();
  }

  void setMicEnabled(bool enabled) {
    _micEnabled = enabled;
    for (final t in _stream?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      t.enabled = enabled;
    }
    _broadcastStatus();
  }

  // ----------------------------------------------------------- signaling

  void _onChanges(List<SessionChange> changes) {
    for (final c in changes) {
      final s = c.session;
      if (c.kind == ChangeKind.removed) {
        _drop(s.id);
        continue;
      }
      if (s.state == 'closed') {
        _drop(s.id);
      } else if (s.state == 'requested' && !_peers.containsKey(s.id)) {
        final created = s.createdAt;
        if (created != null &&
            DateTime.now().difference(created) > _staleRequest) {
          signaling.deleteSession(s.cameraId, s.id);
          continue;
        }
        _accept(s);
      } else if (s.answer != null) {
        final p = _peers[s.id];
        if (p != null) _applyAnswer(p, s.answer!);
      }
    }
  }

  Future<void> _accept(StreamSession s) async {
    final cameraId = _cameraId;
    final stream = _stream;
    if (cameraId == null || stream == null) return;
    if (_peers.length >= maxViewers) {
      await signaling.setState(cameraId, s.id, 'closed');
      return;
    }
    try {
      final pc = await createPeerConnection({
        'iceServers': config.iceServers,
        'sdpSemantics': 'unified-plan',
      });
      final viewer = ConnectedViewer(
          sessionId: s.id, name: s.viewerName, since: DateTime.now());
      final peer = _Peer(s, pc, viewer);
      _peers[s.id] = peer;
      _emit();

      for (final t in stream.getTracks()) {
        await pc.addTrack(t, stream);
      }

      peer.control = await pc.createDataChannel(
          'control', RTCDataChannelInit()..ordered = true);
      peer.control!.onMessage = (m) => _onControl(peer, m);
      peer.control!.onDataChannelState = (st) {
        if (st == RTCDataChannelState.RTCDataChannelOpen) _sendStatus(peer);
      };

      pc.onIceCandidate = (c) {
        if (c.candidate == null) return;
        signaling.addCandidate(
          cameraId: cameraId,
          sessionId: s.id,
          from: 'camera',
          candidate: {
            'candidate': c.candidate,
            'sdpMid': c.sdpMid,
            'sdpMLineIndex': c.sdpMLineIndex,
          },
        );
      };
      pc.onConnectionState = (st) => _onConnectionState(peer, st);

      final offer = await pc.createOffer({
        'offerToReceiveAudio': true,
        'offerToReceiveVideo': false,
      });
      await pc.setLocalDescription(offer);
      await signaling.setOffer(
          cameraId, s.id, {'sdp': offer.sdp, 'type': offer.type});

      peer.candidateSub = signaling
          .watchCandidates(cameraId: cameraId, sessionId: s.id, from: 'viewer')
          .listen((m) => _addRemoteCandidate(peer, m));

      await _applyBitrate(pc);
    } catch (e) {
      onError?.call('Could not accept viewer: $e');
      await _drop(s.id, markClosed: true);
    }
  }

  Future<void> _applyAnswer(_Peer p, Map<String, dynamic> answer) async {
    if (p.remoteSet) return;
    p.remoteSet = true;
    try {
      await p.pc.setRemoteDescription(RTCSessionDescription(
          answer['sdp'] as String?, answer['type'] as String?));
      for (final c in p.pending) {
        await p.pc.addCandidate(c);
      }
      p.pending.clear();
    } catch (e) {
      onError?.call('Could not complete connection: $e');
      await _drop(p.session.id, markClosed: true);
    }
  }

  void _addRemoteCandidate(_Peer p, Map<String, dynamic> m) {
    final c = RTCIceCandidate(
      m['candidate'] as String?,
      m['sdpMid'] as String?,
      (m['sdpMLineIndex'] as num?)?.toInt(),
    );
    if (!p.remoteSet) {
      p.pending.add(c);
    } else {
      p.pc.addCandidate(c);
    }
  }

  void _onConnectionState(_Peer p, RTCPeerConnectionState st) {
    switch (st) {
      case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
        p.graceTimer?.cancel();
        p.viewer.state = 'connected';
        signaling.setState(p.session.cameraId, p.session.id, 'connected');
        _emit();
        _sendStatus(p);
      case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
        p.viewer.state = 'reconnecting';
        _emit();
        p.graceTimer?.cancel();
        p.graceTimer =
            Timer(_disconnectGrace, () => _drop(p.session.id, markClosed: true));
      case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
      case RTCPeerConnectionState.RTCPeerConnectionStateClosed:
        _drop(p.session.id, markClosed: true);
      default:
        break;
    }
  }

  Future<void> _drop(String sessionId, {bool markClosed = false}) async {
    final p = _peers.remove(sessionId);
    if (p == null) return;
    p.graceTimer?.cancel();
    await p.candidateSub?.cancel();
    try {
      await p.control?.close();
    } catch (_) {}
    try {
      await p.pc.close();
    } catch (_) {}
    if (markClosed && _cameraId != null) {
      await signaling.deleteSession(_cameraId!, sessionId);
    }
    _emit();
  }

  Future<void> _applyBitrate(RTCPeerConnection pc) async {
    try {
      for (final sender in await pc.getSenders()) {
        if (sender.track?.kind != 'video') continue;
        final params = sender.parameters;
        final encodings = params.encodings;
        if (encodings == null || encodings.isEmpty) {
          params.encodings = [RTCRtpEncoding()];
        }
        params.encodings![0].maxBitrate = config.quality.kbps * 1000;
        params.encodings![0].maxFramerate = config.quality.fps;
        await sender.setParameters(params);
      }
    } catch (_) {
      // Bitrate hints are best-effort; the stream works without them.
    }
  }

  // --------------------------------------------------------- data channel

  void _onControl(_Peer p, RTCDataChannelMessage m) {
    try {
      final msg = jsonDecode(m.text) as Map<String, dynamic>;
      switch (msg['t']) {
        case 'talk':
          p.viewer.talking = msg['on'] == true;
          _emit();
        case 'switch':
          switchCamera();
      }
    } catch (_) {}
  }

  Map<String, dynamic> _statusMap() => {
        't': 'status',
        'facing': _rear ? 'rear' : 'front',
        'mic': _micEnabled,
        'quality': config.quality.name,
        ...?statusExtras?.call(),
      };

  void _sendStatus(_Peer p) {
    final ch = p.control;
    if (ch == null || ch.state != RTCDataChannelState.RTCDataChannelOpen) {
      return;
    }
    ch.send(RTCDataChannelMessage(jsonEncode(_statusMap())));
  }

  void _broadcastStatus() {
    for (final p in _peers.values) {
      _sendStatus(p);
    }
  }

  /// Push a fresh status (battery etc.) to every viewer.
  void broadcastStatus() => _broadcastStatus();

  void _emit() {
    if (!_viewersCtrl.isClosed) _viewersCtrl.add(currentViewers);
  }
}
