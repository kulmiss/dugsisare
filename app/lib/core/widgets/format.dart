import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "2.4 MB". Decimal megabytes, like phones show storage.
String formatBytes(int bytes) {
  if (bytes < 1000) return '$bytes B';
  if (bytes < 1000 * 1000) return '${(bytes / 1000).toStringAsFixed(0)} KB';
  if (bytes < 1000 * 1000 * 1000) {
    return '${(bytes / 1000 / 1000).toStringAsFixed(1)} MB';
  }
  return '${(bytes / 1000 / 1000 / 1000).toStringAsFixed(2)} GB';
}

/// "3:18"
String formatClock(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

/// Current time. Tests pin it so goldens do not change with the clock.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
