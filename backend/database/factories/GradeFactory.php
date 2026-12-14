<?php

namespace Database\Factories;

use Illuminate\Database\Eloquent\Factories\Factory;

class GradeFactory extends Factory
{
    public function definition(): array
    {
        return ['name' => 'Form 4', 'sort_order' => 0, 'is_active' => true];
    }
}
