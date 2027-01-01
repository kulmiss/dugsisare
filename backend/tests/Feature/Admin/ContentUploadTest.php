<?php

namespace Tests\Feature\Admin;

use App\Filament\Pages\BulkUpload;
use App\Filament\Resources\Exams\Pages\CreateExam;
use App\Filament\Resources\Exams\Pages\EditExam;
use App\Filament\Resources\Textbooks\Pages\CreateTextbook;
use App\Filament\Support\PdfUpload;
use App\Models\Exam;
use App\Models\Subject;
use App\Models\Textbook;
use Filament\Facades\Filament;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Livewire\Livewire;
use ReflectionClass;
use ReflectionMethod;

class ContentUploadTest extends AdminTestCase
{
    private Subject $math;

    protected function setUp(): void
    {
        parent::setUp();
        $this->math = Subject::factory()->create(['name' => 'Mathematics']);
    }

    private function pdf(string $name, int $kb = 200): UploadedFile
    {
        return UploadedFile::fake()->createWithContent($name, "%PDF-1.4\n".str_repeat('x', $kb * 1024));
    }

    public function test_admin_uploads_one_exam_paper_and_it_is_live_immediately(): void
    {
        Livewire::test(CreateExam::class)
            ->fillForm([
                'subject_id' => $this->math->id,
                'year' => 2023,
                'is_premium' => true,
                'file_path' => $this->pdf('maths-2023.pdf'),
            ])
            ->call('create')
            ->assertHasNoFormErrors();

        $exam = Exam::sole();
        $this->assertTrue($exam->is_premium);
        Storage::disk('content')->assertExists($exam->file_path);
        $this->assertGreaterThan(200 * 1024, $exam->file_size);
        $this->assertSame(64, strlen($exam->file_sha256));
    }

    public function test_exam_upload_rejects_non_pdf(): void
    {
        Livewire::test(CreateExam::class)
            ->fillForm([
                'subject_id' => $this->math->id, 'year' => 2023,
                'file_path' => UploadedFile::fake()->create('notes.docx', 10, 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'),
            ])
            ->call('create')
            ->assertHasFormErrors(['file_path']);
        $this->assertSame(0, Exam::count());
    }

    public function test_exam_upload_rejects_files_over_50_mb(): void
    {
        Livewire::test(CreateExam::class)
            ->fillForm([
                'subject_id' => $this->math->id, 'year' => 2023,
                'file_path' => UploadedFile::fake()->create('big.pdf', 51 * 1024, 'application/pdf'),
            ])
            ->call('create')
            ->assertHasFormErrors(['file_path']);
        $this->assertSame(0, Exam::count());
    }

    public function test_the_same_subject_and_year_cannot_be_uploaded_twice(): void
    {
        Exam::factory()->for($this->math)->create(['year' => 2023]);
        Livewire::test(CreateExam::class)
            ->assertFormFieldDoesNotExist('paper')
            ->fillForm(['subject_id' => $this->math->id, 'year' => 2023, 'file_path' => $this->pdf('a.pdf')])
            ->call('create')
            ->assertHasFormErrors(['year'])
            ->assertSee('This subject already has an exam for this year.');

        $other = Exam::factory()->for($this->math)->create(['year' => 2022, 'file_path' => 'exams/other.pdf']);
        Storage::disk('content')->put('exams/other.pdf', '%PDF-1.4');
        Livewire::test(EditExam::class, ['record' => $other->id])
            ->fillForm(['year' => 2023])->call('save')->assertHasFormErrors(['year']);
    }

    /** From when a year could have Paper 1 and Paper 2. */
    public function test_two_old_exams_of_the_same_year_can_still_be_edited(): void
    {
        Storage::disk('content')->put('exams/b.pdf', '%PDF-1.4');
        Exam::factory()->for($this->math)->create(['year' => 2023]);
        $second = Exam::factory()->for($this->math)->create(['year' => 2023, 'file_path' => 'exams/b.pdf']);

        Livewire::test(EditExam::class, ['record' => $second->id])
            ->fillForm(['is_premium' => true])->call('save')->assertHasNoFormErrors();
        $this->assertTrue($second->refresh()->is_premium);

        // Which of the two the solutions belong to, only the admin knows.
        Livewire::test(BulkUpload::class)
            ->fillForm(['kind' => 'solution', 'subject_id' => $this->math->id, 'files' => [$this->pdf('Mathematics 2023 - Solutions.pdf')]])
            ->call('addFiles')
            ->assertSet('skipped', ['Mathematics 2023 - Solutions.pdf: there are two exams for this year, add the solutions on the page of the right one']);
        $this->assertSame(0, Exam::withSolution()->count());
    }

    public function test_admin_uploads_a_textbook_with_a_source_link(): void
    {
        Livewire::test(CreateTextbook::class)
            ->fillForm([
                'subject_id' => $this->math->id,
                'title' => 'Mathematics Student Book 4',
                'source_url' => 'https://moe.gov.so/books/math4.pdf',
                'is_premium' => false,
                'file_path' => $this->pdf('math4.pdf'),
            ])
            ->call('create')
            ->assertHasNoFormErrors();

        $book = Textbook::sole();
        $this->assertSame('https://moe.gov.so/books/math4.pdf', $book->source_url);
        Storage::disk('content')->assertExists($book->file_path);
    }

    /** In the browser wire:submit="upload" starts Livewire's own file picker, not our method: the button did nothing. */
    public function test_no_admin_page_uses_a_button_name_that_livewire_keeps_for_itself(): void
    {
        $js = file_get_contents(base_path('vendor/livewire/livewire/dist/livewire.js'));
        preg_match('/var aliases = \{(.*?)\};/s', $js, $m);
        preg_match_all('/"(\w+)": "\$/', $m[1] ?? '', $names);
        $this->assertContains('upload', $names[1]);

        foreach (Filament::getPanel('admin')->getPages() as $page) {
            foreach ((new ReflectionClass($page))->getMethods(ReflectionMethod::IS_PUBLIC) as $method) {
                if ($method->getDeclaringClass()->getName() === $page) {
                    $this->assertNotContains($method->getName(), $names[1], "$page::{$method->getName()}()");
                }
            }
        }
    }

    public function test_a_missing_file_is_named_right_in_the_error(): void
    {
        Livewire::test(CreateExam::class)->call('create')
            ->assertSee('The PDF file field is required.');
    }

    public function test_bulk_upload_exams_reads_the_year_from_file_names(): void
    {
        Livewire::test(BulkUpload::class)
            ->fillForm([
                'kind' => 'exam',
                'subject_id' => $this->math->id,
                'is_premium' => true,
                'files' => [
                    $this->pdf('Mathematics 2025.pdf'),
                    $this->pdf('maths_2023_p2.pdf'),
                    $this->pdf('2019-paper-1.pdf'),
                ],
            ])
            ->call('addFiles')
            ->assertHasNoFormErrors();

        $this->assertSame(3, Exam::count());
        $this->assertEqualsCanonicalizing([2025, 2023, 2019], Exam::pluck('year')->all());
        $this->assertTrue(Exam::all()->every->is_premium);
    }

    public function test_bulk_upload_skips_files_without_a_year_or_with_a_year_that_exists(): void
    {
        Livewire::test(BulkUpload::class)
            ->fillForm([
                'kind' => 'exam',
                'subject_id' => $this->math->id,
                'files' => [$this->pdf('Mathematics 2022.pdf'), $this->pdf('random scan.pdf'), $this->pdf('Maths 2022 copy.pdf')],
            ])
            ->call('addFiles')
            ->assertSet('skipped', [
                'random scan.pdf: no year in the file name',
                'Maths 2022 copy.pdf: this subject already has an exam for this year',
            ]);

        $this->assertSame(1, Exam::count());
    }

    public function test_bulk_upload_textbooks_uses_file_name_as_title_and_shared_source_link(): void
    {
        Livewire::test(BulkUpload::class)
            ->fillForm([
                'kind' => 'textbook',
                'subject_id' => $this->math->id,
                'source_url' => 'https://moe.gov.so/books',
                'files' => [$this->pdf('Mathematics_Student_Book_4.pdf'), $this->pdf('maths-teacher-guide.pdf')],
            ])
            ->call('addFiles')
            ->assertHasNoFormErrors();

        $this->assertEqualsCanonicalizing(
            ['Mathematics Student Book 4', 'Maths Teacher Guide'],
            Textbook::pluck('title')->all(),
        );
        $this->assertTrue(Textbook::all()->every(fn ($b) => $b->source_url === 'https://moe.gov.so/books'));
    }

    public function test_deleting_an_exam_removes_its_file(): void
    {
        Storage::disk('content')->put('exams/x.pdf', '%PDF-1.4');
        $exam = Exam::factory()->for($this->math)->create(['file_path' => 'exams/x.pdf']);
        $exam->delete();
        Storage::disk('content')->assertMissing('exams/x.pdf');
    }

    public function test_deleting_a_subject_removes_the_files_of_its_exams_and_textbooks(): void
    {
        $disk = Storage::disk('content');
        $disk->put('exams/e.pdf', '%PDF-1.4');
        $disk->put('textbooks/t.pdf', '%PDF-1.4');
        Exam::factory()->for($this->math)->create(['file_path' => 'exams/e.pdf']);
        Textbook::factory()->for($this->math)->create(['file_path' => 'textbooks/t.pdf']);

        $this->math->delete();

        $this->assertSame(0, Exam::count() + Textbook::count());
        $disk->assertMissing('exams/e.pdf');
        $disk->assertMissing('textbooks/t.pdf');
    }

    public function test_content_files_are_not_publicly_reachable(): void
    {
        $this->assertNotSame('public', config('filesystems.disks.content.visibility'));
        $this->assertStringNotContainsString('public', config('filesystems.disks.content.root'));
    }

    public function test_a_20_mb_pdf_uploads_because_the_limit_is_50_mb(): void
    {
        Livewire::test(CreateTextbook::class)
            ->fillForm([
                'subject_id' => $this->math->id, 'title' => 'Big book',
                'file_path' => UploadedFile::fake()->create('big.pdf', 20 * 1024, 'application/pdf'),
            ])
            ->call('create')
            ->assertHasNoFormErrors();
        $this->assertSame(1, Textbook::count());
    }

    public function test_the_server_config_for_shared_hosting_allows_50_mb_uploads(): void
    {
        $ini = parse_ini_file(public_path('.user.ini'));
        $this->assertGreaterThanOrEqual(PdfUpload::MAX_KB, ini_parse_quantity($ini['upload_max_filesize']) / 1024);
        $this->assertGreaterThan(ini_parse_quantity($ini['upload_max_filesize']), ini_parse_quantity($ini['post_max_size']));
    }

    public function test_admin_adds_replaces_and_removes_the_solutions_of_an_exam(): void
    {
        $disk = Storage::disk('content');
        $disk->put('exams/x.pdf', '%PDF-1.4');
        $exam = Exam::factory()->for($this->math)->create(['file_path' => 'exams/x.pdf']);
        $edit = fn () => Livewire::test(EditExam::class, ['record' => $exam->id]);

        $edit()->fillForm(['solution_path' => $this->pdf('solved.pdf')])->call('save')->assertHasNoFormErrors();
        $exam->refresh();
        $first = $exam->solution_path;
        $disk->assertExists($first);
        $this->assertTrue($exam->solution_is_premium);
        $this->assertFalse($exam->is_premium);
        $this->assertGreaterThan(200 * 1024, $exam->solution_size);
        $this->assertSame(64, strlen($exam->solution_sha256));
        $added = $exam->solution_added_at;
        $this->assertNotNull($added);

        // A corrected file: the old one goes, the date stays.
        $this->travel(2)->hours();
        $edit()->set('data.solution_path', [])->set('data.solution_path', [$this->pdf('corrected.pdf', 300)])->call('save')->assertHasNoFormErrors();
        $exam->refresh();
        $disk->assertMissing($first);
        $disk->assertExists($exam->solution_path);
        $this->assertTrue($added->equalTo($exam->solution_added_at));

        $second = $exam->solution_path;
        // An empty field alone never removes them: the picker can lose a replaced file.
        $edit()->fillForm(['solution_path' => null])->call('save')->assertHasFormErrors(['solution_path']);
        $this->assertSame($second, $exam->refresh()->solution_path);
        $edit()->callAction('removeSolutions')->assertHasNoFormErrors()->assertActionHidden('removeSolutions')
            ->call('save')->assertHasNoFormErrors();
        $exam->refresh();
        $this->assertNull($exam->solution_path);
        $this->assertNull($exam->solution_added_at);
        $this->assertSame(0, $exam->solution_size);
        $disk->assertMissing($second);
        $disk->assertExists('exams/x.pdf');
    }

    public function test_deleting_an_exam_removes_its_solutions_too(): void
    {
        Storage::disk('content')->put('exams/x.pdf', '%PDF-1.4');
        Storage::disk('content')->put('solutions/x.pdf', '%PDF-1.4');
        Exam::factory()->for($this->math)->create(['file_path' => 'exams/x.pdf', 'solution_path' => 'solutions/x.pdf'])->delete();
        Storage::disk('content')->assertMissing('exams/x.pdf');
        Storage::disk('content')->assertMissing('solutions/x.pdf');
    }

    public function test_a_sample_paper_takes_no_solutions(): void
    {
        $exam = Exam::factory()->for($this->math)->create();
        $exam->forceFill(['is_demo' => true])->save();
        Livewire::test(EditExam::class, ['record' => $exam->id])->assertFormFieldHidden('solution_path');
    }

    public function test_bulk_upload_adds_solutions_to_their_exams_and_names_the_ones_without(): void
    {
        $p1 = Exam::factory()->for($this->math)->create(['year' => 2025]);
        $p2 = Exam::factory()->for($this->math)->create(['year' => 2023, 'solution_path' => 'solutions/old.pdf']);
        $sample = Exam::factory()->for($this->math)->create(['year' => 2021]);
        $sample->forceFill(['is_demo' => true])->save();
        // Another subject with the same year stays as it is.
        $other = Exam::factory()->create(['year' => 2025]);

        Livewire::test(BulkUpload::class)
            ->fillForm(['kind' => 'solution'])
            ->assertFormSet(['is_premium' => true])
            ->fillForm([
                'subject_id' => $this->math->id,
                'files' => [
                    $this->pdf('Mathematics 2025 - Solutions.pdf'),
                    $this->pdf('Mathematics 2023 - Solutions.pdf'),
                    $this->pdf('Mathematics 2021 - Solutions.pdf'),
                ],
            ])
            ->call('addFiles')
            ->assertHasNoFormErrors()
            ->assertSet('skipped', [
                'Mathematics 2023 - Solutions.pdf: this exam already has solutions',
                'Mathematics 2021 - Solutions.pdf: no exam for this year, upload the exam first',
            ]);

        $p1->refresh();
        $this->assertStringStartsWith('solutions/', $p1->solution_path);
        Storage::disk('content')->assertExists($p1->solution_path);
        $this->assertTrue($p1->solution_is_premium);
        $this->assertFalse($p1->is_premium);
        $this->assertSame('solutions/old.pdf', $p2->refresh()->solution_path);
        $this->assertNull($sample->refresh()->solution_path);
        $this->assertNull($other->refresh()->solution_path);
        $this->assertSame(4, Exam::count());
    }
}
