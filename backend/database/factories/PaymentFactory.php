<?php

namespace Database\Factories;

use App\Models\Payment;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Str;

class PaymentFactory extends Factory
{
    public function definition(): array
    {
        return [
            'user_id' => User::factory()->student(),
            'reference_id' => 'DS-'.Str::upper(Str::random(16)),
            'plan' => 'monthly',
            'amount' => '1.00',
            'currency' => 'USD',
            'phone' => '252615123456',
            'status' => Payment::PENDING,
        ];
    }
}
