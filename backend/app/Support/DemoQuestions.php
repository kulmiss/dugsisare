<?php

namespace App\Support;

/**
 * Questions for the demo data. Answers are worked out by the code, so none is wrong.
 * Somali, Arabic and Islamic subjects get plain placeholders: real text there needs a source the owner approved.
 */
class DemoQuestions
{
    /** @return list<string> quiz topics for a subject */
    public static function topics(string $subject, string $icon): array
    {
        return match (true) {
            $subject === 'English' => ['Past tense'],
            $icon === 'math' => ['Percentages', 'Linear equations', 'Multiplication'],
            $icon === 'physics' => ['Speed', 'Force', 'Electric circuits'],
            $icon === 'chemistry' => ['Mass and moles', 'Atoms'],
            $icon === 'biology' => ['Cell division', 'Heart rate'],
            $icon === 'geography' => ['Map scale'],
            $icon === 'history' => ['Reading dates'],
            $icon === 'business' => ['Profit', 'Simple interest'],
            $icon === 'tech' => ['Binary numbers', 'Bits and bytes'],
            default => ['Trying the quiz'],
        };
    }

    /** @return list<array{topic: string, prompt: string, options: list<string>, correct_index: int, explanation: string}> */
    public static function make(string $topic, int $count): array
    {
        $out = [];
        // A few topics can repeat themselves: stop trying after a while.
        for ($try = 0; count($out) < $count && $try < $count * 20; $try++) {
            [$prompt, $answer, $wrong, $explanation] = self::question($topic, count($out) + 1);
            if (isset($out[$prompt])) {
                continue;
            }
            $at = $topic === 'Trying the quiz' ? ord(substr($answer, -1)) - ord('A') : mt_rand(0, 3);
            array_splice($wrong, $at, 0, [$answer]);
            $out[$prompt] = ['topic' => $topic, 'prompt' => $prompt, 'options' => $wrong, 'correct_index' => $at, 'explanation' => $explanation];
        }

        return array_values($out);
    }

    /** Two questions like those of a real maths paper: one with formulas and steps, one with a picture. */
    public static function withFormulas(): array
    {
        return [
            ['topic' => 'Quadratic equations', 'prompt' => 'What are the solutions of $x^2 - 5x + 6 = 0$?',
                'options' => ['$x = 1$ or $x = 6$', '$x = 2$ or $x = 3$', '$x = -2$ or $x = -3$', '$x = \\frac{5}{2}$'], 'correct_index' => 1,
                'explanation' => 'x = 2 or x = 3.',
                'steps' => ['Find two numbers with the product $6$ and the sum $5$: $2$ and $3$.', 'So $(x - 2)(x - 3) = 0$.', 'That gives $x = 2$ or $x = 3$.']],
            ['topic' => 'Triangles', 'prompt' => 'How long is the longest side of this triangle?',
                'options' => ['$7$ cm', '$10$ cm', '$14$ cm', '$\\sqrt{28}$ cm'], 'correct_index' => 1, 'explanation' => '10 cm.',
                'steps' => ['The triangle has a right angle, so $c^2 = a^2 + b^2$.', '$c^2 = 6^2 + 8^2 = 100$.', '$c = \\sqrt{100} = 10$ cm.'], 'picture' => [6, 8]],
        ];
    }

    /** @return array{string, string, list<string>, string} prompt, answer, three wrong answers, explanation */
    private static function question(string $topic, int $n): array
    {
        $a = mt_rand(2, 12);
        $b = mt_rand(2, 12);

        switch ($topic) {
            case 'Percentages':
                [$p, $of] = [$a * 5, $b * 20];

                return self::number("What is $p% of $of?", $a * $b, '', "$p ÷ 100 × $of = ".$a * $b.'.');
            case 'Linear equations':
                $c = $a * $b + $n;

                return self::number("Solve for x: {$a}x + $n = $c", $b, '', "Take $n from both sides: {$a}x = ".$a * $b.". Divide by $a: x = $b.", 'x = ');
            case 'Multiplication':
                $a += 10;

                return self::number("What is $a × $b?", $a * $b, '', "$a × $b = ".$a * $b.'.');
            case 'Speed':
                $v = $a * 10;

                return self::number('A car travels '.$v * $b." km in $b hours at a steady speed. What is its speed?", $v, ' km/h', 'Speed = distance ÷ time = '.$v * $b." ÷ $b = $v km/h.");
            case 'Force':
                return self::number("What force gives a mass of $a kg an acceleration of $b m/s²?", $a * $b, ' N', "Force = mass × acceleration = $a × $b = ".$a * $b.' N.');
            case 'Electric circuits':
                return self::number("A current of $a A flows through a $b Ω resistor. What is the voltage across it?", $a * $b, ' V', "Voltage = current × resistance = $a × $b = ".$a * $b.' V.');
            case 'Mass and moles':
                return self::number("One mole of water has a mass of 18 g. What is the mass of $a moles of water?", $a * 18, ' g', "$a × 18 g = ".$a * 18 .' g.');
            case 'Atoms':
                $mass = $a * 2 + $b;

                return self::number("An atom has $a protons and a mass number of $mass. How many neutrons does it have?", $mass - $a, '', "Neutrons = mass number − protons = $mass − $a = ".$mass - $a.'.');
            case 'Cell division':
                [$times, $start] = [mt_rand(1, 6), mt_rand(1, 5)];
                $cells = $start * 2 ** $times;

                return self::number("Each cell divides into two. How many cells come from $start cell(s) after $times division(s)?", $cells, '', "The number doubles $times time(s), starting from $start: $cells.");
            case 'Heart rate':
                $beats = $a + 10;

                return self::number("A student counts $beats heartbeats in 15 seconds. How many beats is that in one minute?", $beats * 4, '', "One minute is 4 × 15 seconds: $beats × 4 = ".$beats * 4 .'.');
            case 'Map scale':
                return self::number("On a map, 1 cm stands for $a km. Two towns are $b cm apart on the map. How far apart are they?", $a * $b, ' km', "$b × $a km = ".$a * $b.' km.');
            case 'Reading dates':
                [$from, $years] = [1800 + $a * 10, $b * 7];

                return self::number("How many years are there from $from to ".$from + $years.'?', $years, '', $from + $years." − $from = $years.");
            case 'Profit':
                [$buy, $profit] = [$a * 5, $b];

                return self::number("A shop buys a bag for \$$buy and sells it for \$".$buy + $profit.'. What is the profit?', $profit, '', 'Profit = selling price − cost = $'.$buy + $profit." − \$$buy = \$$profit.", '$');
            case 'Simple interest':
                return self::number('What is the simple interest on $'.$a * 100 ." at $b% a year for one year?", $a * $b, '', '$'.$a * 100 ." × $b ÷ 100 = \$".$a * $b.'.', '$');
            case 'Binary numbers':
                $v = mt_rand(4, 40);

                return self::number('What is the binary number '.decbin($v).' in decimal?', $v, '', decbin($v)." in binary is $v in decimal.");
            case 'Bits and bytes':
                $a = mt_rand(2, 30);

                return self::number("One byte is 8 bits. How many bits are in $a bytes?", $a * 8, '', "$a × 8 = ".$a * 8 .'.');
            case 'Past tense':
                $verbs = [
                    ['go', 'went', 'goed', 'gone', 'going'], ['eat', 'ate', 'eated', 'eaten', 'eating'],
                    ['write', 'wrote', 'writed', 'written', 'writing'], ['see', 'saw', 'seed', 'seen', 'seeing'],
                    ['take', 'took', 'taked', 'taken', 'taking'], ['give', 'gave', 'gived', 'given', 'giving'],
                    ['speak', 'spoke', 'speaked', 'spoken', 'speaking'], ['begin', 'began', 'beginned', 'begun', 'beginning'],
                    ['drink', 'drank', 'drinked', 'drunk', 'drinking'], ['swim', 'swam', 'swimmed', 'swum', 'swimming'],
                    ['fall', 'fell', 'falled', 'fallen', 'falling'], ['know', 'knew', 'knowed', 'known', 'knowing'],
                ];
                [$verb, $past, $w1, $w2, $w3] = $verbs[mt_rand(0, count($verbs) - 1)];

                return ["What is the simple past tense of \"$verb\"?", $past, [$w1, $w2, $w3], "Today I $verb. Yesterday I $past."];
            default:
                $letter = 'ABCD'[mt_rand(0, 3)];
                $wrong = array_values(array_diff(['Answer A', 'Answer B', 'Answer C', 'Answer D'], ["Answer $letter"]));

                return ["Sample question $n. Tap answer $letter.", "Answer $letter", $wrong, 'This is only a placeholder. Real questions replace it.'];
        }
    }

    /** @return array{string, string, list<string>, string} */
    private static function number(string $prompt, int $answer, string $unit, string $explanation, string $before = ''): array
    {
        $near = array_values(array_filter(
            [$answer - 10, $answer - 2, $answer - 1, $answer + 1, $answer + 2, $answer + 5, $answer + 10, $answer * 2],
            fn (int $v) => $v > 0 && $v !== $answer,
        ));
        $near = array_values(array_unique($near));
        $wrong = [];
        while (count($wrong) < 3) {
            $wrong = array_merge($wrong, array_splice($near, mt_rand(0, count($near) - 1), 1));
        }

        return [$prompt, "$before$answer$unit", array_map(fn (int $v) => "$before$v$unit", $wrong), $explanation];
    }
}
