<?php

namespace App\Services\Push;

use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use RuntimeException;

/**
 * Firebase Cloud Messaging (HTTP v1). Needs a Firebase service-account JSON file on the server:
 * FIREBASE_CREDENTIALS=/home/<cpanel-user>/secrets/firebase-service-account.json
 * Without it, nothing is sent and nothing breaks.
 */
class FcmClient
{
    public const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

    private ?array $account = null;

    public function isConfigured(): bool
    {
        return $this->account() !== null;
    }

    /**
     * True when Firebase lets us in right now. The scheduled senders ask this first: during an
     * outage they wait for the next run, instead of marking every student as done with nothing sent.
     */
    public function ready(): bool
    {
        if (! $this->isConfigured()) {
            return false;
        }
        try {
            return $this->accessToken() !== '';
        } catch (\Throwable $e) {
            Log::warning('Firebase cannot be reached: '.$e->getMessage());

            return false;
        }
    }

    public function projectId(): ?string
    {
        return $this->account()['project_id'] ?? null;
    }

    /**
     * Sends one message. $target is ['token' => ...] or ['topic' => ...].
     * Returns 'sent', 'unregistered' (token no longer valid) or 'failed'.
     */
    public function send(array $target, string $title, string $body, array $data = []): string
    {
        if (! $this->isConfigured()) {
            return 'failed';
        }
        try {
            $res = Http::withToken($this->accessToken())->timeout(15)->acceptJson()
                ->post("https://fcm.googleapis.com/v1/projects/{$this->projectId()}/messages:send", [
                    'message' => $target + [
                        'notification' => ['title' => $title, 'body' => $body],
                        'data' => array_map('strval', $data),
                        // No click_action: Android then opens the app itself. With one, it looks for a
                        // screen that declares that action, finds none, and a tap does nothing.
                        'android' => ['priority' => 'high'],
                    ],
                ]);
        } catch (\Throwable $e) {
            Log::warning('FCM send failed: '.$e->getMessage());

            return 'failed';
        }
        if ($res->successful()) {
            return 'sent';
        }
        $code = $res->json('error.details.0.errorCode') ?? $res->json('error.status');
        if (isset($target['token']) && ($res->status() === 404 || $code === 'UNREGISTERED')) {
            return 'unregistered';
        }
        if ($res->status() === 401) {
            Cache::forget($this->cacheKey());
        }
        Log::warning('FCM send failed', ['status' => $res->status(), 'code' => $code]);

        return 'failed';
    }

    /** OAuth token from the service account (signed JWT), kept for 50 minutes. */
    private function accessToken(): string
    {
        return Cache::remember($this->cacheKey(), now()->addMinutes(50), function () {
            $a = $this->account();
            $now = time();
            $jwt = $this->jwt([
                'iss' => $a['client_email'],
                'scope' => self::SCOPE,
                'aud' => $a['token_uri'] ?? 'https://oauth2.googleapis.com/token',
                'iat' => $now,
                'exp' => $now + 3600,
            ], $a['private_key']);
            $res = Http::asForm()->timeout(15)->post($a['token_uri'] ?? 'https://oauth2.googleapis.com/token', [
                'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                'assertion' => $jwt,
            ]);
            $token = $res->json('access_token');
            if (! $res->successful() || ! is_string($token)) {
                throw new RuntimeException('Firebase sign-in failed ('.$res->status().')');
            }

            return $token;
        });
    }

    private function jwt(array $claims, string $privateKey): string
    {
        $b64 = fn (string $s) => rtrim(strtr(base64_encode($s), '+/', '-_'), '=');
        $input = $b64(json_encode(['alg' => 'RS256', 'typ' => 'JWT'])).'.'.$b64(json_encode($claims));
        $key = openssl_pkey_get_private($privateKey);
        if ($key === false || ! openssl_sign($input, $signature, $key, OPENSSL_ALGO_SHA256)) {
            throw new RuntimeException('Firebase private key is not valid.');
        }

        return $input.'.'.$b64($signature);
    }

    private function cacheKey(): string
    {
        return 'fcm_token:'.md5((string) ($this->account()['client_email'] ?? ''));
    }

    private function account(): ?array
    {
        if ($this->account !== null) {
            return $this->account ?: null;
        }
        $path = config('services.firebase.credentials');
        $json = $path && is_readable($path) ? json_decode((string) file_get_contents($path), true) : null;
        $ok = is_array($json) && ! empty($json['project_id']) && ! empty($json['client_email']) && ! empty($json['private_key']);
        $this->account = $ok ? $json : [];

        return $this->account ?: null;
    }
}
