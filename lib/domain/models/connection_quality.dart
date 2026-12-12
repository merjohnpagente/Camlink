enum QualityLevel { unknown, excellent, good, fair, poor }

/// Live link quality derived from real WebRTC stats (never simulated).
class ConnectionQuality {
  const ConnectionQuality({
    this.level = QualityLevel.unknown,
    this.rttMs,
    this.lossPercent,
    this.bitrateKbps,
    this.fps,
    this.usesRelay = false,
  });

  static const unknown = ConnectionQuality();

  final QualityLevel level;
  final double? rttMs;
  final double? lossPercent;
  final double? bitrateKbps;
  final double? fps;
  final bool usesRelay;

  String get label => switch (level) {
        QualityLevel.excellent => 'Excellent',
        QualityLevel.good => 'Good',
        QualityLevel.fair => 'Fair',
        QualityLevel.poor => 'Poor',
        QualityLevel.unknown => 'Measuring',
      };

  /// Number of filled bars (0-4) for the signal indicator.
  int get bars => switch (level) {
        QualityLevel.excellent => 4,
        QualityLevel.good => 3,
        QualityLevel.fair => 2,
        QualityLevel.poor => 1,
        QualityLevel.unknown => 0,
      };

  static QualityLevel classify({double? rttMs, double? lossPercent, double? fps}) {
    if (rttMs == null && lossPercent == null && fps == null) {
      return QualityLevel.unknown;
    }
    final rtt = rttMs ?? 0;
    final loss = lossPercent ?? 0;
    if (loss > 8 || rtt > 400 || (fps != null && fps < 5)) {
      return QualityLevel.poor;
    }
    if (loss > 3 || rtt > 200 || (fps != null && fps < 12)) {
      return QualityLevel.fair;
    }
    if (loss > 1 || rtt > 80) return QualityLevel.good;
    return QualityLevel.excellent;
  }
}
