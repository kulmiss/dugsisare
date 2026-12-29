<?php

namespace Tests\Feature\Progress;

use App\Models\Quiz;
use App\Models\QuizAttempt;
use App\Models\User;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;

class AttemptApiTest extends ProgressTestCase
{
    private function send(Quiz $quiz, array $chosen, array $extra = [])
    {
        return $this->postJson('/api/v1/attempts', $extra + [
            'client_id' => (string) Str::uuid(),
            'quiz_id' => $quiz->id,
            'mode' => 'practice',
            'duration_seconds' => 40,
            'answers' => $quiz->questions->values()->map(fn ($q, $i) => ['question_id' => $q->id, 'chosen' => $chosen[$i] ?? null])->all(),
        ]);
    }

    public function test_the_server_marks_the_answers(): void
    {
        $user = User::factory()->student()->create();
        Sanctum::actingAs($user);
        $quiz = $this->quiz(['Algebra', 'Algebra', 'Geometry']);

        $this->send($quiz, [1, 0, null], ['correct' => 3])->assertCreated()
            ->assertJsonPath('attempt.correct', 1)
            ->assertJsonPath('attempt.total', 3)
            ->assertJsonPath('attempt.percent', 33)
            ->assertJsonPath('streak.current', 1)
            ->assertJsonPath('streak.active_this_week', true);

        $this->assertDatabaseHas('quiz_attempts', ['user_id' => $user->id, 'quiz_id' => $quiz->id, 'subject_id' => $quiz->subject_id, 'correct' => 1, 'total' => 3]);
        $this->assertDatabaseCount('quiz_attempt_answers', 3);
        $this->assertDatabaseHas('quiz_attempt_answers', ['topic' => 'Geometry', 'is_correct' => false]);
    }

    public function test_question_without_topic_uses_the_quiz_title(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $quiz = $this->quiz([null], ['title' => 'Cells']);
        $this->send($quiz, [1])->assertCreated();
        $this->assertDatabaseHas('quiz_attempt_answers', ['topic' => 'Cells', 'is_correct' => true]);
    }

    public function test_marking_does_not_ask_the_database_once_per_question(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $small = $this->quiz(array_fill(0, 2, null));
        $big = $this->quiz(array_fill(0, 30, null));
        $this->send($this->quiz(), [])->assertCreated(); // warm-up: settings are read once per request cycle

        $count = function (Quiz $q) {
            \DB::flushQueryLog();
            \DB::enableQueryLog();
            $this->send($q, [])->assertCreated();
            $n = count(\DB::getQueryLog());
            \DB::disableQueryLog();

            return $n;
        };
        $this->assertSame($count($small), $count($big));
    }

    public function test_sending_the_same_attempt_twice_counts_once(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $quiz = $this->quiz();
        $id = (string) Str::uuid();
        $this->send($quiz, [1, 1], ['client_id' => $id])->assertCreated();
        $this->send($quiz, [0, 0], ['client_id' => $id])->assertOk()->assertJsonPath('attempt.correct', 2);
        $this->assertDatabaseCount('quiz_attempts', 1);
    }

    public function test_two_students_may_use_the_same_client_id(): void
    {
        $quiz = $this->quiz();
        $id = (string) Str::uuid();
        Sanctum::actingAs(User::factory()->student()->create());
        $this->send($quiz, [1, 1], ['client_id' => $id])->assertCreated();
        Sanctum::actingAs(User::factory()->student()->create());
        $this->send($quiz, [0, 0], ['client_id' => $id])->assertCreated()->assertJsonPath('attempt.correct', 0);
    }

    public function test_premium_quiz_needs_premium(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $this->send($this->quiz(['A'], ['is_premium' => true]), [1])->assertStatus(402);
        Sanctum::actingAs($this->premium());
        $this->send($this->quiz(['A'], ['is_premium' => true]), [1])->assertCreated();
    }

    public function test_premium_quiz_finished_offline_counts_after_premium_ended(): void
    {
        // Finished on the last day of Premium with no network; the phone sends it two days later.
        $this->travelTo($this->at('2026-12-16 10:00'));
        $user = User::factory()->student()->create(['premium_until' => $this->at('2026-12-14 23:59')]);
        Sanctum::actingAs($user);
        $quiz = $this->quiz(['A'], ['is_premium' => true]);

        $this->send($quiz, [1], ['completed_at' => '2026-12-14T15:00:00Z'])->assertCreated();
        // Finished after Premium ended: still refused.
        $this->send($quiz, [1], ['completed_at' => '2026-12-15T15:00:00Z'])->assertStatus(402);
        $this->assertSame(1, $user->quizAttempts()->count());
    }

    public function test_questions_added_after_the_phone_saved_the_quiz_are_not_counted_wrong(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $quiz = $this->quiz(['A', 'A']);
        $answers = $quiz->questions->map(fn ($q) => ['question_id' => $q->id, 'chosen' => 1])->all();
        // The admin adds two questions while the student is doing the saved copy offline.
        $this->quiz(['B', 'B'])->questions->each->update(['quiz_id' => $quiz->id]);

        $this->postJson('/api/v1/attempts', [
            'client_id' => (string) Str::uuid(), 'quiz_id' => $quiz->id, 'mode' => 'practice', 'answers' => $answers,
        ])->assertCreated()
            ->assertJsonPath('attempt.correct', 2)
            ->assertJsonPath('attempt.total', 2)
            ->assertJsonPath('attempt.percent', 100);
        $this->assertDatabaseMissing('quiz_attempt_answers', ['topic' => 'B']);
    }

    public function test_an_attempt_with_none_of_the_current_questions_is_refused(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $quiz = $this->quiz(['A']);
        $this->postJson('/api/v1/attempts', [
            'client_id' => (string) Str::uuid(), 'quiz_id' => $quiz->id, 'mode' => 'practice',
            'answers' => [['question_id' => 999999, 'chosen' => 1]],
        ])->assertStatus(422)->assertJsonPath('code', 'quiz_changed');
        $this->assertDatabaseCount('quiz_attempts', 0);
    }

    public function test_hidden_or_missing_quiz_is_refused(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $this->send($this->quiz(['A'], ['status' => Quiz::NEEDS_REVIEW]), [1])->assertNotFound();
        $this->postJson('/api/v1/attempts', ['client_id' => (string) Str::uuid(), 'quiz_id' => 999, 'mode' => 'exam', 'answers' => []])->assertNotFound();
    }

    public function test_bad_input_is_refused(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $quiz = $this->quiz();
        $this->send($quiz, [1], ['client_id' => 'nope'])->assertStatus(422);
        $this->send($quiz, [1], ['mode' => 'cheat'])->assertStatus(422);
    }

    public function test_finish_time_from_the_phone_is_kept_within_limits(): void
    {
        $this->travelTo($this->at('2026-12-16 10:00'));
        $user = User::factory()->student()->create();
        Sanctum::actingAs($user);
        $quiz = $this->quiz();

        $this->send($quiz, [1], ['completed_at' => '2026-12-12T08:00:00Z'])->assertCreated();
        $this->send($quiz, [1], ['completed_at' => '2027-06-01T08:00:00Z'])->assertCreated(); // future: now
        $this->send($quiz, [1], ['completed_at' => '2026-10-01T08:00:00Z'])->assertCreated(); // too old: now

        $times = $user->quizAttempts()->orderBy('id')->pluck('completed_at')->map->utc()->map->format('Y-m-d H:i')->all();
        $this->assertSame(['2026-12-12 08:00', '2026-12-16 07:00', '2026-12-16 07:00'], $times);
    }

    public function test_guest_cannot_save(): void
    {
        $this->postJson('/api/v1/attempts', [])->assertUnauthorized();
    }

    public function test_a_quiz_hidden_for_a_moment_after_it_was_live_still_counts(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $quiz = $this->quiz(['A']); // live
        $quiz->update(['status' => Quiz::NEEDS_REVIEW]);
        $this->send($quiz, [1])->assertCreated()->assertJsonPath('attempt.correct', 1);
    }

    public function test_the_same_quiz_arriving_twice_at_the_same_moment_is_counted_once(): void
    {
        $user = User::factory()->student()->create();
        Sanctum::actingAs($user);
        $quiz = $this->quiz();
        $id = (string) Str::uuid();
        $rival = false;
        // The other copy is saved after this request looked for it and before it saves its own.
        Quiz::retrieved(function () use (&$rival, $user, $id) {
            if (! $rival) {
                $rival = true;
                $this->attempt($user, now()->toImmutable())->update(['client_id' => $id]);
            }
        });
        $this->send($quiz, [1, 1], ['client_id' => $id])->assertOk()->assertJsonPath('attempt.client_id', $id);
        $this->assertSame(1, QuizAttempt::count());
    }

    public function test_a_quiz_left_open_for_days_is_still_saved(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $this->send($this->quiz(), [1, 1], ['duration_seconds' => 200000])->assertCreated();
        $this->assertSame(86400, QuizAttempt::sole()->duration_seconds);
    }
}
