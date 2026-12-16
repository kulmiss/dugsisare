<?php

namespace Database\Factories;

use App\Models\Subject;
use Illuminate\Database\Eloquent\Factories\Factory;

class ExamFactory extends Factory
{
    public function definition(): array
    {
        return [
            'subject_id' => Subject::factory(),
            'year' => fake()->unique()->numberBetween(2000, 2025),
            'paper' => 1,
            'file_path' => 'exams/'.fake()->uuid().'.pdf',
            'file_size' => 1024,
            'is_premium' => false,
        ];
    }
}
