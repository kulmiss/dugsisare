import 'package:flutter/widgets.dart' show TextDirection;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;

/// "2.4 MB". Decimal megabytes, like phones show storage.
String formatBytes(int bytes) {
  if (bytes < 1000) return '$bytes B';
  if (bytes < 1000 * 1000) return '${(bytes / 1000).toStringAsFixed(0)} KB';
  if (bytes < 1000 * 1000 * 1000) {
    return '${(bytes / 1000 / 1000).toStringAsFixed(1)} MB';
  }
  return '${(bytes / 1000 / 1000 / 1000).toStringAsFixed(2)} GB';
}

/// "3:18", and "1:24:10" from one hour.
String formatClock(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  final m = d.inMinutes;
  final s = two(d.inSeconds % 60);
  return m < 60 ? '$m:$s' : '${m ~/ 60}:${two(m % 60)}:$s';
}

/// Current time. Tests pin it so goldens do not change with the clock.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// "14 Dec 2027", in the phone's time zone.
String formatDate(DateTime d) =>
    DateFormat('d MMM y', 'en').format(d.toLocal());

/// "$8" or "$0.67": whole dollars without cents.
String formatUsd(num amount) {
  final cents = (amount * 100).round();
  return cents % 100 == 0
      ? '\$${cents ~/ 100}'
      : '\$${(cents / 100).toStringAsFixed(2)}';
}

/// Right to left for text that is mostly Arabic, like a question in the Arabic subject.
/// Null (as the app, left to right) for everything else.
TextDirection? directionOf(String text) =>
    Bidi.detectRtlDirectionality(text) ? TextDirection.rtl : null;

/// Arabic words inside an English sentence, kept together so they do not mix up its order.
String keepTogether(String text) =>
    Bidi.hasAnyRtl(text) ? '\u2068$text\u2069' : text;
