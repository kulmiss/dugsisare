<?php

namespace Tests\Feature\Api;

use App\Models\Quiz;
use App\Models\QuizAttempt;
use App\Models\User;
use App\Services\Progress\Badges;
use App\Support\Access;
use App\Support\Features;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class SavedQuestionsTest extends TestCase
{
    use RefreshDatabase;

    private Quiz $quiz;

    /** @var list<int> */
    private array $ids;

    protected function setUp(): void
    {
        parent::setUp();
        $this->quiz = Quiz::factory()->approved()->create();
        foreach ([1, 2, 3] as $n) {
            $this->ids[] = $this->quiz->questions()->create(['number' => $n, 'topic' => 'Algebra', 'prompt' => "Q$n", 'options' => ['a', 'b'], 'correct_index' => 1])->id;
        }
    }

    private function signIn(): User
    {
        $user = User::factory()->student()->create();
        Sanctum::actingAs($user);

        return $user;
    }

    /** @param list<array{int, bool}> $changes */
    private function change(array $changes): TestResponse
    {
        return $this->putJson('/api/v1/saved-questions', ['changes' => array_map(fn ($c) => ['question_id' => $c[0], 'saved' => $c[1]], $changes)]);
    }

    private function saved(): array
    {
        return $this->getJson('/api/v1/saved-questions')->assertOk()->json('questions.*.id');
    }

    public function test_save_and_unsave_newest_first_and_safe_to_send_twice(): void
    {
        $this->getJson('/api/v1/saved-questions')->assertUnauthorized();
        $this->signIn();
        [$a, $b, $c] = $this->ids;
        foreach ([1, 2] as $_) {
            $this->change([[$a, true], [$b, true], [999999, true]])->assertOk()
                ->assertExactJson(['questions' => [
                    ['id' => $b, 'quiz_id' => $this->quiz->id, 'subject_id' => $this->quiz->subject_id],
                    ['id' => $a, 'quiz_id' => $this->quiz->id, 'subject_id' => $this->quiz->subject_id],
                ]]);
        }
        $this->change([[$a, false], [$c, true], [$b, false], [$b, true]])->assertOk();
        $this->assertSame([$c, $b], $this->saved());
        $this->change([])->assertStatus(422);

        // Another student has their own.
        $this->signIn();
        $this->assertSame([], $this->saved());
    }

    public function test_a_corrected_question_stays_saved_and_a_removed_one_goes(): void
    {
        $user = $this->signIn();
        $this->change([[$this->ids[0], true], [$this->ids[1], true]]);
        $this->quiz->questions()->find($this->ids[0])->update(['prompt' => 'Corrected']);
        $this->quiz->questions()->find($this->ids[1])->delete();
        $this->assertSame([$this->ids[0]], $this->saved());

        $user->delete();
        $this->assertDatabaseCount('saved_questions', 0);
    }

    public function test_free_until_the_admin_says_otherwise(): void
    {
        $user = $this->signIn();
        $this->change([[$this->ids[0], true]])->assertOk();

        app(Access::class)->set(['saved_questions' => 'premium']);
        $this->getJson('/api/v1/saved-questions')->assertStatus(402);
        $this->change([[$this->ids[0], false]])->assertStatus(402);
        $user->update(['premium_until' => now()->addMonth()]);
        $this->assertSame([$this->ids[0]], $this->saved());

        app(Features::class)->set(['saved_questions' => false]);
        $this->getJson('/api/v1/saved-questions')->assertStatus(403)->assertJsonPath('code', 'feature_off');
    }

    public function test_practising_saved_questions_counts_as_answers_and_not_as_an_exam_or_mistakes_practice(): void
    {
        $user = $this->signIn();
        $this->postJson('/api/v1/attempts', ['client_id' => (string) Str::uuid(), 'mode' => 'saved', 'subject_id' => $this->quiz->subject_id,
            'answers' => [['question_id' => $this->ids[0], 'chosen' => 1], ['question_id' => $this->ids[1], 'chosen' => 0]]])
            ->assertCreated()->assertJsonPath('attempt.correct', 1);
        $this->assertSame('Saved questions', QuizAttempt::sole()->quiz_title);
        $this->getJson('/api/v1/progress')->assertJsonPath('quizzes_done', 0)->assertJsonPath('streak.current', 1)
            ->assertJsonPath('subjects.0.quizzes_done', 0);
        $badges = collect(app(Badges::class)->list($user)['badges'])->keyBy('key');
        $this->assertSame(0, $badges['mistakes_1']['progress']);
    }
}
