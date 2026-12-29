<?php

namespace Tests\Feature;

use App\Filament\Pages\BulkUpload;
use App\Filament\Resources\Exams\Pages\CreateExam;
use App\Filament\Resources\Quizzes\Pages\EditQuiz;
use App\Mail\DailySales;
use App\Models\Device;
use App\Models\Exam;
use App\Models\Grade;
use App\Models\Payment;
use App\Models\Quiz;
use App\Models\QuizAttempt;
use App\Models\QuizQuestion;
use App\Models\Setting;
use App\Models\Subject;
use App\Models\Textbook;
use App\Models\User;
use App\Support\DemoPdf;
use App\Support\DemoQuestions;
use App\Support\Settings;
use Database\Seeders\DatabaseSeeder;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\Storage;
use Livewire\Livewire;
use Tests\Feature\Push\PushTestCase;

class DemoDataTest extends PushTestCase
{
    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('content');
        $this->seed(DatabaseSeeder::class);
    }

    private function add(): void
    {
        $this->artisan('dugsi:demo-data', ['action' => 'add'])->expectsOutputToContain('DEMO-ADDED')->assertSuccessful();
    }

    private function remove(): void
    {
        $this->artisan('dugsi:demo-data', ['action' => 'remove'])->expectsOutputToContain('DEMO-REMOVED')->assertSuccessful();
    }

    private function demoExam(): Exam
    {
        return Exam::where('is_demo', true)->firstOrFail();
    }

    public function test_add_works_in_production_and_fills_every_subject_without_an_admin_or_settings(): void
    {
        $this->app['env'] = 'production';
        $settings = Setting::count();
        $this->add();

        $this->assertSame(5, Grade::shown()->count());
        $this->assertSame(0, Subject::doesntHave('exams')->count() + Subject::doesntHave('textbooks')->count()
            + Subject::whereDoesntHave('quizzes', fn ($q) => $q->visible())->count());
        $this->assertGreaterThan(200, User::count());
        $this->assertGreaterThan(1000, QuizAttempt::count());
        $this->assertGreaterThan(40, Payment::count());
        $this->assertSame(0, User::where('is_admin', true)->orWhereNotNull('password')->count());
        $this->assertSame(0, Device::whereNotNull('push_token')->count());
        $this->assertSame($settings, Setting::count());
        $this->assertSame(0, QuizAttempt::where('completed_at', '>', now())->count());

        // A second add changes nothing.
        $exams = Exam::count();
        $this->artisan('dugsi:demo-data', ['action' => 'add'])->assertFailed();
        $this->assertSame($exams, Exam::count());
    }

    public function test_remove_deletes_all_demo_data_and_nothing_real(): void
    {
        $math = Subject::where('name', 'Mathematics')->firstOrFail();
        Storage::disk('content')->put('exams/real.pdf', '%PDF-real');
        $exam = Exam::create(['subject_id' => $math->id, 'year' => now()->year - 1, 'paper' => 1, 'file_path' => 'exams/real.pdf']);
        $this->add();
        $this->assertFalse($exam->refresh()->is_demo); // add left the real paper alone

        // Real things made while the demo data is there, some of them on top of it.
        Storage::disk('content')->put('textbooks/real.pdf', '%PDF-real');
        $book = Textbook::create(['subject_id' => $math->id, 'title' => 'Real', 'file_path' => 'textbooks/real.pdf']);
        $quiz = Quiz::factory()->create(['subject_id' => $math->id]);
        $student = User::factory()->student()->create();
        $payment = Payment::factory()->create(['user_id' => $student->id]);
        $demoQuiz = Quiz::where('is_demo', true)->firstOrFail();
        $score = QuizAttempt::create(['user_id' => $student->id, 'quiz_id' => $demoQuiz->id, 'subject_id' => $demoQuiz->subject_id, 'client_id' => fake()->uuid(),
            'quiz_title' => $demoQuiz->title, 'mode' => 'practice', 'correct' => 1, 'total' => 2, 'completed_at' => now()]);
        $given = Payment::factory()->create(['user_id' => User::where('is_demo', true)->value('id')]);
        $subjects = Subject::count();

        $this->remove();

        $this->assertSame([$exam->id], Exam::pluck('id')->all());
        $this->assertSame([$book->id], Textbook::pluck('id')->all());
        $this->assertSame([$quiz->id], Quiz::pluck('id')->all());
        $this->assertSame([$student->id], User::pluck('id')->all());
        $this->assertSame([$payment->id], Payment::pluck('id')->all());
        $this->assertSame([$score->id], QuizAttempt::pluck('id')->all());
        $this->assertModelMissing($given);
        $this->assertSame(0, Device::count());
        $this->assertSame($subjects, Subject::count());
        $this->assertEqualsCanonicalizing(['exams/real.pdf', 'textbooks/real.pdf'], Storage::disk('content')->allFiles());

        $this->add(); // and it can come back
    }

    public function test_demo_items_the_admin_made_real_are_kept(): void
    {
        $this->add();
        $this->actingAs(User::factory()->admin()->create());

        Storage::disk('content')->put('exams/new.pdf', '%PDF-real');
        $exam = $this->demoExam();
        $exam->update(['file_path' => 'exams/new.pdf']);
        [$approved, $renamed, $edited] = Quiz::where('is_demo', true)->take(3)->get()->all();
        // Saving the form with no real change does not claim the quiz.
        Livewire::test(EditQuiz::class, ['record' => $approved->id])->fillForm(['is_premium' => true])->call('save')->assertHasNoFormErrors();
        $renamed->update(['title' => 'My quiz']);
        $edited->questions()->first()->update(['prompt' => 'My question?']);
        $admin = User::where('is_demo', true)->firstOrFail();
        $admin->update(['is_admin' => true]);

        $this->remove();

        $this->assertModelMissing($approved);
        foreach ([$exam, $renamed, $edited, $admin] as $kept) {
            $this->assertModelExists($kept);
        }
        Storage::disk('content')->assertExists('exams/new.pdf');
        $this->assertSame(10, $edited->questions()->count());
    }

    public function test_a_real_exam_takes_the_place_of_the_sample_in_both_upload_pages(): void
    {
        $this->add();
        $this->actingAs(User::factory()->admin()->create());
        [$one, $two] = Exam::where('is_demo', true)->take(2)->get()->all();
        $pdf = fn (string $name) => UploadedFile::fake()->createWithContent($name, "%PDF-1.4\nreal\n%%EOF");

        Livewire::test(CreateExam::class)
            ->fillForm(['subject_id' => $one->subject_id, 'year' => $one->year, 'paper' => $one->paper, 'file_path' => $pdf('a.pdf')])
            ->call('create')->assertHasNoFormErrors();
        Livewire::test(BulkUpload::class)
            ->fillForm(['kind' => 'exam', 'subject_id' => $two->subject_id, 'files' => [$pdf("Maths {$two->year} Paper {$two->paper}.pdf")]])
            ->call('addFiles')->assertHasNoFormErrors();

        foreach ([$one, $two] as $old) {
            $this->assertModelMissing($old);
            Storage::disk('content')->assertMissing($old->file_path);
            $this->assertFalse(Exam::where($old->only('subject_id', 'year', 'paper'))->sole()->is_demo);
        }
    }

    public function test_samples_are_marked_and_open_in_the_app(): void
    {
        $this->add();
        $exam = Exam::where('is_demo', true)->where('is_premium', false)->firstOrFail();
        $data = $this->getJson("/api/v1/subjects/{$exam->subject_id}")->assertOk()->json();
        foreach (['exams', 'textbooks', 'quizzes'] as $kind) {
            $this->assertNotEmpty($data[$kind]);
            foreach ($data[$kind] as $item) {
                $this->assertStringEndsWith('(sample)', $item['title']);
            }
        }
        $this->assertSame($exam->file_size, Storage::disk('content')->size($exam->file_path));
        $this->assertSame($exam->file_sha256, hash('sha256', Storage::disk('content')->get($exam->file_path)));
    }

    public function test_nobody_is_told_about_demo_content_or_demo_sales(): void
    {
        $this->fakeFirebase();
        app(Settings::class)->set(['push_content_since' => now()->subYear()->toIso8601String()]);
        config(['dugsi.sales_email' => 'owner@example.org']);
        Mail::fake();
        $this->add();
        Payment::where('status', Payment::APPROVED)->update(['paid_at' => now()->subHour()]);

        $this->artisan('dugsi:push-new-content')->expectsOutputToContain('Files: 0. Quizzes: 0.');
        $this->artisan('dugsi:study-reminders');
        $this->artisan('dugsi:streak-warnings');
        $this->artisan('dugsi:daily-sales');

        $this->assertSame([], $this->sentMessages());
        Mail::assertNotSent(DailySales::class);
    }

    public function test_demo_questions_are_well_formed_and_the_file_is_a_valid_pdf(): void
    {
        $this->add();
        foreach (QuizQuestion::all() as $q) {
            $this->assertCount(4, array_unique($q->options), $q->prompt);
            $this->assertArrayHasKey($q->correct_index, $q->options);
        }
        $this->assertSame(0, Quiz::has('questions', '<', 10)->count());
        foreach (DemoQuestions::make('Percentages', 10) as $q) {
            preg_match('/^What is (\d+)% of (\d+)\?$/', $q['prompt'], $m);
            $this->assertEquals($m[1] * $m[2] / 100, $q['options'][$q['correct_index']]);
        }
        foreach (DemoQuestions::make('Trying the quiz', 10) as $q) {
            $this->assertStringContainsString("Tap answer {$q['options'][$q['correct_index']][-1]}.", $q['prompt']);
            $this->assertSame(['Answer A', 'Answer B', 'Answer C', 'Answer D'], $q['options']);
        }

        // The table at the end must point at each object, or strict readers refuse the file.
        $pdf = (new DemoPdf('Foot (er)'))->page()->paragraph('× (a) \\ é')->output();
        preg_match_all('/^(\d{10}) 00000 n $/m', $pdf, $m);
        foreach ($m[1] as $i => $at) {
            $this->assertStringStartsWith(($i + 1).' 0 obj', substr($pdf, (int) $at));
        }
    }
}
