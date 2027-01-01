<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Storage;

/**
 * An exam is now one file for a subject and a year, with no Paper 1 or Paper 2.
 * Every real exam stays, also two of the same year, so the new index is not unique.
 */
return new class extends Migration
{
    public function up(): void
    {
        $this->deleteSpareSamples();

        // The new index comes first: MySQL needs one that starts with subject_id for its foreign key.
        Schema::table('exams', fn (Blueprint $t) => $t->index(['subject_id', 'year']));
        Schema::table('exams', fn (Blueprint $t) => $t->dropUnique(['subject_id', 'year', 'paper']));
        Schema::table('exams', fn (Blueprint $t) => $t->dropColumn('paper'));
    }

    public function down(): void
    {
        Schema::table('exams', fn (Blueprint $t) => $t->unsignedTinyInteger('paper')->default(1));
        $seen = [];
        foreach (DB::table('exams')->orderBy('id')->get(['id', 'subject_id', 'year']) as $exam) {
            $paper = $seen["$exam->subject_id-$exam->year"] = ($seen["$exam->subject_id-$exam->year"] ?? 0) + 1;
            DB::table('exams')->where('id', $exam->id)->update(['paper' => $paper]);
        }
        Schema::table('exams', fn (Blueprint $t) => $t->unique(['subject_id', 'year', 'paper']));
        Schema::table('exams', fn (Blueprint $t) => $t->dropIndex(['subject_id', 'year']));
    }

    /** The demo data had two samples for each year. One is enough, and none where there is a real exam. */
    private function deleteSpareSamples(): void
    {
        $taken = [];
        foreach (DB::table('exams')->orderBy('is_demo')->orderBy('id')->get(['id', 'subject_id', 'year', 'is_demo', 'file_path']) as $exam) {
            $key = "$exam->subject_id-$exam->year";
            if ($exam->is_demo && isset($taken[$key])) {
                DB::table('exams')->where('id', $exam->id)->delete();
                Storage::disk('content')->delete($exam->file_path);
            }
            $taken[$key] = true;
        }
    }
};
