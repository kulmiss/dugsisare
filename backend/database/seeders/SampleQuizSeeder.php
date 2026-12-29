<?php

namespace Database\Seeders;

use App\Models\Quiz;
use App\Models\Subject;
use Illuminate\Database\Seeder;

/**
 * Two SAMPLE maths quizzes, drafted by Claude and checked by hand.
 * They are saved as "needs my review" and stay hidden until you approve them in the admin panel.
 * Run: php artisan db:seed --class=SampleQuizSeeder
 */
class SampleQuizSeeder extends Seeder
{
    private const SOURCE = 'Drafted by Claude, worked by hand; no outside text used';

    public function run(): void
    {
        $math = Subject::where('name', 'Mathematics')->whereRelation('grade', 'name', 'Grade 12')->first();
        if (! $math) {
            return;
        }

        $this->quiz($math, 'Algebra quick check', 5, [
            ['Solve for x: 2x + 3 = 11', ['x = 3', 'x = 4', 'x = 7', 'x = 8'], 1,
                'Take 3 from both sides: 2x = 8. Divide by 2: x = 4.'],
            ['Simplify 3(2x − 4) + 5x', ['11x − 12', '11x − 4', '6x − 7', '5x − 12'], 0,
                '3 × 2x = 6x and 3 × (−4) = −12. Then 6x + 5x = 11x. So 11x − 12.'],
            ['Solve: x + y = 10 and x − y = 4', ['x = 7, y = 3', 'x = 6, y = 4', 'x = 3, y = 7', 'x = 8, y = 2'], 0,
                'Add the two equations: 2x = 14, so x = 7. Then y = 10 − 7 = 3.'],
            ['If f(x) = x² − 1, what is f(3)?', ['6', '8', '9', '10'], 1,
                'f(3) = 3² − 1 = 9 − 1 = 8.'],
            ['Factorise x² − 9', ['(x − 3)(x + 3)', '(x − 9)(x + 1)', '(x − 3)²', '(x + 9)(x − 1)'], 0,
                'x² − 9 is a difference of two squares: x² − 3² = (x − 3)(x + 3).'],
        ]);

        $this->quiz($math, 'Percentages', null, [
            ['What is 15% of 240?', ['24', '36', '40', '48'], 1,
                '15% = 0.15. 0.15 × 240 = 36.'],
            ['What is 25% of 80?', ['16', '20', '25', '32'], 1,
                '25% is one quarter. 80 ÷ 4 = 20.'],
            ['A price of $50 goes up by 10%. What is the new price?', ['$51', '$55', '$60', '$45'], 1,
                '10% of $50 is $5. $50 + $5 = $55.'],
            ['12 out of 48 is what percentage?', ['12%', '20%', '25%', '40%'], 2,
                '12 ÷ 48 = 0.25 = 25%.'],
            ['After a 20% discount a shirt costs $40. What was the price before?', ['$48', '$50', '$60', '$32'], 1,
                'After 20% off you pay 80%. 0.8 × price = $40, so price = $40 ÷ 0.8 = $50.'],
        ]);
    }

    private function quiz(Subject $subject, string $title, ?int $minutes, array $questions): void
    {
        $quiz = Quiz::firstOrCreate(
            ['subject_id' => $subject->id, 'title' => $title],
            [
                'status' => Quiz::NEEDS_REVIEW,
                'time_limit_minutes' => $minutes,
                'review_note' => 'SAMPLE: needs your review. Check every answer before approving.',
            ],
        );
        if ($quiz->questions()->exists()) {
            return;
        }
        foreach ($questions as $i => [$prompt, $options, $correct, $explanation]) {
            $quiz->questions()->create([
                'prompt' => $prompt, 'options' => $options, 'correct_index' => $correct,
                'explanation' => $explanation, 'source' => self::SOURCE, 'sort_order' => $i + 1,
            ]);
        }
    }
}
