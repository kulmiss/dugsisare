<?php

namespace Database\Factories;

use App\Models\Quiz;
use App\Models\Subject;
use Illuminate\Database\Eloquent\Factories\Factory;

class QuizFactory extends Factory
{
    public function definition(): array
    {
        return ['subject_id' => Subject::factory(), 'title' => fake()->sentence(3), 'status' => Quiz::NEEDS_REVIEW];
    }

    public function approved(): static
    {
        return $this->state(['status' => Quiz::APPROVED]);
    }
}
