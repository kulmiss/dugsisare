<?php

namespace Tests\Support;

use App\Services\Google\GoogleKeyProvider;
use Firebase\JWT\JWT;

/**
 * Signs Google-like ID tokens with a test RSA key and serves the matching
 * public key, so tests run the real verifier without calling Google.
 */
class FakeGoogle implements GoogleKeyProvider
{
    public const CLIENT_ID = 'test-web-client.apps.googleusercontent.com';

    private string $privatePem = '';

    private array $jwk;

    public function __construct(public string $kid = 'test-kid')
    {
        $key = openssl_pkey_new(['private_key_bits' => 2048, 'private_key_type' => OPENSSL_KEYTYPE_RSA]);
        openssl_pkey_export($key, $this->privatePem);
        $d = openssl_pkey_get_details($key)['rsa'];
        $b64 = fn ($v) => rtrim(strtr(base64_encode($v), '+/', '-_'), '=');
        $this->jwk = ['kty' => 'RSA', 'alg' => 'RS256', 'use' => 'sig', 'kid' => $kid, 'n' => $b64($d['n']), 'e' => $b64($d['e'])];
    }

    public function keys(): array
    {
        return ['keys' => [$this->jwk]];
    }

    public function token(array $overrides = [], ?string $kid = null): string
    {
        $now = time();
        $claims = array_merge([
            'iss' => 'https://accounts.google.com',
            'aud' => self::CLIENT_ID,
            'sub' => '1234567890',
            'email' => 'amina@example.com',
            'email_verified' => true,
            'name' => 'Amina Hassan',
            'picture' => 'https://example.com/a.png',
            'iat' => $now,
            'exp' => $now + 3600,
        ], $overrides);

        return JWT::encode($claims, $this->privatePem, 'RS256', $kid ?? $this->kid);
    }
}
