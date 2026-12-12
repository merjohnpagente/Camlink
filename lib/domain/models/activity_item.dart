/// A real event that happened on this device (never fabricated).
enum ActivityType {
  pairingApproved,
  pairingRejected,
  cameraAdded,
  streamStarted,
  streamStopped,
  viewerConnected,
  viewerDisconnected,
  recordingSaved,
  snapshotSaved,
}

class ActivityItem {
  const ActivityItem({
    required this.type,
    required this.title,
    required this.at,
    this.detail,
  });

  final ActivityType type;
  final String title;
  final String? detail;
  final DateTime at;

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'title': title,
        'detail': detail,
        'at': at.toIso8601String(),
      };

  static ActivityItem? fromJson(Map<String, dynamic> j) {
    final type = ActivityType.values.where((t) => t.name == j['type']);
    final at = DateTime.tryParse(j['at'] as String? ?? '');
    if (type.isEmpty || at == null) return null;
    return ActivityItem(
      type: type.first,
      title: j['title'] as String? ?? '',
      detail: j['detail'] as String?,
      at: at,
    );
  }
}
