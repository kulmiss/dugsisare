<?php

namespace Database\Seeders;

use App\Support\StartingGrades;
use Illuminate\Database\Seeder;

/**
 * Starting data: grades 8 to 12 and a subject list for each.
 * PLEASE CHECK the subject lists against the current national exams;
 * you can rename, reorder or delete subjects in the admin panel.
 * Subjects with no files stay hidden in the app.
 */
class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        foreach (StartingGrades::NUMBERS as $n) {
            StartingGrades::add($n);
        }
    }
}
