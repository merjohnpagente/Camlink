import 'package:camlink/core/utils/formatters.dart';
import 'package:camlink/domain/models/connection_quality.dart';
import 'package:camlink/domain/models/pairing_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PairingPayload', () {
    test('round-trips', () {
      final p = PairingPayload(sessionId: secureToken(24), cameraId: 'cam123');
      final parsed = PairingPayload.tryParse(p.encode());
      expect(parsed, isNotNull);
      expect(parsed!.sessionId, p.sessionId);
      expect(parsed.cameraId, 'cam123');
    });

    test('rejects foreign or malformed QR content', () {
      expect(PairingPayload.tryParse('https://example.com'), isNull);
      expect(PairingPayload.tryParse('{"app":"other","v":1}'), isNull);
      expect(
          PairingPayload.tryParse(
              '{"app":"camlink","v":99,"s":"aaaaaaaaaaaaaaaaaaaaaaaa","c":"x"}'),
          isNull);
      expect(PairingPayload.tryParse('{"app":"camlink","v":1,"s":"short","c":"x"}'),
          isNull);
    });
  });

  group('secureToken', () {
    test('is url-safe, long and unique', () {
      final a = secureToken(24);
      final b = secureToken(24);
      expect(a.length, 32);
      expect(a, isNot(b));
      expect(RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(a), isTrue);
    });
  });

  group('ConnectionQuality.classify', () {
    test('no data is unknown, never "good"', () {
      expect(ConnectionQuality.classify(), QualityLevel.unknown);
    });
    test('thresholds', () {
      expect(ConnectionQuality.classify(rttMs: 20, lossPercent: 0, fps: 30),
          QualityLevel.excellent);
      expect(ConnectionQuality.classify(rttMs: 120, lossPercent: 0, fps: 30),
          QualityLevel.good);
      expect(ConnectionQuality.classify(rttMs: 250, lossPercent: 0, fps: 30),
          QualityLevel.fair);
      expect(ConnectionQuality.classify(rttMs: 20, lossPercent: 12, fps: 30),
          QualityLevel.poor);
      expect(ConnectionQuality.classify(rttMs: 20, lossPercent: 0, fps: 3),
          QualityLevel.poor);
    });
  });

  group('formatters', () {
    test('duration', () {
      expect(formatDuration(const Duration(seconds: 65)), '01:05');
      expect(formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)),
          '1:02:03');
    });
    test('bytes', () {
      expect(formatBytes(512), '512 B');
      expect(formatBytes(1536), '1.5 KB');
    });
    test('relative time', () {
      final now = DateTime(2026, 12, 11, 12, 0);
      expect(formatRelative(null, now: now), 'Never');
      expect(formatRelative(now.subtract(const Duration(seconds: 5)), now: now),
          'Just now');
      expect(formatRelative(now.subtract(const Duration(minutes: 5)), now: now),
          '5 min ago');
    });
  });
}
