import 'dart:convert';
import 'dart:math';

import 'package:intl/intl.dart';

/// URL-safe random token with [bytes] bytes of entropy from a CSPRNG.
String secureToken([int bytes = 24]) {
  final rnd = Random.secure();
  final data = List<int>.generate(bytes, (_) => rnd.nextInt(256));
  return base64UrlEncode(data).replaceAll('=', '');
}

String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB', 'TB'];
  var v = bytes / 1024;
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  return '${v.toStringAsFixed(v >= 100 ? 0 : 1)} ${units[i]}';
}

String formatDateTime(DateTime t) => DateFormat('d MMM yyyy, HH:mm').format(t);

/// "Just now", "5 min ago", "Yesterday, 14:02", "12 Oct".
String formatRelative(DateTime? t, {DateTime? now}) {
  if (t == null) return 'Never';
  final n = now ?? DateTime.now();
  final diff = n.difference(t);
  if (diff.inSeconds < 45) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24 && n.day == t.day) {
    return '${diff.inHours} h ago';
  }
  final yesterday = n.subtract(const Duration(days: 1));
  if (t.year == yesterday.year &&
      t.month == yesterday.month &&
      t.day == yesterday.day) {
    return 'Yesterday, ${DateFormat('HH:mm').format(t)}';
  }
  return DateFormat('d MMM').format(t);
}

String greetingFor(DateTime now) {
  final h = now.hour;
  if (h < 12) return 'Good morning';
  if (h < 18) return 'Good afternoon';
  return 'Good evening';
}
