/// Build-time settings. Pass with --dart-define. Nothing secret lives here.
class Env {
  Env._();

  /// Laravel API base, for example https://api.example.com/api/v1
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/api/v1',
  );

  /// Google OAuth "Web" client id. Google puts it in the ID token audience,
  /// and the server checks it. This is public, not a secret.
  static const googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );

  /// Public half of the server's Premium signing key (base64, 32 bytes).
  /// Print it on the server with: php artisan dugsi:premium-keys
  /// It is public: it can only check signatures, never make them.
  static const premiumPublicKey = String.fromEnvironment('PREMIUM_PUBLIC_KEY');
}
