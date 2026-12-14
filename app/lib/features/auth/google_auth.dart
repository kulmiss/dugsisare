import 'package:google_sign_in/google_sign_in.dart';

import '../../core/config/env.dart';

/// Gets a Google ID token. The server checks the token, never the app.
abstract class GoogleAuth {
  Future<String> getIdToken();
  Future<void> signOut();
}

class GoogleAuthException implements Exception {
  GoogleAuthException(this.cancelled);
  final bool cancelled;
}

class PluginGoogleAuth implements GoogleAuth {
  bool _ready = false;

  Future<void> _init() async {
    if (_ready) return;
    await GoogleSignIn.instance.initialize(
      serverClientId: Env.googleServerClientId.isEmpty
          ? null
          : Env.googleServerClientId,
    );
    _ready = true;
  }

  @override
  Future<String> getIdToken() async {
    await _init();
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null) throw GoogleAuthException(false);
      return token;
    } on GoogleSignInException catch (e) {
      throw GoogleAuthException(e.code == GoogleSignInExceptionCode.canceled);
    }
  }

  @override
  Future<void> signOut() async {
    await _init();
    await GoogleSignIn.instance.signOut();
  }
}
