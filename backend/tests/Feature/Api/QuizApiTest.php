<?php

namespace Tests\Feature\Api;

use App\Models\Quiz;
use App\Models\QuizQuestion;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class QuizApiTest extends TestCase
{
    use RefreshDatabase;

    private function quiz(array $attrs = []): Quiz
    {
        $q = Quiz::factory()->approved()->create(array_merge(['title' => 'Algebra', 'time_limit_minutes' => 5], $attrs));
        QuizQuestion::create(['quiz_id' => $q->id, 'prompt' => '2 + 2?', 'options' => ['3', '4'], 'correct_index' => 1, 'explanation' => 'Count.', 'sort_order' => 1]);

        return $q;
    }

    public function test_signed_in_student_gets_a_live_quiz_with_answers_for_offline_use(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $this->getJson('/api/v1/quizzes/'.$this->quiz()->id)->assertOk()
            ->assertJsonPath('title', 'Algebra')
            ->assertJsonPath('time_limit_minutes', 5)
            ->assertJsonPath('questions.0.prompt', '2 + 2?')
            ->assertJsonPath('questions.0.options', ['3', '4'])
            ->assertJsonPath('questions.0.correct_index', 1)
            ->assertJsonMissingPath('questions.0.source');
    }

    public function test_draft_quiz_is_not_found(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $this->getJson('/api/v1/quizzes/'.$this->quiz(['status' => Quiz::NEEDS_REVIEW])->id)->assertNotFound();
    }

    public function test_premium_quiz_needs_premium(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $this->getJson('/api/v1/quizzes/'.$this->quiz(['is_premium' => true])->id)->assertStatus(402);
    }

    public function test_guest_must_sign_in(): void
    {
        $this->getJson('/api/v1/quizzes/'.$this->quiz()->id)->assertUnauthorized();
    }

    public function test_a_number_too_big_for_the_database_is_not_found(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $id = str_repeat('9', 24);
        foreach (["quizzes/$id", "files/exam/$id", "payments/$id"] as $path) {
            $this->getJson("/api/v1/$path")->assertNotFound();
        }
    }
}
