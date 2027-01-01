<?php

namespace Tests\Feature;

use App\Models\Subject;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class RemovePaperMigrationTest extends TestCase
{
    use RefreshDatabase;

    public function test_every_real_exam_stays_and_spare_samples_go(): void
    {
        $disk = Storage::fake('content');
        $subject = Subject::factory()->create()->id;
        $migration = require database_path('migrations/2027_01_01_100000_remove_paper_from_exams.php');
        $migration->down();
        $this->assertTrue(Schema::hasColumn('exams', 'paper'));

        $add = function (int $year, int $paper, bool $demo = false) use ($disk, $subject): int {
            $path = ($demo ? 'demo' : 'exams')."/$year-$paper.pdf";
            $disk->put($path, '%PDF-1.4');

            return DB::table('exams')->insertGetId(['subject_id' => $subject, 'year' => $year, 'paper' => $paper,
                'file_path' => $path, 'solution_path' => $demo ? null : "solutions/$year-$paper.pdf", 'is_demo' => $demo]);
        };
        $real = [$add(2025, 1), $add(2025, 2), $add(2024, 2)];
        $add(2024, 1, demo: true); // a real exam has this year
        $sample = $add(2023, 1, demo: true);
        $add(2023, 2, demo: true); // the second sample of this year
        $rows = DB::table('exams')->whereIn('id', $real)->get()->map(fn ($r) => collect($r)->except('paper')->all())->all();

        $migration->up();

        $this->assertFalse(Schema::hasColumn('exams', 'paper'));
        $this->assertSame([...$real, $sample], DB::table('exams')->orderBy('id')->pluck('id')->all());
        $this->assertEquals($rows, DB::table('exams')->whereIn('id', $real)->get()->map(fn ($r) => (array) $r)->all());
        $this->assertEqualsCanonicalizing(['exams/2025-1.pdf', 'exams/2025-2.pdf', 'exams/2024-2.pdf', 'demo/2023-1.pdf'], $disk->allFiles());

        // Going back works too, also with two exams in one year.
        $migration->down();
        $this->assertSame([1, 2, 1, 1], DB::table('exams')->orderBy('id')->pluck('paper')->all());
        $migration->up();
    }
}
