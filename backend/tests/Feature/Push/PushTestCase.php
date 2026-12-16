<?php

namespace Tests\Feature\Push;

use App\Models\Device;
use App\Models\User;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Tests\Feature\Progress\ProgressTestCase;

/** Fake Firebase: a real RSA service-account file, and Http::fake for Google. */
abstract class PushTestCase extends ProgressTestCase
{
    private ?string $credentials = null;

    protected function fakeFirebase(array $fcmResponses = []): void
    {
        $key = openssl_pkey_new(['private_key_bits' => 2048, 'private_key_type' => OPENSSL_KEYTYPE_RSA]);
        openssl_pkey_export($key, $pem);
        $this->credentials = tempnam(sys_get_temp_dir(), 'fb');
        file_put_contents($this->credentials, json_encode([
            'type' => 'service_account', 'project_id' => 'dugsi-test',
            'client_email' => 'push@dugsi-test.iam.gserviceaccount.com',
            'private_key' => $pem, 'token_uri' => 'https://oauth2.googleapis.com/token',
        ]));
        config(['services.firebase.credentials' => $this->credentials]);

        Http::fake(array_merge([
            'oauth2.googleapis.com/*' => Http::response(['access_token' => 'ya29.test', 'expires_in' => 3600]),
            'fcm.googleapis.com/*' => Http::response(['name' => 'projects/dugsi-test/messages/1']),
        ], $fcmResponses));
    }

    protected function tearDown(): void
    {
        if ($this->credentials) {
            @unlink($this->credentials);
        }
        parent::tearDown();
    }

    /** @return list<array> FCM messages sent */
    protected function sentMessages(): array
    {
        return collect(Http::recorded())
            ->filter(fn ($pair) => str_contains($pair[0]->url(), 'fcm.googleapis.com'))
            ->map(fn ($pair) => $pair[0]->data()['message'])
            ->values()->all();
    }

    protected function studentWithPhone(array $attrs = [], string $token = 'tok'): User
    {
        $u = User::factory()->student()->create($attrs);
        Device::create(['user_id' => $u->id, 'device_uuid' => Str::uuid(), 'push_token' => $token]);

        return $u;
    }

    protected function assertAuthorizedFcmCall(): void
    {
        Http::assertSent(fn (Request $r) => str_contains($r->url(), 'fcm.googleapis.com/v1/projects/dugsi-test/messages:send')
            && $r->hasHeader('Authorization', 'Bearer ya29.test'));
    }
}
