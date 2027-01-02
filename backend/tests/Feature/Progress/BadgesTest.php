<?php

namespace Tests\Feature\Progress;

use App\Models\Payment;
use App\Models\QuizAttemptAnswer;
use App\Models\Subject;
use App\Models\User;
use App\Services\Progress\Badges;
use App\Support\Features;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use PHPUnit\Framework\Attributes\DataProvider;

class BadgesTest extends ProgressTestCase
{
    /** One row per quiz, written at once: some badges need thousands of questions. */
    private function rows(User $u, array $rows): void
    {
        foreach (array_chunk(array_map(fn ($r) => $r + [
            'user_id' => $u->id, 'quiz_id' => null, 'subject_id' => null, 'client_id' => (string) Str::uuid(),
            'quiz_title' => 'Exam A', 'mode' => 'practice', 'correct' => 0, 'total' => 1, 'answered' => 1, 'duration_seconds' => 1,
            'completed_at' => $this->at('2026-09-07 12:00')->utc(), // a Monday
        ], $rows), 100) as $chunk) {
            DB::table('quiz_attempts')->insert($chunk);
        }
    }

    private function on(int $day, string $time = '12:00'): CarbonImmutable
    {
        return CarbonImmutable::parse("2024-01-06 $time", 'Africa/Mogadishu')->addDays($day)->utc(); // day 0 is a Saturday
    }

    private function subjects(int $n): array
    {
        return array_map(fn ($i) => Subject::factory()->create(['name' => "Subject $i"])->id, range(1, $n));
    }

    private function paid(User $u, CarbonImmutable $from, CarbonImmutable $to, string $status = Payment::APPROVED): void
    {
        Payment::create(['user_id' => $u->id, 'reference_id' => Str::random(20), 'plan' => 'monthly', 'amount' => 1,
            'status' => $status, 'period_start' => $from, 'period_end' => $to, 'paid_at' => $from]);
    }

    /** Makes exactly $n of what a badge counts. */
    private function make(User $u, string $what, int $n): void
    {
        $exams = fn (int $n, array $with, bool $different = false) => $this->rows($u, $n ? array_map(
            fn ($i) => $with + ['completed_at' => $this->on($i)] + ($different ? ['quiz_title' => "Exam $i"] : []), range(1, $n)) : []);
        $year = CarbonImmutable::now()->subYears(2);
        match ($what) {
            'streak_weeks' => $this->rows($u, array_map(fn ($i) => ['completed_at' => $this->on($i * 7)], range(1, $n))),
            'study_days', 'exams' => $exams($n, []),
            'questions', 'day_questions' => $this->rows($u, [['total' => $n, 'answered' => $n]]),
            'correct' => $this->rows($u, [['total' => $n + 9, 'answered' => $n + 9, 'correct' => $n]]),
            'best_score' => $this->rows($u, [['total' => 100, 'correct' => $n]]),
            'perfect_exams' => $exams($n, ['total' => 20, 'correct' => 20], true),
            'exam_mode' => $exams($n, ['mode' => 'exam']),
            'exam_mode_50' => $exams($n, ['mode' => 'exam', 'total' => 10, 'correct' => 5]),
            'exam_mode_80' => $exams($n, ['mode' => 'exam', 'total' => 10, 'correct' => 8]),
            'subjects' => $this->rows($u, array_map(fn ($id) => ['subject_id' => $id], $this->subjects($n))),
            'subjects_70' => $this->rows($u, array_map(fn ($id) => ['subject_id' => $id, 'total' => 10, 'correct' => 7], $this->subjects($n))),
            'one_subject' => $this->rows($u, [['subject_id' => $this->subjects(1)[0], 'total' => $n, 'answered' => $n]]),
            'topic_sets' => $exams($n, ['mode' => 'topic']),
            'mistake_sets' => $exams($n, ['mode' => 'mistakes']),
            'strong_topics' => $this->topics($u, $n),
            'early' => $n && $this->rows($u, [['completed_at' => $this->on(0, '04:00')]]),
            'evening' => $n && $this->rows($u, [['completed_at' => $this->on(0, '21:59')]]),
            'friday' => $n && $this->rows($u, [['completed_at' => $this->on(6)]]),
            'week_days' => $this->rows($u, array_map(fn ($i) => ['completed_at' => $this->on($i)], range(0, $n - 1))),
            'better_by' => $this->rows($u, [['total' => 100, 'correct' => 40], ['total' => 100, 'correct' => 40 + $n, 'completed_at' => $this->at('2026-09-08 12:00')->utc()]]),
            'came_back' => $this->rows($u, [['completed_at' => $this->on(0)], ['completed_at' => $this->on($n ? 14 : 13)]]),
            'premium' => $n && $this->paid($u, $year, $year->addMonth()),
            'premium_months' => $this->paid($u, $year, $year->addMonthsNoOverflow($n)),
            'premium_payments' => array_map(fn ($i) => $this->paid($u, $year->addMonths($i), $year->addMonths($i + 1)), range(1, $n)),
            'premium_quizzes' => $this->premiumExams($u, $n, []),
            'premium_days' => $this->premiumExams($u, $n, []),
            'premium_questions' => $this->premiumExams($u, 1, ['total' => $n, 'answered' => $n]),
            'premium_exams_80' => $this->premiumExams($u, $n, ['total' => 10, 'correct' => 8]),
        };
    }

    private function premiumExams(User $u, int $n, array $with): void
    {
        $this->paid($u, $this->on(0), $this->on(400));
        $this->rows($u, array_map(fn ($i) => $with + ['quiz_title' => "Exam $i", 'completed_at' => $this->on($i)], range(1, $n)));
    }

    private function topics(User $u, int $n): void
    {
        for ($i = 0; $i < $n; $i++) {
            $a = $this->attempt($u, $this->at('2026-09-07 12:00'), 16, 20);
            $a->update(['mode' => 'topic']);
            QuizAttemptAnswer::insert(array_map(fn ($q) => ['quiz_attempt_id' => $a->id, 'topic' => "Topic $i", 'is_correct' => $q < 16], range(0, 19)));
        }
    }

    private function earned(User $u): array
    {
        app(Badges::class)->award($u->fresh());

        return DB::table('user_badges')->where('user_id', $u->id)->pluck('badge')->all();
    }

    public static function badges(): array
    {
        $all = Badges::all();

        return array_combine(array_keys($all), array_map(fn ($k, $b) => [$k, ...$b], array_keys($all), $all));
    }

    #[DataProvider('badges')]
    public function test_each_badge_is_earned_at_its_number_and_not_before(string $key, string $what, int $needed): void
    {
        $this->travelTo($this->at('2026-12-16 12:00'));
        $almost = User::factory()->student()->create();
        $there = User::factory()->student()->create();
        $this->make($almost, $what, $needed - 1);
        $this->make($there, $what, $needed);

        $this->assertNotContains($key, $this->earned($almost));
        $this->assertContains($key, $this->earned($there));
    }

    public function test_there_are_100_badges_and_10_are_premium(): void
    {
        $this->assertCount(100, Badges::all());
        $this->assertCount(10, Badges::GROUPS['premium']);
        foreach (array_diff_key(Badges::GROUPS, ['premium' => 1]) as $list) {
            $this->assertCount(9, $list);
        }
        $this->assertLessThanOrEqual(40, max(array_map('strlen', array_keys(Badges::all()))));
    }

    public function test_mixed_exams_count_as_exam_mode_once_a_day_for_each_subject(): void
    {
        $this->travelTo($this->at('2026-12-16 12:00'));
        $u = User::factory()->student()->create();
        [$a, $b] = $this->subjects(2);
        $mixed = ['mode' => 'mixed', 'quiz_title' => 'Mixed exam', 'total' => 20, 'answered' => 20];
        $this->rows($u, [
            $mixed + ['subject_id' => $a, 'correct' => 4, 'completed_at' => $this->on(1)],
            $mixed + ['subject_id' => $a, 'correct' => 16, 'completed_at' => $this->on(1, '15:00')],
            $mixed + ['subject_id' => $b, 'correct' => 10, 'completed_at' => $this->on(1)],
        ]);
        $n = app(Badges::class)->counts($u);
        $this->assertSame([2, 2, 2, 1, 80], [$n['exams'], $n['exam_mode'], $n['exam_mode_50'], $n['exam_mode_80'], $n['best_score']]);
        // Other questions each time: a higher score is no "better than before".
        $this->assertSame([0, 0, 0], [$n['better_by'], $n['topic_sets'], $n['mistake_sets']]);
    }

    public function test_a_new_student_has_no_badge(): void
    {
        $this->assertSame([], $this->earned(User::factory()->student()->create()));
    }

    public function test_the_same_exam_counts_once_a_day(): void
    {
        $u = User::factory()->student()->create();
        $this->rows($u, array_fill(0, 5, ['mode' => 'exam']));
        $counts = app(Badges::class)->counts($u);
        $this->assertSame(1, $counts['exams']);
        $this->assertSame(1, $counts['exam_mode']);
        $this->assertSame(5, $counts['questions']);
    }

    public function test_a_quiz_without_one_answer_counts_for_nothing(): void
    {
        $u = User::factory()->student()->create();
        $this->rows($u, [['total' => 50, 'answered' => 0, 'mode' => 'exam']]);
        $this->assertSame([], $this->earned($u));
    }

    public function test_a_short_exam_gives_no_best_score(): void
    {
        $u = User::factory()->student()->create();
        $this->rows($u, [['total' => 19, 'correct' => 19]]);
        $this->assertSame(0, app(Badges::class)->counts($u)['best_score']);
    }

    public function test_one_subject_in_two_grades_is_one_subject(): void
    {
        $u = User::factory()->student()->create();
        $ids = [Subject::factory()->create(['name' => 'Physics'])->id, Subject::factory()->create(['name' => 'physics '])->id];
        $this->rows($u, array_map(fn ($id) => ['subject_id' => $id], $ids));
        $this->assertSame(1, app(Badges::class)->counts($u)['subjects']);
    }

    public function test_early_and_evening_use_somalia_time_and_end_on_the_hour(): void
    {
        $u = User::factory()->student()->create();
        $this->rows($u, array_map(fn ($t) => ['completed_at' => $this->on(0, $t)], ['03:59', '07:00', '18:59', '22:00']));
        $counts = app(Badges::class)->counts($u);
        $this->assertSame([0, 0], [$counts['early'], $counts['evening']]);
    }

    public function test_overlapping_premium_is_counted_once_and_only_as_it_passes(): void
    {
        $this->travelTo($this->at('2026-12-16 12:00'));
        $u = User::factory()->student()->create();
        $start = CarbonImmutable::now()->subDays(40);
        $this->paid($u, $start, $start->addYear());
        $this->paid($u, $start, $start->addYear(), Payment::MANUAL);
        $this->paid($u, $start, $start->addYear(), Payment::FAILED);
        $counts = app(Badges::class)->counts($u);
        $this->assertSame(1, $counts['premium_months']);
        $this->assertSame(1, $counts['premium_payments']); // a gift and a failed payment are not payments
    }

    public function test_quizzes_outside_premium_are_not_premium_quizzes(): void
    {
        $u = User::factory()->student()->create();
        $this->paid($u, $this->on(10), $this->on(20));
        $this->rows($u, array_map(fn ($d) => ['completed_at' => $this->on($d)], [9, 15, 21]));
        $this->assertSame(1, app(Badges::class)->counts($u)['premium_quizzes']);
    }

    public function test_a_badge_stays_when_its_quizzes_are_gone(): void
    {
        $u = User::factory()->student()->create();
        $this->rows($u, [['total' => 50, 'answered' => 50]]);
        $this->assertContains('questions_50', $this->earned($u));
        $u->quizAttempts()->delete();
        $this->assertContains('questions_50', $this->earned($u));
        Sanctum::actingAs($u->fresh());
        $badge = collect($this->getJson('/api/v1/badges')->json('badges'))->firstWhere('key', 'questions_50');
        $this->assertSame(50, $badge['progress']);
        $this->assertNotNull($badge['earned_at']);
    }

    public function test_the_list_shows_all_badges_with_progress(): void
    {
        $u = User::factory()->student()->create();
        $this->rows($u, [['total' => 60, 'answered' => 60]]);
        Sanctum::actingAs($u);
        $r = $this->getJson('/api/v1/badges')->assertOk()->assertJsonPath('total', 100)->assertJsonCount(100, 'badges');
        $by = collect($r->json('badges'))->keyBy('key');
        $this->assertSame(['group' => 'questions', 'counts' => 'questions', 'target' => 250, 'progress' => 60, 'earned_at' => null],
            array_diff_key($by['questions_250'], ['key' => 1]));
        $this->assertSame($by->whereNotNull('earned_at')->count(), $r->json('earned'));
    }

    public function test_a_quiz_returns_only_the_badges_it_earned(): void
    {
        $u = User::factory()->student()->create();
        $this->rows($u, [['total' => 60, 'answered' => 60]]); // from before the badges
        Sanctum::actingAs($u);
        $quiz = $this->quiz(array_fill(0, 40, 'Algebra'));
        $body = ['client_id' => (string) Str::uuid(), 'quiz_id' => $quiz->id, 'mode' => 'practice',
            'answers' => $quiz->questions->map(fn ($q) => ['question_id' => $q->id, 'chosen' => 1])->all()];

        $new = $this->postJson('/api/v1/attempts', $body)->assertCreated()->json('new_badges');
        $this->assertContains('questions_100', $new);
        $this->assertContains('score_100', $new);
        $this->assertNotContains('questions_50', $new);
        // The answer was lost on the way and the phone sends it again.
        $this->assertSame($new, $this->postJson('/api/v1/attempts', $body)->assertOk()->json('new_badges'));
        // The same day again: nothing new.
        $this->assertSame([], $this->postJson('/api/v1/attempts', ['client_id' => (string) Str::uuid()] + $body)->json('new_badges'));
    }

    public function test_skipped_questions_are_saved_as_not_answered(): void
    {
        $u = User::factory()->student()->create();
        Sanctum::actingAs($u);
        $quiz = $this->quiz(['A', 'A', 'A']);
        $this->postJson('/api/v1/attempts', ['client_id' => (string) Str::uuid(), 'quiz_id' => $quiz->id, 'mode' => 'exam',
            'answers' => $quiz->questions->map(fn ($q, $i) => ['question_id' => $q->id, 'chosen' => $i === 0 ? 0 : null])->all()])->assertCreated();
        $this->assertSame(1, $u->quizAttempts()->first()->answered);
    }

    public function test_profile_gets_the_number_and_the_newest_badges(): void
    {
        $u = User::factory()->student()->create();
        $this->rows($u, [['total' => 60, 'answered' => 60]]);
        Sanctum::actingAs($u);
        $r = $this->getJson('/api/v1/progress')->assertOk()->assertJsonPath('badges.total', 100);
        $this->assertSame(DB::table('user_badges')->where('user_id', $u->id)->count(), $r->json('badges.earned'));
        $this->assertLessThanOrEqual(4, count($r->json('badges.latest')));
        // App versions from before still get their three.
        $this->assertCount(3, $r->json('streak.badges'));
    }

    public function test_the_names_are_the_same_as_in_the_app(): void
    {
        $words = json_decode(file_get_contents(base_path('../app/lib/l10n/app_en.arb')), true)['badgeName'];
        preg_match_all('/(\w+)\{([^{}]+)\}/', Str::after($words, 'select,'), $m);
        $this->assertSame(array_combine($m[1], $m[2]), Badges::NAMES);
        $this->assertSame(array_keys(Badges::all()), array_keys(Badges::NAMES));
    }

    public function test_one_new_badge_is_in_the_notifications_by_name(): void
    {
        $u = User::factory()->student()->create();
        $this->paid($u, now()->toImmutable(), now()->addMonth()->toImmutable());
        $this->assertSame(['premium_start'], $this->earned($u));
        $this->earned($u); // again: no second notification
        Sanctum::actingAs($u);
        $this->getJson('/api/v1/notifications/history')->assertOk()->assertJsonCount(1, 'notifications')
            ->assertJsonPath('notifications.0.title', 'New badge: Premium Student')
            ->assertJsonPath('notifications.0.body', 'You have 1 of 100 badges now.')
            ->assertJsonPath('notifications.0.data.type', 'badge');
    }

    public function test_many_badges_at_once_are_one_notification(): void
    {
        $u = User::factory()->student()->create();
        $this->rows($u, [['total' => 100, 'answered' => 100, 'correct' => 0]]);
        $n = count($this->earned($u));
        $row = $u->sentNotifications()->sole();
        $this->assertSame("You earned $n new badges", $row->title);
        $this->assertStringEndsWith('and '.($n - 3).' more.', $row->body);
    }

    public function test_switched_off_there_are_no_badges(): void
    {
        app(Features::class)->set(['streaks' => false]);
        Sanctum::actingAs(User::factory()->student()->create());
        $this->getJson('/api/v1/badges')->assertStatus(403);
        $this->getJson('/api/v1/progress')->assertOk()->assertJsonPath('badges', null);
        $quiz = $this->quiz();
        $this->postJson('/api/v1/attempts', ['client_id' => (string) Str::uuid(), 'quiz_id' => $quiz->id, 'mode' => 'practice',
            'answers' => [['question_id' => $quiz->questions[0]->id, 'chosen' => 1]]])->assertCreated()->assertJsonPath('new_badges', []);
        $this->assertDatabaseCount('user_badges', 0);
        $this->assertDatabaseCount('sent_notifications', 0);
    }

    public function test_deleting_the_account_removes_the_badges(): void
    {
        $u = User::factory()->student()->create();
        $this->rows($u, [[]]);
        $this->earned($u);
        Sanctum::actingAs($u);
        $this->deleteJson('/api/v1/account')->assertNoContent();
        $this->assertDatabaseCount('user_badges', 0);
    }
}
