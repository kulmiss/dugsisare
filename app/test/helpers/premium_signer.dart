import 'dart:convert';

import 'package:cryptography/cryptography.dart';

/// Signs Premium status like the Laravel server does (Ed25519), for tests.
class PremiumSigner {
  PremiumSigner._(this._pair, this.publicKeyB64);
  final SimpleKeyPair _pair;
  final String publicKeyB64;

  static Future<PremiumSigner> create() async {
    final pair = await Ed25519().newKeyPair();
    final pub = await pair.extractPublicKey();
    return PremiumSigner._(pair, base64Encode(pub.bytes));
  }

  /// {"payload": "...", "signature": "..."} as GET /premium returns it.
  Future<Map<String, Object?>> sign({
    int userId = 1,
    bool active = true,
    String? until = '2027-12-14T09:00:00Z',
    String issuedAt = '2026-12-14T06:00:00Z',
  }) async {
    final payload = jsonEncode({
      'user_id': userId,
      'active': active,
      'until': until,
      'issued_at': issuedAt,
    });
    final sig = await Ed25519().sign(utf8.encode(payload), keyPair: _pair);
    return {'payload': payload, 'signature': base64Encode(sig.bytes)};
  }
}
