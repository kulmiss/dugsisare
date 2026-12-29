<?php

namespace Database\Factories;

use Illuminate\Database\Eloquent\Factories\Factory;

class GradeFactory extends Factory
{
    public function definition(): array
    {
        return ['name' => 'Grade 12', 'sort_order' => 12, 'is_active' => true];
    }
}
