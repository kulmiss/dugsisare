<?php

namespace App\Support;

class FileNameParser
{
    /** "Mathematics 2023 Paper 1.pdf" or "maths_2023_p2.pdf" => ['year' => 2023, 'paper' => 1|2] */
    public static function examYearAndPaper(string $fileName): ?array
    {
        $name = pathinfo($fileName, PATHINFO_FILENAME);
        if (! preg_match('/(?<!\d)((?:19|20)\d{2})(?!\d)/', $name, $y)) {
            return null;
        }
        // A lone "p" must start a word: "Group 1" and "Map 1" are not paper 1.
        $rest = str_replace($y[1], ' ', $name);
        if (! preg_match('/(?:paper|(?<![a-z])p)[\s_\-.]*([12])(?!\d)/i', $rest, $p)) {
            return null;
        }

        return ['year' => (int) $y[1], 'paper' => (int) $p[1]];
    }

    /** "Mathematics_Student_Book_4.pdf" => "Mathematics Student Book 4" */
    public static function title(string $fileName): string
    {
        $name = pathinfo($fileName, PATHINFO_FILENAME);
        $name = trim(preg_replace('/\s+/', ' ', preg_replace('/[_\-]+/', ' ', $name)));

        return ucwords($name);
    }
}
