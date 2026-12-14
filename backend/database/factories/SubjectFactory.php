<?php

namespace Database\Factories;

use App\Models\Grade;
use Illuminate\Database\Eloquent\Factories\Factory;

class SubjectFactory extends Factory
{
    public function definition(): array
    {
        return [
            'grade_id' => fn () => Grade::query()->value('id') ?? Grade::factory(),
            'name' => fake()->unique()->word(),
            'icon' => 'book',
            'sort_order' => 0,
        ];
    }
}
