<?php

use App\Support\StartingGrades;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Grades 8 to 12. "Form 4" is Grade 12: it keeps its subjects and files and gets the new name.
 * The exam date moves from App settings to the grade, because each grade has its own exam (or none).
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('grades', fn (Blueprint $t) => $t->date('exam_date')->nullable());
        Schema::table('users', fn (Blueprint $t) => $t->foreignId('grade_id')->nullable()->constrained()->nullOnDelete());

        // A new, empty database gets its grades from the seeder.
        $old = DB::table('grades')->orderBy('id')->first();
        if ($old) {
            $examDate = DB::table('settings')->where('key', 'exam_date')->value('value');
            DB::table('grades')->where('id', $old->id)->update(
                ($old->name === 'Form 4' ? ['name' => 'Grade 12', 'sort_order' => 12] : [])
                + ['exam_date' => $examDate ?: null],
            );
            foreach ([8, 9, 10, 11] as $n) {
                StartingGrades::add($n);
            }
        }
        DB::table('settings')->where('key', 'exam_date')->delete();
    }

    public function down(): void
    {
        $grade = DB::table('grades')->where('name', 'Grade 12')->first();
        if ($grade?->exam_date) {
            DB::table('settings')->insert(['key' => 'exam_date', 'value' => substr($grade->exam_date, 0, 10)]);
        }
        Schema::table('users', fn (Blueprint $t) => $t->dropConstrainedForeignId('grade_id'));
        Schema::table('grades', fn (Blueprint $t) => $t->dropColumn('exam_date'));
    }
};
