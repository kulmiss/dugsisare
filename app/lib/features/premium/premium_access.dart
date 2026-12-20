import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api/api_client.dart';
import '../../core/config/env.dart';
import '../../core/storage/prefs.dart';
import '../../core/widgets/format.dart';
import '../auth/auth_controller.dart';

/// How long a Premium status from the server is trusted without checking in.
const premiumOfflineDays = 30;

/// The server's public key. Tests swap it for their own.
final premiumPublicKeyProvider = Provider<String>((_) => Env.premiumPublicKey);

/// Premium status as the server signed it. Never built from the phone alone.
class PremiumStatus {
  const PremiumStatus({
    required this.userId,
    required this.active,
    required this.until,
    required this.issuedAt,
  });

  final int userId;
  final bool active;
  final DateTime? until;
  final DateTime issuedAt;

  factory PremiumStatus.fromPayload(String payload) {
    final j = jsonDecode(payload) as Map<String, dynamic>;
    final until = j['until'] as String?;
    return PremiumStatus(
      userId: j['user_id'] as int,
      active: j['active'] as bool,
      until: until == null ? null : DateTime.parse(until),
      issuedAt: DateTime.parse(j['issued_at'] as String),
    );
  }

  /// True if this status gives Premium at [now] to [userId].
  /// [now] never counts as earlier than when the server issued the status
  /// or than the latest time this phone has seen, so a clock set back does not help.
  bool activeFor(int userId, DateTime now, {DateTime? lastSeen}) {
    if (!active || until == null || userId != this.userId) return false;
    var t = now.toUtc();
    for (final floor in [issuedAt, ?lastSeen?.toUtc()]) {
      if (t.isBefore(floor)) t = floor;
    }
    final trustedUntil = issuedAt.add(const Duration(days: premiumOfflineDays));
    return t.isBefore(until!) && t.isBefore(trustedUntil);
  }
}

/// Checks the server's Ed25519 signature. Returns null if anything is wrong.
Future<PremiumStatus?> verifySignedStatus(
  Map<String, dynamic> signed,
  String publicKeyB64,
) async {
  try {
    if (publicKeyB64.isEmpty) return null;
    final payload = signed['payload'] as String;
    final sig = base64Decode(signed['signature'] as String);
    final key = base64Decode(publicKeyB64);
    if (sig.length != 64 || key.length != 32) return null;
    final ok = await Ed25519().verify(
      utf8.encode(payload),
      signature: Signature(
        sig,
        publicKey: SimplePublicKey(key, type: KeyPairType.ed25519),
      ),
    );
    return ok ? PremiumStatus.fromPayload(payload) : null;
  } catch (_) {
    return null;
  }
}

/// Holds the last Premium status the server signed, kept on the phone for offline use.
class PremiumController extends Notifier<PremiumStatus?> {
  static const _statusKey = 'premium_status';
  static const _seenKey = 'premium_seen_at';
  DateTime? _lastAsked;

  @override
  PremiumStatus? build() {
    ref.listen(authControllerProvider, (prev, next) {
      if (next is SignedOut) clear();
      if (next is SignedIn && prev is! SignedIn) refresh();
    });
    // Check the server when the app starts and each time it comes back to the front.
    final lifecycle = AppLifecycleListener(onResume: () => refresh(minGap: 5));
    ref.onDispose(lifecycle.dispose);
    Future.microtask(() async {
      await loadSaved();
      await refresh();
    });
    return null;
  }

  /// The latest time this phone has seen while checking Premium.
  DateTime? get lastSeen {
    final ms = ref.read(sharedPreferencesProvider).getInt(_seenKey);
    return ms == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  }

  Future<void> _markSeen(SharedPreferences prefs) async {
    final now = ref.read(clockProvider)().toUtc();
    final seen = lastSeen;
    if (seen == null || now.isAfter(seen)) {
      await prefs.setInt(_seenKey, now.millisecondsSinceEpoch);
    }
  }

  /// Reads the saved status and checks its signature again.
  Future<void> loadSaved() async {
    if (!ref.mounted) return;
    final prefs = ref.read(sharedPreferencesProvider);
    final key = ref.read(premiumPublicKeyProvider);
    final raw = prefs.getString(_statusKey);
    if (raw == null) return;
    PremiumStatus? s;
    try {
      s = await verifySignedStatus(
        jsonDecode(raw) as Map<String, dynamic>,
        key,
      );
    } catch (_) {}
    if (!ref.mounted) return;
    if (s == null) await prefs.remove(_statusKey);
    if (!ref.mounted) return;
    await _markSeen(prefs);
    if (ref.mounted) state = s;
  }

  /// Asks the server. Offline or server trouble: keep the last known status.
  /// [minGap] (minutes) skips the call if the server was asked that recently.
  Future<void> refresh({int minGap = 0}) async {
    if (!ref.mounted || ref.read(authControllerProvider) is! SignedIn) return;
    final now = ref.read(clockProvider)();
    if (minGap > 0 &&
        _lastAsked != null &&
        now.difference(_lastAsked!).inMinutes < minGap) {
      return;
    }
    _lastAsked = now;
    final dio = ref.read(dioProvider);
    try {
      final res = await dio.get<Map<String, dynamic>>('/premium');
      await accept(res.data!);
    } on DioException {
      await loadSaved();
    }
  }

  /// Takes a signed status from the server (GET /premium or a payment answer).
  Future<bool> accept(Map<String, dynamic> signed) async {
    if (!ref.mounted) return false;
    final prefs = ref.read(sharedPreferencesProvider);
    final key = ref.read(premiumPublicKeyProvider);
    final s = await verifySignedStatus(signed, key);
    if (!ref.mounted) return false;
    final auth = ref.read(authControllerProvider);
    if (s == null || auth is! SignedIn || s.userId != auth.user.id) {
      return false;
    }
    await prefs.setString(
      _statusKey,
      jsonEncode({
        'payload': signed['payload'],
        'signature': signed['signature'],
      }),
    );
    if (!ref.mounted) return false;
    // The server's time is the truth. A "latest time seen" after it came from a phone
    // clock that was set ahead by mistake; kept, it would end Premium for good once the
    // clock is put right. The server's time still stops a clock set back from here.
    final seen = lastSeen;
    if (seen != null && seen.isAfter(s.issuedAt)) {
      await prefs.setInt(_seenKey, s.issuedAt.millisecondsSinceEpoch);
    }
    if (!ref.mounted) return false;
    await _markSeen(prefs);
    if (ref.mounted) state = s;
    return true;
  }

  Future<void> clear() async {
    final prefs = ref.read(sharedPreferencesProvider);
    state = null;
    await prefs.remove(_statusKey);
  }
}

final premiumControllerProvider =
    NotifierProvider<PremiumController, PremiumStatus?>(PremiumController.new);

/// True when the student has Premium right now: signed by the server,
/// for this user, not past the end date, and checked within 30 days.
final premiumActiveProvider = Provider<bool>((ref) {
  final status = ref.watch(premiumControllerProvider);
  final auth = ref.watch(authControllerProvider);
  if (status == null || auth is! SignedIn) return false;
  final c = ref.read(premiumControllerProvider.notifier);
  return status.activeFor(
    auth.user.id,
    ref.watch(clockProvider)(),
    lastSeen: c.lastSeen,
  );
});
