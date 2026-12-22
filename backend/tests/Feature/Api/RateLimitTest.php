<?php

namespace Tests\Feature\Api;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class RateLimitTest extends TestCase
{
    use RefreshDatabase;

    public function test_each_limit_has_its_own_counter(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());

        // Ordinary use: more than the payment limit of 6 in one minute.
        for ($i = 0; $i < 8; $i++) {
            $this->getJson('/api/v1/notifications')->assertOk();
        }

        // Starting a payment is still allowed (422 = the form was checked, not 429).
        $this->postJson('/api/v1/payments', [])->assertStatus(422);
    }

    public function test_a_limit_still_stops_too_many_requests(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        for ($i = 0; $i < 6; $i++) {
            $this->postJson('/api/v1/payments', [])->assertStatus(422);
        }
        $this->postJson('/api/v1/payments', [])->assertStatus(429);
    }

    public function test_a_whole_class_behind_one_address_can_sign_in(): void
    {
        // School Wi-Fi and mobile networks put many phones behind one internet address.
        // 401 = the Google token was checked, 429 = refused without looking.
        for ($i = 0; $i < 60; $i++) {
            $this->postJson('/api/v1/auth/google', ['id_token' => 'x', 'device_id' => "phone-$i"])->assertStatus(401);
        }
    }
}
