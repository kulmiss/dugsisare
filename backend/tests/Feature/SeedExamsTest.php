<?php

namespace Tests\Feature;

use App\Filament\Resources\Exams\Pages\EditExam;
use App\Filament\Resources\Exams\Pages\ListExams;
use App\Filament\Resources\Quizzes\Pages\ListQuizzes;
use App\Models\Exam;
use App\Models\Grade;
use App\Models\Quiz;
use App\Models\QuizAttempt;
use App\Models\QuizQuestion;
use App\Models\Subject;
use App\Models\User;
use App\Services\Exams\ExamBundle;
use App\Services\Exams\ExamSource;
use App\Support\UploadLimit;
use Filament\Facades\Filament;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Facades\Storage;
use Livewire\Livewire;
use Tests\TestCase;
use ZipArchive;

/** Exam zips: "php artisan dugsi:seed-exams" and the same in the admin. All questions here are made up. */
class SeedExamsTest extends TestCase
{
    use RefreshDatabase;

    private string $dir;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('content');
        $this->dir = sys_get_temp_dir().'/exams-'.bin2hex(random_bytes(6));
        mkdir($this->dir);
        config(['dugsi.exams_folder' => $this->dir]);
        Subject::factory()->for(Grade::factory()->create(['name' => 'Grade 12']))->create(['name' => 'Physics']);
    }

    protected function tearDown(): void
    {
        File::deleteDirectory($this->dir);
        parent::tearDown();
    }

    private function data(array $with = []): array
    {
        return $with + ['grade' => 'Grade 12', 'subject' => 'Physics', 'year' => 2024, 'time_limit_minutes' => 90, 'questions' => [
            ['number' => 1, 'topic' => 'Motion', 'prompt' => 'Find $v$.', 'image' => 'images/q1.png', 'options' => ['$1$', '$2$', '$3$', '$4$'], 'correct' => 2, 'steps' => ['$v = 3$.']],
            ['number' => 2, 'topic' => 'Force', 'prompt' => 'Find $F$.', 'image' => null, 'options' => ['$1$', '$2$', '$3$', '$4$'], 'correct' => 0, 'steps' => []],
        ]];
    }

    private function png(int $width = 40): string
    {
        ob_start();
        imagepng(imagecreatetruecolor($width, 20));

        return (string) ob_get_clean();
    }

    private function zip(string $name, array $data, array $files = [], string $inside = ''): string
    {
        $zip = new ZipArchive;
        $zip->open("$this->dir/$name", ZipArchive::CREATE | ZipArchive::OVERWRITE);
        foreach ($files + ['quiz.json' => json_encode($data), 'images/q1.png' => $this->png()] as $path => $content) {
            $zip->addFromString($inside.$path, $content);
        }
        $zip->close();

        return "$this->dir/$name";
    }

    private function seedExams(array $args = [], int $exit = 0): string
    {
        $this->assertSame($exit, $this->withoutMockingConsoleOutput()->artisan('dugsi:seed-exams', $args));

        return \Artisan::output();
    }

    public function test_one_command_loads_questions_pictures_and_both_pdfs_and_can_run_again(): void
    {
        $pdfs = ['exam.pdf' => '%PDF-1.4 exam', 'solutions.pdf' => '%PDF-1.4 solved'];
        $this->zip('physics-2024.zip', $this->data(), $pdfs);
        $this->assertSame("Physics 2024 (Grade 12): created. 2 questions, exam PDF, solutions PDF.\n", $this->seedExams());

        $exam = Exam::sole();
        $this->assertSame('%PDF-1.4 exam', Storage::disk('content')->get($exam->file_path));
        $this->assertFalse($exam->is_premium);
        $this->assertTrue($exam->solution_is_premium);
        $this->assertTrue($exam->quiz->isLive()); // at once, no review
        $this->assertSame([90, false], [$exam->quiz->time_limit_minutes, $exam->quiz->is_premium]);
        [$one, $two] = $exam->quiz->questions()->get()->all();
        $this->assertSame([1, 'Motion', 2, ['$v = 3$.'], 40], [$one->number, $one->topic, $one->correct_index, $one->steps, $one->image_width]);
        $this->assertNull($two->image_path);

        $files = Storage::disk('content')->allFiles();
        $this->assertSame("Physics 2024 (Grade 12): unchanged. 2 questions, exam PDF, solutions PDF.\n", $this->seedExams());
        $this->assertSame($files, Storage::disk('content')->allFiles());

        // What the admin chose and what students did stays. A zip without PDFs keeps the PDFs.
        $exam->update(['is_premium' => true, 'solution_is_premium' => false]);
        $exam->quiz->update(['is_premium' => true, 'status' => Quiz::NEEDS_REVIEW]);
        $user = User::factory()->student()->create();
        QuizAttempt::create(['user_id' => $user->id, 'quiz_id' => $exam->quiz->id, 'subject_id' => $exam->subject_id, 'client_id' => fake()->uuid(),
            'quiz_title' => 'Physics 2024', 'mode' => 'exam', 'correct' => 1, 'total' => 2, 'completed_at' => now()]);
        $data = $this->data();
        $data['questions'][0]['correct'] = 1;
        $data['questions'][1]['number'] = 3;
        $this->zip('physics-2024.zip', $data, ['images/q1.png' => $this->png(50)]);
        $this->assertSame("Physics 2024 (Grade 12): updated (1 added, 1 corrected, 1 removed). 2 questions, exam PDF, solutions PDF.\n", $this->seedExams());

        $exam = Exam::sole();
        $this->assertSame([true, false, true, false], [$exam->is_premium, $exam->solution_is_premium, $exam->quiz->is_premium, $exam->quiz->isLive()]);
        $this->assertSame([$one->id, 1, 50], [$one->refresh()->id, $one->correct_index, $one->image_width]);
        $this->assertSame([1, 3], QuizQuestion::orderBy('number')->pluck('number')->all());
        $this->assertSame($exam->quiz->id, QuizAttempt::sole()->quiz_id);
        $this->assertCount(3, Storage::disk('content')->allFiles()); // the old picture is gone
    }

    /** Many servers give PHP 128 MB, and the app itself needs about 50 of them. */
    public function test_the_biggest_files_need_little_memory(): void
    {
        $data = $this->data();
        $pictures = [];
        foreach (range(1, 12) as $n) {
            $data['questions'][$n - 1] = ['number' => $n, 'image' => "images/q$n.png"] + $data['questions'][1];
            $pictures["images/q$n.png"] = $this->png(40 + $n).str_repeat("\0", 4 * 1024 * 1024);
        }
        $pdf = fn (string $start) => str_pad($start, ExamSource::MAX_PDF, "\0");
        $this->zip('big.zip', $data, $pictures + ['exam.pdf' => $pdf('%PDF-1.4 exam'), 'solutions.pdf' => $pdf('%PDF-1.4 solved')]);
        unset($pictures);

        $before = memory_get_usage();
        memory_reset_peak_usage();
        $this->assertStringContainsString('created. 12 questions, exam PDF, solutions PDF.', $this->seedExams());
        $this->assertStringContainsString('unchanged', $this->seedExams());
        $this->assertLessThan(25, (memory_get_peak_usage() - $before) / 1048576);
        $this->assertSame(ExamSource::MAX_PDF, Exam::sole()->file_size);
        $this->assertSame(52, QuizQuestion::firstWhere('number', 12)->image_width);
    }

    public function test_a_pdf_over_the_limit_is_refused(): void
    {
        $this->zip('big.zip', $this->data(), ['exam.pdf' => str_pad('%PDF-1.4', ExamSource::MAX_PDF + 1, "\0")]);
        $this->assertStringContainsString('exam.pdf is too big: 50 MB. The most is 50 MB.', $this->seedExams(exit: 1));
        $this->assertSame(0, Exam::count());
    }

    /** A load that stops half way must not take away what was there. */
    public function test_when_saving_fails_the_old_exam_keeps_its_files(): void
    {
        $this->zip('x.zip', $this->data(), ['exam.pdf' => '%PDF-1.4 one']);
        $this->seedExams();
        $files = Storage::disk('content')->allFiles();
        $this->zip('x.zip', $this->data(), ['exam.pdf' => '%PDF-1.4 two', 'images/q1.png' => $this->png(50)]);
        Exam::saved(fn () => throw new \RuntimeException('Stopped.'));
        $this->assertStringContainsString('Stopped.', $this->seedExams(exit: 1));

        $this->assertSame($files, Storage::disk('content')->allFiles());
        $this->assertContains(Exam::sole()->file_path, $files);
        $this->assertContains(QuizQuestion::firstWhere('number', 1)->image_path, $files);
    }

    public function test_a_bad_zip_is_explained_and_the_others_are_loaded(): void
    {
        $bad = $this->data(['year' => 2023]);
        $bad['questions'][0]['correct'] = 9;
        $bad['questions'][1]['prompt'] = 'Find $F.';
        $this->zip('a-bad.zip', $bad);
        file_put_contents("$this->dir/b-broken.zip", 'not a zip');
        $this->zip('c-nowhere.zip', $this->data(['subject' => 'Magic']));
        $this->zip('d-good.zip', $this->data(), inside: 'physics-2024/'); // the folder itself was zipped
        $out = $this->seedExams(exit: 1);

        $this->assertStringContainsString("a-bad.zip: not loaded.\n  - Question 1: \"correct\" must be", $out);
        $this->assertStringContainsString('  - Question 2: a formula has only one $ sign.', $out);
        $this->assertStringContainsString("b-broken.zip: not loaded.\n  - This is not a zip", $out);
        $this->assertStringContainsString('Grade 12 has no subject named "Magic". Its subjects are: Physics.', $out);
        $this->assertStringContainsString('Physics 2024 (Grade 12): created. 2 questions, no PDF.', $out);
        $this->assertStringContainsString('3 files were not loaded.', $out);
        $this->assertSame([2024], Exam::pluck('year')->all());
    }

    public function test_a_missing_or_empty_folder_and_another_path_are_clear(): void
    {
        $this->assertStringContainsString("There are no exam zips in $this->dir.", $this->seedExams(exit: 1));
        config(['dugsi.exams_folder' => "$this->dir/none"]);
        $this->assertStringContainsString("$this->dir/none was not found.", $this->seedExams(exit: 1));
        $zip = $this->zip('one.zip', $this->data());
        $this->assertStringContainsString('created', $this->seedExams(['path' => $zip, '--premium' => true]));
        $this->assertTrue(Quiz::sole()->is_premium);
    }

    public function test_without_a_path_it_reads_the_exams_folder_of_the_repository(): void
    {
        $this->assertSame(dirname(base_path()).'/exams', (require config_path('dugsi.php'))['exams_folder']);
    }

    public function test_a_real_exam_takes_the_place_of_the_sample(): void
    {
        $sample = Exam::factory()->create(['subject_id' => Subject::sole()->id, 'year' => 2024]);
        $sample->forceFill(['is_demo' => true])->save();
        $this->zip('x.zip', $this->data());
        $this->seedExams();
        $this->assertModelMissing($sample);
        $this->assertFalse(Exam::sole()->is_demo);
    }

    public function test_the_admin_loads_the_same_file(): void
    {
        $this->actingAs(User::factory()->admin()->create());
        Filament::setCurrentPanel(Filament::getPanel('admin'));
        $file = fn (array $data) => UploadedFile::fake()->createWithContent('physics.zip', file_get_contents($this->zip('p.zip', $data, ['exam.pdf' => '%PDF-1.4 exam'])));

        Livewire::test(ListExams::class)->callAction('loadExamFile', ['file' => $file($this->data()), 'premium' => true])
            ->assertHasNoActionErrors()->assertNotified('Physics 2024: created');
        $exam = Exam::sole();
        $this->assertTrue($exam->quiz->is_premium);
        $this->get("/admin/exams/$exam->id/edit")->assertOk()->assertSee('Open quiz');

        $data = $this->data();
        $data['questions'][0]['prompt'] = 'Find $u$.';
        Livewire::test(EditExam::class, ['record' => $exam->id])->callAction('loadExamFile', ['file' => $file($data)])
            ->assertNotified('Physics 2024: updated (1 corrected)');
        Livewire::test(EditExam::class, ['record' => $exam->id])->callAction('loadExamFile', ['file' => $file($this->data(['year' => 2020]))])
            ->assertNotified('The file was not loaded. Nothing has changed.');
        $this->assertSame(1, Exam::count());

        // Free or Premium of the quiz is also on the exam's page.
        Livewire::test(EditExam::class, ['record' => $exam->id])->fillForm(['quiz.is_premium' => false])->call('save')->assertHasNoFormErrors();
        $this->assertFalse(Quiz::sole()->is_premium);
    }

    /** The form keeps the file after an error, so pressing Load again must not end in a page error. */
    public function test_a_file_that_was_not_loaded_can_be_tried_again(): void
    {
        $this->actingAs(User::factory()->admin()->create());
        Filament::setCurrentPanel(Filament::getPanel('admin'));
        $data = $this->data();
        $file = UploadedFile::fake()->createWithContent('physics.zip', file_get_contents($this->zip('p.zip', $data)));
        $subject = Subject::sole();
        $subject->update(['name' => 'Chemistry']);

        $page = Livewire::test(ListExams::class)->mountAction('loadExamFile')->setActionData(['file' => $file])->callMountedAction()
            ->assertNotified('The file was not loaded. Nothing has changed.');
        $this->assertSame(0, Exam::count());

        $subject->update(['name' => 'Physics']);
        $page->callMountedAction()->assertNotified('Physics 2024: created');
        $this->assertSame(2, Exam::sole()->quiz->questions()->count());
    }

    /** One good zip, a bad one, a broken one, an exam as a folder, the same exam twice, and what a Mac adds. */
    private function bigZip(): string
    {
        foreach (['Chemistry', 'Biology'] as $name) {
            Subject::factory()->create(['name' => $name, 'grade_id' => Grade::sole()->id]);
        }
        $bad = $this->data(['subject' => 'Chemistry']);
        $bad['questions'][0]['correct'] = 9;
        $zip = new ZipArchive;
        $zip->open("$this->dir/big.zip", ZipArchive::CREATE);
        $zip->addFromString('exams/a-physics.zip', file_get_contents($this->zip('one.tmp', $this->data(), ['exam.pdf' => '%PDF-1.4 exam'])));
        $zip->addFromString('exams/b-chemistry.zip', file_get_contents($this->zip('two.tmp', $bad)));
        $zip->addFromString('exams/c-broken.zip', "PK\x03\x04 cut off");
        $zip->addFromString('exams/d-biology/quiz.json', json_encode($this->data(['subject' => 'Biology'])));
        $zip->addFromString('exams/d-biology/images/q1.png', $this->png());
        $again = $this->data();
        $again['questions'][0]['correct'] = 0;
        $zip->addFromString('exams/e-physics (1).zip', file_get_contents($this->zip('three.tmp', $again)));
        $zip->addFromString('__MACOSX/exams/._a-physics.zip', 'x');
        $zip->addFromString('exams/._a-physics.zip', 'x');
        $zip->close();
        array_map(unlink(...), glob("$this->dir/*.tmp"));

        return "$this->dir/big.zip";
    }

    public function test_one_big_zip_loads_the_good_exams_and_explains_the_others(): void
    {
        $this->bigZip();
        $out = $this->seedExams(exit: 1);
        $this->assertStringContainsString('Physics 2024 (Grade 12): created. 2 questions, exam PDF.', $out);
        $this->assertStringContainsString("big.zip, exams/b-chemistry.zip: not loaded.\n  - Question 1:", $out);
        $this->assertStringContainsString("big.zip, exams/c-broken.zip: not loaded.\n  - This zip is damaged.", $out);
        $this->assertStringContainsString('Biology 2024 (Grade 12): created. 2 questions, no PDF.', $out);
        $this->assertStringContainsString('Physics 2024 is in this zip twice. Only the first one was loaded.', $out);
        $this->assertStringContainsString('3 files were not loaded.', $out);
        $this->assertSame(2, Exam::count());
        $this->assertSame(2, QuizQuestion::where('quiz_id', Exam::whereNotNull('file_path')->sole()->quiz->id)->firstWhere('number', 1)->correct_index);
    }

    public function test_the_admin_loads_a_big_zip_and_sees_each_exam(): void
    {
        $this->actingAs(User::factory()->admin()->create());
        Filament::setCurrentPanel(Filament::getPanel('admin'));
        $big = file_get_contents($this->bigZip());
        $file = fn () => UploadedFile::fake()->createWithContent('all.zip', $big);

        Livewire::test(ListExams::class)->callAction('loadExamFile', ['file' => $file(), 'premium' => true])
            ->assertActionMounted('examFileResult')
            ->assertMountedActionModalSee(['2 exams loaded, 3 not loaded', 'Physics 2024 (Grade 12)', 'Created. 2 questions, exam PDF.', 'exams/c-broken.zip', 'This zip is damaged.']);
        $this->assertSame([true, true], Quiz::pluck('is_premium')->all());

        // Again: what the admin chose stays.
        Quiz::query()->update(['is_premium' => false]);
        Exam::query()->update(['is_premium' => true, 'solution_is_premium' => false]);
        Livewire::test(ListQuizzes::class)->callAction('loadExamFile', ['file' => $file(), 'premium' => true])
            ->assertMountedActionModalSee('Unchanged. 2 questions, exam PDF.');
        $this->assertSame([false, false], Quiz::pluck('is_premium')->all());
        $this->assertSame(2, Exam::where(['is_premium' => true, 'solution_is_premium' => false])->count());

        // The page of one exam takes one exam.
        Livewire::test(EditExam::class, ['record' => Exam::first()->id])->callAction('loadExamFile', ['file' => $file()])
            ->assertNotified('The file was not loaded. Nothing has changed.');
    }

    public function test_a_big_zip_stops_in_time_and_goes_on_the_next_time(): void
    {
        $exams = ExamSource::several($this->bigZip());
        $r = app(ExamBundle::class)->import($exams, seconds: 0);
        $this->assertSame([1, 4], [count($r['rows']), $r['left']]); // always at least one
        $this->assertSame(1, Exam::count());
        $this->assertSame(0, app(ExamBundle::class)->import($exams, seconds: 60)['left']);
        $this->assertNull(ExamSource::several($this->zip('one.zip', $this->data(), inside: 'physics-2024/')));
    }

    public function test_the_upload_limit_is_the_smallest_of_ours_and_the_servers(): void
    {
        $this->assertSame(2048, UploadLimit::smallest(120 * 1024, '2M', '8M'));
        $this->assertSame(120 * 1024, UploadLimit::smallest(120 * 1024, '1G', '0'));
    }
}
