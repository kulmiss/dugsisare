<?php

namespace Tests\Feature\Api;

use App\Models\Device;
use App\Models\User;
use App\Services\Google\GoogleKeyProvider;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\Support\FakeGoogle;
use Tests\TestCase;

class GoogleSignInTest extends TestCase
{
    use RefreshDatabase;

    private FakeGoogle $google;

    protected function setUp(): void
    {
        parent::setUp();
        $this->google = new FakeGoogle;
        $this->app->instance(GoogleKeyProvider::class, $this->google);
        config(['services.google.client_ids' => [FakeGoogle::CLIENT_ID]]);
    }

    private function signIn(array $claims = [], string $deviceId = 'dev-1', ?string $token = null)
    {
        return $this->postJson('/api/v1/auth/google', [
            'id_token' => $token ?? $this->google->token($claims),
            'device_id' => $deviceId,
            'device_model' => 'Samsung SM-A155F',
        ]);
    }

    public function test_valid_google_token_creates_user_and_returns_api_token(): void
    {
        $res = $this->signIn()->assertOk()
            ->assertJsonPath('user.email', 'amina@example.com')
            ->assertJsonPath('user.name', 'Amina Hassan');

        $this->assertNotEmpty($res->json('token'));
        $user = User::sole();
        $this->assertSame('1234567890', $user->google_id);
        $this->assertFalse($user->is_admin);
        $this->assertSame('Samsung SM-A155F', Device::sole()->model);
    }

    public function test_same_google_account_signs_in_again_as_the_same_user_with_two_devices(): void
    {
        $this->signIn(deviceId: 'phone-a')->assertOk();
        $this->signIn(deviceId: 'phone-b')->assertOk();

        $this->assertSame(1, User::count());
        $this->assertSame(2, Device::count());
    }

    public function test_signing_in_again_on_the_same_device_replaces_its_old_token(): void
    {
        $first = $this->signIn(deviceId: 'phone-a')->json('token');
        $this->signIn(deviceId: 'phone-a')->assertOk();

        $this->assertSame(1, Device::count());
        $this->app['auth']->forgetGuards();
        $this->withToken($first)->getJson('/api/v1/me')->assertUnauthorized();
    }

    public function test_token_signed_by_unknown_key_is_rejected(): void
    {
        $other = new FakeGoogle('other-kid');
        $this->signIn(token: $other->token())
            ->assertUnauthorized()->assertJsonPath('code', 'invalid_google_token');
        $this->assertSame(0, User::count());
    }

    public function test_wrong_audience_is_rejected(): void
    {
        $this->signIn(['aud' => 'someone-else.apps.googleusercontent.com'])
            ->assertUnauthorized()->assertJsonPath('code', 'invalid_google_token');
    }

    public function test_wrong_issuer_is_rejected(): void
    {
        $this->signIn(['iss' => 'https://evil.example.com'])
            ->assertUnauthorized()->assertJsonPath('code', 'invalid_google_token');
    }

    public function test_expired_token_is_rejected(): void
    {
        $this->signIn(['iat' => time() - 7200, 'exp' => time() - 3600])
            ->assertUnauthorized()->assertJsonPath('code', 'invalid_google_token');
    }

    public function test_unverified_email_is_rejected(): void
    {
        $this->signIn(['email_verified' => false])
            ->assertUnauthorized()->assertJsonPath('code', 'invalid_google_token');
    }

    public function test_garbage_token_is_rejected(): void
    {
        $this->signIn(token: 'not-a-jwt')->assertUnauthorized();
    }

    public function test_missing_fields_fail_validation(): void
    {
        $this->postJson('/api/v1/auth/google', [])->assertUnprocessable();
    }

    public function test_banned_user_cannot_sign_in(): void
    {
        User::factory()->create(['google_id' => '1234567890', 'email' => 'amina@example.com', 'banned_at' => now()]);
        $this->signIn()->assertForbidden()->assertJsonPath('code', 'banned');
    }

    public function test_google_account_cannot_take_over_the_admin_account(): void
    {
        User::factory()->create(['email' => 'amina@example.com', 'is_admin' => true, 'google_id' => null]);
        $this->signIn()->assertForbidden()->assertJsonPath('code', 'admin_account');
    }

    public function test_another_google_account_with_the_same_email_cannot_take_over(): void
    {
        $old = User::factory()->student()->create(['google_id' => '1111', 'email' => 'amina@example.com']);
        $old->createToken('phone');
        $this->signIn(['sub' => '2222'])->assertStatus(409)->assertJsonPath('code', 'account_conflict');
        $this->assertSame('1111', $old->fresh()->google_id);
        $this->assertSame(1, $old->tokens()->count());
    }

    public function test_one_account_can_be_signed_in_on_any_number_of_phones(): void
    {
        foreach (range(1, 8) as $i) {
            $this->signIn(deviceId: "phone-$i")->assertOk();
        }
        $this->assertSame(8, User::sole()->devices()->count());
        $this->assertSame(8, User::sole()->tokens()->count());
    }

    public function test_safe_browser_headers_are_sent(): void
    {
        $this->getJson('/api/v1/config')
            ->assertHeader('X-Content-Type-Options', 'nosniff')
            ->assertHeader('X-Frame-Options', 'SAMEORIGIN')
            ->assertHeader('Referrer-Policy', 'strict-origin-when-cross-origin');
        $this->get('/admin/login')->assertHeader('X-Frame-Options', 'SAMEORIGIN');
    }

    public function test_me_returns_the_signed_in_user(): void
    {
        $token = $this->signIn()->json('token');
        $this->withToken($token)->getJson('/api/v1/me')
            ->assertOk()->assertJsonPath('user.email', 'amina@example.com');
    }

    public function test_banned_user_existing_token_stops_working(): void
    {
        $token = $this->signIn()->json('token');
        User::sole()->update(['banned_at' => now()]);
        $this->withToken($token)->getJson('/api/v1/me')
            ->assertForbidden()->assertJsonPath('code', 'banned');
    }

    public function test_logout_revokes_only_this_device(): void
    {
        $a = $this->signIn(deviceId: 'phone-a')->json('token');
        $b = $this->signIn(deviceId: 'phone-b')->json('token');

        $this->withToken($a)->postJson('/api/v1/auth/logout')->assertNoContent();
        $this->app['auth']->forgetGuards();

        $this->withToken($a)->getJson('/api/v1/me')->assertUnauthorized();
        $this->app['auth']->forgetGuards();
        $this->withToken($b)->getJson('/api/v1/me')->assertOk();
        $this->assertSame(1, Device::count());
    }

    public function test_requests_update_device_last_seen(): void
    {
        $token = $this->signIn()->json('token');
        Device::query()->update(['last_seen_at' => now()->subDays(3)]);
        $this->withToken($token)->getJson('/api/v1/me')->assertOk();
        $this->assertTrue(Device::sole()->last_seen_at->isToday());
    }

    public function test_a_changed_google_address_that_another_account_has_does_not_block_sign_in(): void
    {
        $mine = User::factory()->student()->create(['google_id' => '1234567890', 'email' => 'old@example.com']);
        User::factory()->student()->create(['google_id' => 'other', 'email' => 'amina@example.com']);

        $this->signIn()->assertOk()->assertJsonPath('user.id', $mine->id);
        $this->assertSame('old@example.com', $mine->refresh()->email);
    }

    public function test_two_first_sign_ins_at_the_same_moment_both_work(): void
    {
        $rival = false;
        User::creating(function () use (&$rival) {
            if (! $rival) {
                $rival = true;
                User::factory()->student()->create(['google_id' => '1234567890', 'email' => 'amina@example.com']);
            }
        });
        $this->signIn()->assertOk();
        $this->assertSame(1, User::count());
        $this->assertSame(1, Device::count());
    }

    public function test_client_ids_may_have_spaces_after_the_comma(): void
    {
        $this->assertSame(['a.apps', 'b.apps'], self::clientIds('a.apps, b.apps '));
    }

    private static function clientIds(string $value): array
    {
        $old = $_SERVER['GOOGLE_CLIENT_IDS'] ?? null;
        $_SERVER['GOOGLE_CLIENT_IDS'] = $value;
        try {
            return (require config_path('services.php'))['google']['client_ids'];
        } finally {
            if ($old === null) {
                unset($_SERVER['GOOGLE_CLIENT_IDS']);
            } else {
                $_SERVER['GOOGLE_CLIENT_IDS'] = $old;
            }
        }
    }
}
