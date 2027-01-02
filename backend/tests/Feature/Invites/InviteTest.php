<?php

namespace Tests\Feature\Invites;

use App\Models\Invite;
use App\Models\Payment;
use App\Models\SentNotification;
use App\Models\User;
use App\Services\Premium\PremiumService;
use App\Services\Progress\Badges;
use App\Support\Settings;
use Illuminate\Support\Carbon;
use Laravel\Sanctum\Sanctum;
use Tests\Feature\Push\PushTestCase;

class InviteTest extends PushTestCase
{
    private User $amina;

    protected function setUp(): void
    {
        parent::setUp();
        Carbon::setTestNow('2027-01-02 10:00:00');
        $this->on();
        $this->amina = User::factory()->student()->create(['created_at' => now()->subMonth()]);
    }

    private function on(array $more = []): void
    {
        app(Settings::class)->set(['invite_on' => '1'] + $more);
    }

    private function codeOf(User $user): string
    {
        Sanctum::actingAs($user);

        return basename($this->getJson('/api/v1/invite')->assertOk()->json('link'));
    }

    private function friend(array $attrs = []): User
    {
        return User::factory()->student()->create($attrs);
    }

    private function claim(User $friend, string $code, string $phone = 'b', array $more = [])
    {
        Sanctum::actingAs($friend);

        return $this->postJson('/api/v1/invite/claim', $more + ['code' => $code, 'phone' => hash('sha256', $phone), 'source' => 'play']);
    }

    public function test_off_until_the_admin_switches_it_on(): void
    {
        $this->getJson('/api/v1/config')->assertJsonPath('invite.days', 3)->assertJsonPath('invite.questions', 0)->assertJsonPath('invite.max_days', 30);
        app(Settings::class)->set(['invite_on' => '0']);
        $this->getJson('/api/v1/config')->assertJsonPath('invite', null);
        Sanctum::actingAs($this->amina);
        $this->getJson('/api/v1/invite')->assertForbidden()->assertJsonPath('code', 'feature_off');
        $this->claim($this->friend(), 'abcdefg')->assertForbidden();
        $this->assertSame('0', Settings::DEFAULTS['invite_on']);
    }

    public function test_both_get_their_days_as_soon_as_the_new_student_signs_in(): void
    {
        $this->fakeFirebase();
        $code = $this->codeOf($this->amina);
        $friend = $this->friend();

        $this->claim($friend, $code)->assertOk()->assertExactJson(['status' => 'rewarded', 'friend_days' => 3, 'inviter_days' => 3]);
        // Sent again after a lost answer: the same answer, and no more days.
        $this->claim($friend, $code)->assertJsonPath('status', 'rewarded');

        $this->assertSame('2027-01-05 10:00:00', (string) $friend->refresh()->premium_until);
        $this->assertSame('2027-01-05 10:00:00', (string) $this->amina->refresh()->premium_until);
        $this->assertSame(0, Payment::count());

        Sanctum::actingAs($this->amina);
        $res = $this->getJson('/api/v1/invite')->assertJsonPath('joined', 1)->assertJsonPath('earned_days', 3);
        $this->assertStringNotContainsString($friend->name, $res->getContent());
        $sent = SentNotification::sole(); // also without a phone that gets it
        $this->assertSame($this->amina->id, $sent->user_id);
        $this->assertSame('You got 3 days of Premium free. Premium ends 5 Jan 2027.', $sent->body);
    }

    public function test_the_link_tapped_again_another_day_is_no_new_reward(): void
    {
        $code = $this->codeOf($this->amina);
        $friend = $this->friend();
        $this->claim($friend, $code)->assertJsonPath('status', 'rewarded');
        Carbon::setTestNow(now()->addDays(2));
        $this->claim($friend, $code)->assertJsonPath('status', 'old_student');
        $this->claim($friend, $this->codeOf($friend))->assertJsonPath('status', 'own');
        $this->assertSame('2027-01-05 10:00:00', (string) $friend->refresh()->premium_until);
    }

    public function test_free_days_go_after_premium_that_was_paid(): void
    {
        $payment = Payment::create(['user_id' => $this->amina->id, 'reference_id' => 'X', 'plan' => 'monthly', 'amount' => '1.00', 'phone' => '252612345678', 'status' => Payment::PENDING]);
        app(PremiumService::class)->approve($payment);
        $this->claim($this->friend(), $this->codeOf($this->amina));
        $this->assertSame('2027-02-05 10:00:00', (string) $this->amina->refresh()->premium_until);
    }

    public function test_the_limit_stops_only_the_days_of_the_inviter(): void
    {
        $this->on(['invite_max_days' => '4']);
        $code = $this->codeOf($this->amina);
        $days = [];
        foreach (['b', 'c', 'd'] as $phone) {
            $days[] = $this->claim($this->friend(), $code, $phone)->assertJsonPath('friend_days', 3)->json('inviter_days');
        }
        $this->assertSame([3, 1, 0], $days);

        $this->on(['invite_limit_on' => '0']);
        $this->claim($this->friend(), $code, 'e')->assertJsonPath('inviter_days', 3);
        Sanctum::actingAs($this->amina);
        $this->getJson('/api/v1/invite')->assertJsonPath('max_days', null)->assertJsonPath('joined', 4);
    }

    public function test_only_new_students_count(): void
    {
        $code = $this->codeOf($this->amina);
        $this->claim($this->friend(['created_at' => now()->subDays(2)]), $code)->assertJsonPath('status', 'old_student');
        $this->claim($this->amina, $code)->assertJsonPath('status', 'own');
        $this->claim($this->friend(), 'nothere', 'c')->assertJsonPath('status', 'unknown');
        $this->assertNull($this->amina->refresh()->premium_until);

        // Two new students cannot invite each other.
        $b = $this->friend();
        $c = $this->friend();
        $codeC = $this->codeOf($c);
        $this->claim($c, $this->codeOf($b), 'phone-c')->assertJsonPath('status', 'rewarded');
        $this->claim($b, $codeC, 'phone-b')->assertJsonPath('status', 'old_student');
    }

    public function test_a_phone_counts_once_also_after_the_account_is_deleted(): void
    {
        $code = $this->codeOf($this->amina);
        // A second Google account on the inviter's own phone.
        Sanctum::actingAs($this->amina);
        $this->getJson('/api/v1/invite', ['X-Phone' => hash('sha256', 'mine')])->assertOk();
        $this->claim($this->friend(), $code, 'mine')->assertJsonPath('status', 'same_phone');

        $first = $this->friend(['google_id' => '777']);
        $this->claim($first, $code, 'b')->assertJsonPath('status', 'rewarded');
        $first->delete();
        $this->claim($this->friend(['google_id' => '778']), $code, 'b')->assertJsonPath('status', 'same_phone');
        // The same Google account on another phone.
        $this->claim($this->friend(['google_id' => '777']), $code, 'z')->assertJsonPath('status', 'old_student');
        $this->assertSame(3, (int) Invite::sum('inviter_days'));
    }

    public function test_the_admin_can_ask_for_questions_first(): void
    {
        $this->on(['invite_questions' => '2']);
        $friend = $this->friend();
        $this->claim($friend, $this->codeOf($this->amina))->assertJsonPath('status', 'waiting')->assertJsonPath('friend_days', 0);
        Sanctum::actingAs($friend);
        $this->getJson('/api/v1/invite')->assertJsonPath('answered', 0);
        $ids = $this->quiz(['A', 'B', 'C'])->questions->pluck('id')->all();

        $this->postJson('/api/v1/invite/answers', ['question_ids' => [$ids[0], $ids[0], 999999]])->assertJsonPath('answered', 1);
        $this->assertNull($friend->refresh()->premium_until);
        $this->postJson('/api/v1/invite/answers', ['question_ids' => [$ids[0], $ids[1]]])->assertJsonPath('answered', null);
        $this->assertTrue($friend->refresh()->hasPremium());
        $this->assertTrue($this->amina->refresh()->hasPremium());
    }

    public function test_free_days_earn_no_premium_badges(): void
    {
        $friend = $this->friend();
        $this->claim($friend, $this->codeOf($this->amina));
        $this->assertSame(0, app(Badges::class)->counts($friend->refresh())['premium']);
        app(PremiumService::class)->grant($friend, now()->toImmutable()->addMonth());
        $this->assertSame(1, app(Badges::class)->counts($friend->refresh())['premium']);
    }
}
