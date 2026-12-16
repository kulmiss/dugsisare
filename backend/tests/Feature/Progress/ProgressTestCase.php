<?php

namespace Tests\Feature\Progress;

use App\Models\Quiz;
use App\Models\QuizAttempt;
use App\Models\QuizQuestion;
use App\Models\Subject;
use App\Models\User;
use Carbon\CarbonImmutable;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Tests\TestCase;

abstract class ProgressTestCase extends TestCase
{
    use RefreshDatabase;

    /** Somalia time, like the app's users. */
    protected function at(string $local): CarbonImmutable
    {
        return CarbonImmutable::parse($local, 'Africa/Mogadishu');
    }

    /** A live quiz whose questions have the given topics (null = no topic). Correct answer is always option 1. */
    protected function quiz(array $topics = ['Algebra', 'Algebra'], array $attrs = []): Quiz
    {
        $quiz = Quiz::factory()->approved()->create($attrs + ['title' => 'Quiz '.Str::random(4)]);
        foreach ($topics as $i => $topic) {
            QuizQuestion::create([
                'quiz_id' => $quiz->id, 'prompt' => "Q{$i}", 'topic' => $topic,
                'options' => ['a', 'b', 'c'], 'correct_index' => 1, 'sort_order' => $i,
            ]);
        }

        return $quiz->load('questions');
    }

    /** Records a finished quiz directly (fast setup for streak tests). */
    protected function attempt(User $user, CarbonImmutable $at, int $correct = 1, int $total = 2, ?Subject $subject = null): QuizAttempt
    {
        return QuizAttempt::create([
            'user_id' => $user->id, 'subject_id' => $subject?->id, 'client_id' => (string) Str::uuid(),
            'quiz_title' => 'Test', 'mode' => 'practice', 'correct' => $correct, 'total' => $total,
            'completed_at' => $at->utc(),
        ]);
    }

    protected function premium(): User
    {
        return User::factory()->student()->create(['premium_until' => now()->addMonth()]);
    }
}
