<?php

namespace Tests\Feature\Progress;

use App\Models\User;
use App\Services\Progress\ProgressService;

class StreakTest extends ProgressTestCase
{
    private function streak(User $u): array
    {
        return app(ProgressService::class)->streak($u);
    }

    public function test_weeks_start_on_saturday(): void
    {
        $u = User::factory()->student()->create();
        // Friday 11 Dec and Saturday 12 Dec 2026 are in different weeks.
        $this->attempt($u, $this->at('2026-12-11 21:00'));
        $this->attempt($u, $this->at('2026-12-12 08:00'));
        $this->travelTo($this->at('2026-12-16 12:00'));

        $s = $this->streak($u);
        $this->assertSame(2, $s['current']);
        $this->assertTrue($s['active_this_week']);
    }

    public function test_late_friday_night_utc_is_still_saturday_in_somalia(): void
    {
        $u = User::factory()->student()->create();
        $this->attempt($u, $this->at('2026-12-12 01:00')); // Friday 22:00 UTC
        $this->assertSame('2026-12-12', ProgressService::weekStart($this->at('2026-12-12 01:00'))->toDateString());
        $this->travelTo($this->at('2026-12-13 12:00'));
        $this->assertSame(1, $this->streak($u)['current']);
    }

    public function test_streak_stays_alive_until_the_current_week_ends(): void
    {
        $u = User::factory()->student()->create();
        $this->attempt($u, $this->at('2026-12-01 10:00')); // week of 28 Nov
        $this->attempt($u, $this->at('2026-12-08 10:00')); // week of 5 Dec
        $this->travelTo($this->at('2026-12-18 20:00')); // Friday, no quiz yet this week

        $s = $this->streak($u);
        $this->assertSame(2, $s['current']);
        $this->assertFalse($s['active_this_week']);
    }

    public function test_a_missed_week_resets_the_streak_to_zero(): void
    {
        $u = User::factory()->student()->create();
        $this->attempt($u, $this->at('2026-11-24 10:00'));
        $this->attempt($u, $this->at('2026-12-01 10:00'));
        $this->travelTo($this->at('2026-12-13 10:00')); // the week of 5 Dec had no quiz

        $s = $this->streak($u);
        $this->assertSame(0, $s['current']);
        $this->assertSame(2, $s['best']);
    }

    public function test_badges_at_4_8_and_12_weeks_stay_earned(): void
    {
        $u = User::factory()->student()->create();
        $start = $this->at('2026-08-01 10:00'); // a Saturday
        for ($w = 0; $w < 8; $w++) {
            $this->attempt($u, $start->addWeeks($w));
        }
        $this->travelTo($this->at('2026-12-16 10:00')); // long gap since

        $s = $this->streak($u);
        $this->assertSame(0, $s['current']);
        $this->assertSame(8, $s['best']);
        $this->assertSame([
            ['weeks' => 4, 'earned' => true],
            ['weeks' => 8, 'earned' => true],
            ['weeks' => 12, 'earned' => false],
        ], $s['badges']);
    }

    public function test_no_quizzes_means_no_streak(): void
    {
        $s = $this->streak(User::factory()->student()->create());
        $this->assertSame(0, $s['current']);
        $this->assertSame(0, $s['best']);
        $this->assertFalse($s['active_this_week']);
    }
}
