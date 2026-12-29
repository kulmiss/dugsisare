<?php

namespace App\Support;

use App\Models\Grade;
use App\Models\Subject;

/**
 * The first subject list of each grade, used by the seeder and by the update that added grades 8 to 11.
 * Based on the federal curriculum list (UNICEF Learning Passport). The admin can rename, reorder,
 * add or delete subjects afterwards. Subjects with no files stay hidden in the app.
 */
class StartingGrades
{
    private const GRADE_8 = [
        ['Mathematics', 'math'], ['Science', 'biology'], ['English', 'language'], ['Somali', 'language'],
        ['Arabic', 'language'], ['Islamic Studies', 'islamic'], ['Social Studies', 'geography'], ['Technology', 'tech'],
    ];

    private const SECONDARY = [
        ['Mathematics', 'math'], ['Physics', 'physics'], ['Chemistry', 'chemistry'], ['Biology', 'biology'],
        ['English', 'language'], ['Somali', 'language'], ['Arabic', 'language'], ['Islamic Studies', 'islamic'],
        ['History', 'history'], ['Geography', 'geography'],
    ];

    /** From Grade 11 on. */
    private const UPPER_SECONDARY = [['Business', 'business'], ['Technology', 'tech']];

    public const NUMBERS = [8, 9, 10, 11, 12];

    /** Adds "Grade N" with its subjects. A subject that is already there is left as it is. */
    public static function add(int $number): Grade
    {
        $grade = Grade::firstOrCreate(['name' => "Grade $number"], ['sort_order' => $number]);
        $subjects = match (true) {
            $number <= 8 => self::GRADE_8,
            $number <= 10 => self::SECONDARY,
            default => [...self::SECONDARY, ...self::UPPER_SECONDARY],
        };
        foreach ($subjects as $i => [$name, $icon]) {
            Subject::firstOrCreate(['grade_id' => $grade->id, 'name' => $name], ['icon' => $icon, 'sort_order' => $i + 1]);
        }

        return $grade;
    }
}
