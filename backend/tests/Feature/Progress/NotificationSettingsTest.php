<?php

namespace Tests\Feature\Progress;

use App\Models\Device;
use App\Models\User;
use Carbon\CarbonImmutable;
use Laravel\Sanctum\Sanctum;

class NotificationSettingsTest extends ProgressTestCase
{
    public function test_everything_is_on_by_default_with_a_7_pm_reminder(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $this->getJson('/api/v1/notifications')->assertOk()->assertExactJson([
            'new_content' => true, 'new_quizzes' => true, 'daily_reminder' => true, 'streak' => true, 'reminder_time' => '19:00',
        ]);
    }

    public function test_each_type_can_be_turned_off_and_time_changed(): void
    {
        $this->travelTo(CarbonImmutable::parse('2026-12-16 05:00', 'Africa/Mogadishu')); // 06:30 is still ahead today
        $u = User::factory()->student()->create(['reminded_on' => now()->toDateString()]);
        Sanctum::actingAs($u);
        $this->putJson('/api/v1/notifications', ['streak' => false, 'new_quizzes' => false, 'reminder_time' => '06:30'])->assertOk()
            ->assertJsonPath('streak', false)
            ->assertJsonPath('new_quizzes', false)
            ->assertJsonPath('new_content', true)
            ->assertJsonPath('reminder_time', '06:30');
        $this->assertNull($u->fresh()->reminded_on);
    }

    public function test_bad_time_is_refused(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $this->putJson('/api/v1/notifications', ['reminder_time' => '25:00'])->assertStatus(422);
        $this->putJson('/api/v1/notifications', ['reminder_time' => '7pm'])->assertStatus(422);
    }

    public function test_push_token_is_saved_on_this_phone_only(): void
    {
        $u = User::factory()->student()->create();
        $a = $u->createToken('device:a');
        $b = $u->createToken('device:b');
        Device::create(['user_id' => $u->id, 'device_uuid' => 'a', 'token_id' => $a->accessToken->id]);
        Device::create(['user_id' => $u->id, 'device_uuid' => 'b', 'token_id' => $b->accessToken->id]);

        $this->withToken($a->plainTextToken)->putJson('/api/v1/push-token', ['token' => 'fcm-a'])->assertNoContent();
        $this->assertSame('fcm-a', Device::where('device_uuid', 'a')->value('push_token'));
        $this->assertNull(Device::where('device_uuid', 'b')->value('push_token'));

        $this->withToken($a->plainTextToken)->putJson('/api/v1/push-token', ['token' => null])->assertNoContent();
        $this->assertNull(Device::where('device_uuid', 'a')->value('push_token'));
    }

    public function test_a_push_token_moves_with_the_phone_to_a_new_account(): void
    {
        $old = User::factory()->student()->create();
        $t1 = $old->createToken('x');
        Device::create(['user_id' => $old->id, 'device_uuid' => 'p', 'token_id' => $t1->accessToken->id, 'push_token' => 'same-phone']);
        $new = User::factory()->student()->create();
        $t2 = $new->createToken('y');
        Device::create(['user_id' => $new->id, 'device_uuid' => 'p', 'token_id' => $t2->accessToken->id]);

        $this->withToken($t2->plainTextToken)->putJson('/api/v1/push-token', ['token' => 'same-phone'])->assertNoContent();
        $this->assertSame([], $old->pushTokens());
        $this->assertSame(['same-phone'], $new->pushTokens());
    }

    public function test_push_token_is_never_in_api_output(): void
    {
        $this->assertContains('push_token', (new Device)->getHidden());
    }
}
