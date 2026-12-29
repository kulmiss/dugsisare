<?php

namespace Tests\Feature\Push;

use App\Filament\Pages\SendNotification;
use App\Filament\Resources\Users\Pages\EditUser;
use App\Models\Device;
use App\Models\Grade;
use App\Models\GroupMessage;
use App\Models\User;
use Illuminate\Support\Facades\Http;
use Livewire\Livewire;

/** Admin messages to one student, or to a grade, a region or Premium students. */
class ChosenStudentsTest extends PushTestCase
{
    private const MESSAGE = ['title' => 'Exam week', 'body' => 'Good luck!'];

    protected function setUp(): void
    {
        parent::setUp();
        $this->actingAs(User::factory()->create(['is_admin' => true]));
    }

    private function sendToGroup(array $group)
    {
        return Livewire::test(SendNotification::class)->fillForm(self::MESSAGE + $group)
            ->call('review')->callMountedAction();
    }

    /** @return list<string> */
    private function tokens(): array
    {
        return collect($this->sentMessages())->pluck('token')->sort()->values()->all();
    }

    public function test_one_student_gets_it_on_every_phone_and_nobody_else(): void
    {
        $this->fakeFirebase();
        $u = $this->studentWithPhone(token: 'a1');
        Device::create(['user_id' => $u->id, 'device_uuid' => 'second', 'push_token' => 'a2']);
        $this->studentWithPhone(token: 'b');

        Livewire::test(EditUser::class, ['record' => $u->id])->callAction('notify', ['title' => '', 'body' => ''])->assertHasActionErrors(['title', 'body']);
        $this->assertSame([], $this->tokens());

        Livewire::test(EditUser::class, ['record' => $u->id])->callAction('notify', self::MESSAGE)->assertNotified("Sent to {$u->name}");
        $this->assertSame(['a1', 'a2'], $this->tokens());
        $this->assertSame(self::MESSAGE, $this->sentMessages()[0]['notification']);
        $this->assertSame('announcements', $this->sentMessages()[0]['data']['type']);
    }

    public function test_a_student_without_a_phone_cannot_be_sent_to(): void
    {
        $this->fakeFirebase();
        $u = User::factory()->student()->create();
        Livewire::test(EditUser::class, ['record' => $u->id])->assertActionDisabled('notify');
    }

    public function test_a_removed_app_is_reported_as_not_sent(): void
    {
        $this->fakeFirebase(['fcm.googleapis.com/*' => Http::response(['error' => ['status' => 'NOT_FOUND']], 404)]);
        $u = $this->studentWithPhone();
        Livewire::test(EditUser::class, ['record' => $u->id])->callAction('notify', self::MESSAGE)->assertNotified('Could not send');
        $this->assertSame([], $u->pushTokens());
    }

    public function test_groups_by_grade_region_and_premium(): void
    {
        $this->fakeFirebase();
        [$g1, $g2] = Grade::factory()->count(2)->create()->all();
        $this->studentWithPhone(['grade_id' => $g1->id, 'region' => 'bay', 'premium_until' => now()->addMonth()], 'g1-bay-premium');
        $this->studentWithPhone(['grade_id' => $g1->id, 'region' => 'bari', 'premium_until' => now()->subDay()], 'g1-bari-ended');
        $this->studentWithPhone(['grade_id' => $g2->id, 'region' => 'bay'], 'g2-bay-free');
        $this->studentWithPhone(['grade_id' => $g1->id, 'region' => 'bay', 'banned_at' => now()], 'banned');
        $this->studentWithPhone(['grade_id' => null], 'nothing-picked');

        $cases = [
            [['grade_ids' => [$g1->id]], ['g1-bari-ended', 'g1-bay-premium']],
            [['regions' => ['bay']], ['g1-bay-premium', 'g2-bay-free']],
            [['regions' => ['bay', 'bari']], ['g1-bari-ended', 'g1-bay-premium', 'g2-bay-free']],
            [['premium' => '1'], ['g1-bay-premium']],
            [['premium' => '0'], ['g1-bari-ended', 'g2-bay-free', 'nothing-picked']],
            [['grade_ids' => [$g1->id], 'regions' => ['bay'], 'premium' => '1'], ['g1-bay-premium']],
        ];
        foreach ($cases as [$group, $expected]) {
            $before = count($this->sentMessages());
            $n = count($expected);
            $this->sendToGroup($group)->assertNotified('Sending to '.$n.($n === 1 ? ' student' : ' students'));
            $this->artisan('dugsi:send-group-messages')->assertSuccessful();
            $this->artisan('dugsi:send-group-messages')->assertSuccessful(); // never twice
            $new = collect($this->sentMessages())->slice($before)->pluck('token')->sort()->values()->all();
            $this->assertSame($expected, $new);
        }

        $m = GroupMessage::latest('id')->first();
        $this->assertSame("{$g1->name}, Bay, Premium", $m->audience);
        $this->get('/admin/send-notification')->assertOk()->assertSee('reached 1 of 1 student');
    }

    public function test_the_admin_sees_who_gets_it_before_it_is_sent(): void
    {
        $this->fakeFirebase();
        $this->studentWithPhone(['region' => 'bay']);
        Livewire::test(SendNotification::class)->fillForm(self::MESSAGE + ['regions' => ['bay']])->call('review')
            ->assertActionMounted('send')->assertSee('Goes to Bay: 1 student with');
        $this->assertSame(0, GroupMessage::count());
        $this->assertSame([], $this->sentMessages());
    }

    public function test_an_empty_group_sends_nothing(): void
    {
        $this->fakeFirebase();
        $this->studentWithPhone(['region' => 'bay']);
        $this->sendToGroup(['regions' => ['sool']])->assertNotified('No student in this group can get notifications');
        $this->assertSame(0, GroupMessage::count());
        $this->assertSame([], $this->sentMessages());
    }

    public function test_a_run_that_stops_goes_on_with_the_next_student(): void
    {
        $this->fakeFirebase();
        $first = $this->studentWithPhone(['region' => 'bay'], 'first');
        $this->studentWithPhone(['region' => 'bay'], 'second');
        $this->sendToGroup(['regions' => ['bay']]);

        $this->artisan('dugsi:send-group-messages', ['--seconds' => 0]);
        $this->assertSame([], $this->tokens());
        $this->assertNull(GroupMessage::first()->finished_at);

        GroupMessage::first()->update(['last_user_id' => $first->id, 'reached' => 1]);
        $this->artisan('dugsi:send-group-messages');
        $this->assertSame(['second'], $this->tokens());
        $this->assertSame(2, GroupMessage::first()->reached);
        $this->assertNotNull(GroupMessage::first()->finished_at);
    }
}
