<?php

namespace Tests\Feature\Api;

use App\Services\Google\HttpGoogleKeyProvider;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class GoogleKeysTest extends TestCase
{
    public function test_keys_are_fetched_from_google_and_cached(): void
    {
        Cache::flush();
        Http::fake(['www.googleapis.com/oauth2/v3/certs' => Http::response(['keys' => [['kid' => 'a']]], 200, ['Cache-Control' => 'public, max-age=20000'])]);
        $p = new HttpGoogleKeyProvider;

        $this->assertSame('a', $p->keys()['keys'][0]['kid']);
        $this->assertSame('a', $p->keys()['keys'][0]['kid']);
        Http::assertSentCount(1);
    }
}
