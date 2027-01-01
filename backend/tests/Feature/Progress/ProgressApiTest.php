<?php

namespace Tests\Feature\Progress;

use App\Models\Grade;
use App\Models\Quiz;
use App\Models\User;
use App\Services\Progress\ProgressService;
use App\Support\Features;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;

class ProgressApiTest extends ProgressTestCase
{
    /** Answers a quiz through the API: $right of its questions correct, the rest wrong. */
    private function answer(Quiz $quiz, int $right): void
    {
        $this->postJson('/api/v1/attempts', [
            'client_id' => (string) Str::uuid(), 'quiz_id' => $quiz->id, 'mode' => 'exam',
            'answers' => $quiz->questions->values()->map(fn ($q, $i) => ['question_id' => $q->id, 'chosen' => $i < $right ? 1 : 0])->all(),
        ])->assertCreated();
    }

    public function test_scores_over_time_and_average(): void
    {
        $this->travelTo($this->at('2026-12-16 10:00'));
        Sanctum::actingAs(User::factory()->student()->create());
        $quiz = $this->quiz(['A', 'A', 'A', 'A']);
        $this->answer($quiz, 1);
        $this->travel(1)->hours();
        $this->answer($quiz, 3);

        $this->getJson('/api/v1/progress')->assertOk()
            ->assertJsonPath('quizzes_done', 2)
            ->assertJsonPath('average_percent', 50)
            ->assertJsonPath('history.0.percent', 25)
            ->assertJsonPath('history.1.percent', 75)
            ->assertJsonPath('history.1.quiz_title', $quiz->title)
            ->assertJsonPath('streak.current', 1)
            ->assertJsonPath('subjects.0.id', $quiz->subject_id)
            ->assertJsonPath('subjects.0.average_percent', 50);
    }

    public function test_topic_is_weak_below_50_percent_after_5_answers(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        // 6 Algebra questions, 2 right (33%): weak. 4 Geometry, 0 right: too few answers to judge.
        $quiz = $this->quiz(['Algebra', 'Algebra', 'Algebra', 'Algebra', 'Algebra', 'Algebra', 'Geometry', 'Geometry', 'Geometry', 'Geometry']);
        $this->answer($quiz, 2);

        $topics = collect($this->getJson('/api/v1/progress')->json('subjects.0.topics'))->keyBy('topic');
        $this->assertTrue($topics['Algebra']['weak']);
        $this->assertSame(33, $topics['Algebra']['percent']);
        $this->assertSame(6, $topics['Algebra']['answered']);
        $this->assertFalse($topics['Geometry']['weak']);
        $this->assertSame(1, $this->getJson('/api/v1/progress')->json('subjects.0.weak_count'));
    }

    public function test_exactly_50_percent_is_not_weak(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $this->answer($this->quiz(array_fill(0, 6, 'Cells')), 3);
        $this->assertFalse($this->getJson('/api/v1/progress')->json('subjects.0.topics.0.weak'));
    }

    public function test_students_only_see_their_own_progress(): void
    {
        $quiz = $this->quiz();
        Sanctum::actingAs(User::factory()->student()->create());
        $this->answer($quiz, 2);
        Sanctum::actingAs(User::factory()->student()->create());
        $this->getJson('/api/v1/progress')->assertOk()
            ->assertJsonPath('quizzes_done', 0)
            ->assertJsonPath('average_percent', null)
            ->assertJsonPath('history', [])
            ->assertJsonPath('subjects', []);
    }

    public function test_exam_countdown_is_free_and_in_config(): void
    {
        $this->travelTo($this->at('2026-12-16 23:30'));
        Grade::factory()->create(['exam_date' => '2027-05-20']);

        $this->getJson('/api/v1/config')->assertOk()
            ->assertJsonPath('exam.date', '2027-05-20')
            ->assertJsonPath('exam.days_left', 155);
        Sanctum::actingAs(User::factory()->student()->create());
        $this->getJson('/api/v1/progress')->assertJsonPath('exam.days_left', 155);
    }

    public function test_no_exam_date_and_past_exam_date(): void
    {
        $this->getJson('/api/v1/config')->assertJsonPath('exam.date', null)->assertJsonPath('exam.days_left', null);
        Grade::factory()->create(['exam_date' => '2020-01-01']);
        // Over: no countdown. "0 days" would say "the exam starts today" every day from then on.
        $this->getJson('/api/v1/config')->assertJsonPath('exam.date', null)->assertJsonPath('exam.days_left', null);
    }

    public function test_the_countdown_shows_zero_on_the_exam_day_and_is_gone_the_day_after(): void
    {
        Grade::factory()->create(['exam_date' => '2027-05-20']);
        $this->travelTo($this->at('2027-05-20 23:30'));
        $this->getJson('/api/v1/config')->assertJsonPath('exam.days_left', 0);
        $this->travelTo($this->at('2027-05-21 00:30'));
        $this->getJson('/api/v1/config')->assertJsonPath('exam.date', null);
    }

    public function test_study_plan_is_premium(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $this->getJson('/api/v1/study-plan')->assertStatus(402)->assertJsonPath('code', 'premium_required');
        $this->putJson('/api/v1/study-plan', ['daily_goal' => 20])->assertStatus(402);
    }

    public function test_study_plan_suggests_a_goal_from_days_left(): void
    {
        $this->assertSame(10, ProgressService::suggestedGoal(200));
        $this->assertSame(20, ProgressService::suggestedGoal(120));
        $this->assertSame(30, ProgressService::suggestedGoal(45));
        $this->assertSame(40, ProgressService::suggestedGoal(10));
        $this->assertSame(20, ProgressService::suggestedGoal(null));

        $this->travelTo($this->at('2026-12-16 10:00'));
        Grade::factory()->create(['exam_date' => '2027-01-20']);
        Sanctum::actingAs($this->premium());
        $this->getJson('/api/v1/study-plan')->assertOk()
            ->assertJsonPath('exam.days_left', 35)
            ->assertJsonPath('suggested_goal', 30)
            ->assertJsonPath('goal', 30)
            ->assertJsonPath('goal_is_custom', false)
            ->assertJsonPath('goal_options', [10, 20, 30, 40, 50])
            ->assertJsonCount(7, 'week')
            ->assertJsonPath('week.0.date', '2026-12-12');
    }

    public function test_student_picks_their_own_goal_and_sees_today(): void
    {
        $this->travelTo($this->at('2026-12-16 10:00'));
        Sanctum::actingAs($this->premium());
        $quiz = $this->quiz(['Algebra', 'Algebra', 'Algebra', 'Algebra', 'Algebra']);

        $this->putJson('/api/v1/study-plan', ['daily_goal' => 25])->assertStatus(422);
        $this->putJson('/api/v1/study-plan', ['daily_goal' => 10])->assertOk()->assertJsonPath('goal', 10)->assertJsonPath('goal_is_custom', true);

        $this->answer($quiz, 1);
        $this->answer($quiz, 1);
        $plan = $this->getJson('/api/v1/study-plan')->assertOk()
            ->assertJsonPath('answered_today', 10)
            ->assertJsonPath('week.4.date', '2026-12-16')
            ->assertJsonPath('week.4.goal_met', true)
            ->assertJsonPath('focus.0.topic', 'Algebra');
        $this->assertSame($quiz->id, $plan->json('next_exam.quiz_id'));
        $this->assertNull($plan->json('next_quiz')); // app versions from before exam quizzes cannot draw formulas

        $this->putJson('/api/v1/study-plan', ['daily_goal' => null])->assertOk()->assertJsonPath('goal_is_custom', false);
    }

    public function test_next_quiz_prefers_one_not_tried_yet(): void
    {
        Sanctum::actingAs($this->premium());
        $done = $this->quiz(['A', 'A', 'A', 'A', 'A']);
        $new = $this->quiz(['B'], ['subject_id' => $done->subject_id]);
        $this->answer($done, 0);
        $this->assertSame($new->id, $this->getJson('/api/v1/study-plan')->json('next_exam.quiz_id'));
    }

    public function test_study_plan_offers_no_quiz_while_quizzes_are_switched_off(): void
    {
        Sanctum::actingAs(User::factory()->student()->create(['premium_until' => now()->addMonth()]));
        $this->quiz();
        $this->assertNotNull($this->getJson('/api/v1/study-plan')->assertOk()->json('next_exam'));

        app(Features::class)->set(['quizzes' => false]);

        $this->assertNull($this->getJson('/api/v1/study-plan')->assertOk()->json('next_exam'));
    }
}
