<?php

namespace Tests\Feature\Api;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class RegionTest extends TestCase
{
    use RefreshDatabase;

    public function test_a_student_saves_their_region(): void
    {
        $this->putJson('/api/v1/me/region', ['region' => 'mudug'])->assertUnauthorized();

        Sanctum::actingAs($user = User::factory()->student()->create());
        $this->getJson('/api/v1/me')->assertJsonPath('user.region', null);
        $this->putJson('/api/v1/me/region', ['region' => 'mudug'])->assertOk()->assertJsonPath('user.region', 'mudug');
        $this->getJson('/api/v1/me')->assertJsonPath('user.region', 'mudug');
        foreach (['Mudug', 'nairobi', '', null, ['mudug']] as $bad) {
            $this->putJson('/api/v1/me/region', ['region' => $bad])->assertStatus(422);
        }
        $this->assertSame('mudug', $user->fresh()->region);
    }
}
