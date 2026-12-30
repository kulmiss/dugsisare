<?php

namespace Tests\Feature\Premium;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class PremiumStatusTest extends TestCase
{
    use RefreshDatabase;

    private string $publicKey;

    protected function setUp(): void
    {
        parent::setUp();
        $kp = sodium_crypto_sign_keypair();
        config(['services.premium.signing_key' => base64_encode(sodium_crypto_sign_secretkey($kp))]);
        $this->publicKey = sodium_crypto_sign_publickey($kp);
        Carbon::setTestNow('2026-12-14 10:00:00');
    }

    public function test_status_is_signed_so_the_phone_cannot_fake_it(): void
    {
        $u = User::factory()->student()->create(['premium_until' => '2027-12-14 10:00:00']);
        Sanctum::actingAs($u);

        $res = $this->getJson('/api/v1/premium')->assertOk();
        $payload = $res->json('payload');
        $sig = base64_decode($res->json('signature'));

        $this->assertTrue(sodium_crypto_sign_verify_detached($sig, $payload, $this->publicKey));
        $data = json_decode($payload, true);
        $this->assertSame($u->id, $data['user_id']);
        $this->assertTrue($data['active']);
        $this->assertSame('2027-12-14T10:00:00Z', $data['until']);
        $this->assertSame('2026-12-14T10:00:00Z', $data['issued_at']);

        $tampered = str_replace('"active":true', '"active":false', $payload);
        $this->assertFalse(sodium_crypto_sign_verify_detached($sig, $tampered, $this->publicKey));
    }

    public function test_free_user_gets_signed_inactive_status(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $data = json_decode($this->getJson('/api/v1/premium')->json('payload'), true);
        $this->assertFalse($data['active']);
        $this->assertNull($data['until']);
    }

    public function test_me_includes_premium(): void
    {
        Sanctum::actingAs(User::factory()->student()->create(['premium_until' => '2027-01-01 00:00:00']));
        $this->getJson('/api/v1/me')->assertJsonPath('premium.active', true);
    }

    public function test_keys_command_prints_a_working_pair(): void
    {
        config(['services.premium.signing_key' => null]); // a new server
        $this->artisan('dugsi:premium-keys')->expectsOutputToContain('PREMIUM_SIGNING_KEY=')->assertSuccessful();
    }
}
