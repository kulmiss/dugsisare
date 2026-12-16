import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config/env.dart';

/// The installed app version, like "1.0.0". Loaded in main(). Empty = unknown.
final appVersionProvider = Provider<String>((_) => '');

const androidPackage = 'com.kulmis.dugsisare';

final playStoreUrl = Uri.parse(
  'https://play.google.com/store/apps/details?id=$androidPackage',
);

/// A public page on the Laravel server, like /privacy.
/// The API lives at `site/api/v1`, so the site is the part before /api.
Uri webPage(String path) {
  final api = Uri.parse(Env.apiBaseUrl);
  final i = api.path.indexOf('/api');
  final base = i < 0 ? '' : api.path.substring(0, i);
  return api.replace(path: '$base$path');
}

/// True when [current] is older than [minimum]. "1.2" equals "1.2.0".
/// If either version cannot be read, the app is never blocked.
bool isOlderVersion(String current, String minimum) {
  List<int>? parse(String v) {
    final core = v.split(RegExp(r'[+-]')).first.trim();
    if (core.isEmpty) return null;
    final parts = core.split('.').map(int.tryParse).toList();
    return parts.contains(null) ? null : parts.cast<int>();
  }

  final a = parse(current), b = parse(minimum);
  if (a == null || b == null) return false;
  for (var i = 0; i < 3 || i < a.length || i < b.length; i++) {
    final x = i < a.length ? a[i] : 0, y = i < b.length ? b[i] : 0;
    if (x != y) return x < y;
  }
  return false;
}
