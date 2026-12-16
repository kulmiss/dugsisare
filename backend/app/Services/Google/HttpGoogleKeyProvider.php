<?php

namespace App\Services\Google;

use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;

/** Fetches Google's public keys and caches them as long as Google allows. */
class HttpGoogleKeyProvider implements GoogleKeyProvider
{
    public const URL = 'https://www.googleapis.com/oauth2/v3/certs';

    public function keys(): array
    {
        $cached = Cache::get('google_jwks');
        if (is_array($cached)) {
            return $cached;
        }

        $res = Http::timeout(10)->retry(2, 200)->get(self::URL)->throw();
        $ttl = 3600;
        if (preg_match('/max-age=(\d+)/', (string) $res->header('Cache-Control'), $m)) {
            $ttl = max(60, (int) $m[1]);
        }
        $keys = $res->json();
        Cache::put('google_jwks', $keys, $ttl);

        return $keys;
    }
}
