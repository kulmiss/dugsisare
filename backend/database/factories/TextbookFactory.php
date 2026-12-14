<?php

namespace Database\Factories;

use App\Models\Subject;
use Illuminate\Database\Eloquent\Factories\Factory;

class TextbookFactory extends Factory
{
    public function definition(): array
    {
        return [
            'subject_id' => Subject::factory(),
            'title' => fake()->sentence(3),
            'file_path' => 'textbooks/'.fake()->uuid().'.pdf',
            'file_size' => 2048,
            'is_premium' => false,
        ];
    }
}
