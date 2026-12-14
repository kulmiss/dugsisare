<?php

namespace Tests\Feature;

use App\Models\Quiz;
use Database\Seeders\DatabaseSeeder;
use Database\Seeders\SampleQuizSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class SampleQuizSeederTest extends TestCase
{
    use RefreshDatabase;

    public function test_sample_quizzes_are_hidden_until_reviewed_and_well_formed(): void
    {
        $this->seed(DatabaseSeeder::class);
        $this->seed(SampleQuizSeeder::class);
        $this->seed(SampleQuizSeeder::class); // safe to run twice

        $this->assertSame(2, Quiz::count());
        $this->assertSame(0, Quiz::visible()->count());
        foreach (Quiz::with('questions')->get() as $quiz) {
            $this->assertStringContainsString('needs your review', $quiz->review_note);
            $this->assertCount(5, $quiz->questions);
            foreach ($quiz->questions as $q) {
                $this->assertGreaterThanOrEqual(2, count($q->options));
                $this->assertArrayHasKey($q->correct_index, $q->options);
                $this->assertNotEmpty($q->explanation);
                $this->assertNotEmpty($q->source);
                $this->assertSame(count($q->options), count(array_unique($q->options)));
            }
        }
    }
}
