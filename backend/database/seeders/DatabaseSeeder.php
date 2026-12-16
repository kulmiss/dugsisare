<?php

namespace Database\Seeders;

use App\Models\Grade;
use App\Models\Subject;
use Illuminate\Database\Seeder;

/**
 * Starting data: the Form 4 grade and a subject list.
 * PLEASE CHECK the subject list against the current national exam;
 * you can rename, reorder or delete subjects in the admin panel.
 * Subjects with no files stay hidden in the app.
 */
class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        $grade = Grade::firstOrCreate(['name' => 'Form 4'], ['sort_order' => 4]);

        $subjects = [
            ['Mathematics', 'math'], ['Physics', 'physics'], ['Chemistry', 'chemistry'], ['Biology', 'biology'],
            ['English', 'language'], ['Somali', 'language'], ['Arabic', 'language'], ['Islamic Studies', 'islamic'],
            ['History', 'history'], ['Geography', 'geography'], ['Business', 'business'], ['Technology', 'tech'],
        ];
        foreach ($subjects as $i => [$name, $icon]) {
            Subject::firstOrCreate(['grade_id' => $grade->id, 'name' => $name], ['icon' => $icon, 'sort_order' => $i + 1]);
        }
    }
}
