<?php

namespace App\Support;

class FileNameParser
{
    /** "Mathematics 2025.pdf" or "Mathematics 2025 - Solutions.pdf" => 2025 */
    public static function examYear(string $fileName): ?int
    {
        $name = pathinfo($fileName, PATHINFO_FILENAME);

        return preg_match('/(?<!\d)((?:19|20)\d{2})(?!\d)/', $name, $y) ? (int) $y[1] : null;
    }

    /** "Mathematics_Student_Book_4.pdf" => "Mathematics Student Book 4" */
    public static function title(string $fileName): string
    {
        $name = pathinfo($fileName, PATHINFO_FILENAME);
        $name = trim(preg_replace('/\s+/', ' ', preg_replace('/[_\-]+/', ' ', $name)));

        return ucwords($name);
    }
}
