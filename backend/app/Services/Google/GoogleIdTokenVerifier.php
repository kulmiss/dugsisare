<?php

namespace App\Services\Google;

use Firebase\JWT\JWK;
use Firebase\JWT\JWT;
use Throwable;

/**
 * Checks a Google ID token on the server: signature, issuer, audience,
 * expiry and verified email. The app is never trusted for this.
 */
class GoogleIdTokenVerifier
{
    private const ISSUERS = ['accounts.google.com', 'https://accounts.google.com'];

    public function __construct(private GoogleKeyProvider $keys) {}

    /** @return array{sub:string,email:string,name:?string,picture:?string} */
    public function verify(string $idToken): array
    {
        try {
            JWT::$leeway = 60;
            $claims = (array) JWT::decode($idToken, JWK::parseKeySet($this->keys->keys(), 'RS256'));
        } catch (Throwable) {
            throw new InvalidGoogleToken;
        }

        $audiences = array_filter((array) config('services.google.client_ids', []));
        if ($audiences === [] || ! in_array($claims['aud'] ?? null, $audiences, true)) {
            throw new InvalidGoogleToken;
        }
        if (! in_array($claims['iss'] ?? null, self::ISSUERS, true)) {
            throw new InvalidGoogleToken;
        }
        $verified = $claims['email_verified'] ?? false;
        if (empty($claims['sub']) || empty($claims['email']) || ! ($verified === true || $verified === 'true')) {
            throw new InvalidGoogleToken;
        }

        return [
            'sub' => (string) $claims['sub'],
            'email' => strtolower((string) $claims['email']),
            'name' => $claims['name'] ?? null,
            'picture' => $claims['picture'] ?? null,
        ];
    }
}
