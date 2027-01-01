<?php

namespace Tests\Feature\Api;

use App\Models\Exam;
use App\Models\Textbook;
use App\Models\User;
use App\Support\Features;
use App\Support\Settings;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class FileDownloadTest extends TestCase
{
    use RefreshDatabase;

    private string $pdf;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('content');
        $this->pdf = "%PDF-1.4\n".str_repeat('0123456789', 1000);
        Storage::disk('content')->put('exams/a.pdf', $this->pdf);
        Storage::disk('content')->put('textbooks/b.pdf', $this->pdf);
    }

    private function exam(array $attrs = []): Exam
    {
        return Exam::factory()->create(array_merge(['file_path' => 'exams/a.pdf'], $attrs));
    }

    public function test_guest_cannot_download(): void
    {
        $this->get('/api/v1/files/exam/'.$this->exam()->id, ['Accept' => 'application/json'])->assertUnauthorized();
    }

    public function test_signed_in_student_downloads_a_free_exam(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $exam = $this->exam();

        $res = $this->get('/api/v1/files/exam/'.$exam->id);
        $res->assertOk();
        $this->assertSame($this->pdf, $res->streamedContent());
        $this->assertSame('application/pdf', $res->headers->get('Content-Type'));
        $this->assertSame((string) strlen($this->pdf), $res->headers->get('Content-Length'));
        $this->assertSame('bytes', $res->headers->get('Accept-Ranges'));
        $this->assertSame(hash('sha256', $this->pdf), $res->headers->get('X-Content-SHA256'));
        $this->assertSame(1, $exam->refresh()->download_count);
    }

    public function test_download_resumes_with_range_and_does_not_count_twice(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $exam = $this->exam();

        $res = $this->get('/api/v1/files/exam/'.$exam->id, ['Range' => 'bytes=100-']);
        $res->assertStatus(206);
        $this->assertSame(substr($this->pdf, 100), $res->streamedContent());
        $len = strlen($this->pdf);
        $this->assertSame('bytes 100-'.($len - 1).'/'.$len, $res->headers->get('Content-Range'));
        $this->assertSame(0, $exam->refresh()->download_count);
    }

    public function test_bad_range_gets_416(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $this->get('/api/v1/files/exam/'.$this->exam()->id, ['Range' => 'bytes=999999-'])->assertStatus(416);
    }

    public function test_premium_file_is_refused_without_premium(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $this->getJson('/api/v1/files/exam/'.$this->exam(['is_premium' => true])->id)
            ->assertStatus(402)->assertJsonPath('code', 'premium_required');
    }

    public function test_premium_file_downloads_with_active_premium(): void
    {
        Sanctum::actingAs(User::factory()->student()->create(['premium_until' => now()->addMonth()]));
        $this->get('/api/v1/files/exam/'.$this->exam(['is_premium' => true])->id)->assertOk();
    }

    public function test_expired_premium_is_refused(): void
    {
        Sanctum::actingAs(User::factory()->student()->create(['premium_until' => now()->subMinute()]));
        $this->getJson('/api/v1/files/exam/'.$this->exam(['is_premium' => true])->id)->assertStatus(402);
    }

    public function test_textbook_download(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $book = Textbook::factory()->create(['file_path' => 'textbooks/b.pdf']);
        $this->get('/api/v1/files/textbook/'.$book->id)->assertOk();
    }

    public function test_unknown_type_is_404(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        $this->getJson('/api/v1/files/secret/1')->assertNotFound();
    }

    public function test_maintenance_mode_stops_downloads(): void
    {
        Sanctum::actingAs(User::factory()->student()->create());
        app(Settings::class)->set(['maintenance' => '1']);
        $this->getJson('/api/v1/files/exam/'.$this->exam()->id)
            ->assertStatus(503)->assertJsonPath('code', 'maintenance');
    }

    public function test_a_download_does_not_change_the_subject_list(): void
    {
        $exam = $this->exam();
        $url = '/api/v1/subjects/'.$exam->subject_id;
        $etag = $this->getJson($url)->headers->get('ETag');

        $this->travel(5)->minutes();
        Sanctum::actingAs(User::factory()->student()->create());
        $this->get('/api/v1/files/exam/'.$exam->id)->assertOk();

        $this->assertSame(1, $exam->refresh()->download_count);
        $this->getJson($url, ['If-None-Match' => $etag])->assertStatus(304);
    }

    private function solved(array $attrs = []): Exam
    {
        Storage::disk('content')->put('solutions/s.pdf', '%PDF-1.4 solved');

        return $this->exam(array_merge(['solution_path' => 'solutions/s.pdf'], $attrs));
    }

    public function test_solutions_have_their_own_premium_switch_and_download_count(): void
    {
        $exam = $this->solved();
        Sanctum::actingAs(User::factory()->student()->create());
        $this->get('/api/v1/files/exam/'.$exam->id)->assertOk();
        $this->getJson('/api/v1/files/solution/'.$exam->id)->assertStatus(402)->assertJsonPath('code', 'premium_required');

        Sanctum::actingAs(User::factory()->student()->create(['premium_until' => now()->addMonth()]));
        $res = $this->get('/api/v1/files/solution/'.$exam->id)->assertOk();
        $this->assertSame('%PDF-1.4 solved', $res->streamedContent());
        $this->assertSame(hash('sha256', '%PDF-1.4 solved'), $res->headers->get('X-Content-SHA256'));

        $exam->refresh();
        $this->assertSame([1, 1], [$exam->download_count, $exam->solution_download_count]);
    }

    public function test_free_solutions_of_a_premium_exam_open_without_premium(): void
    {
        $exam = $this->solved(['is_premium' => true, 'solution_is_premium' => false]);
        Sanctum::actingAs(User::factory()->student()->create());
        $this->get('/api/v1/files/solution/'.$exam->id)->assertOk();
        $this->getJson('/api/v1/files/exam/'.$exam->id)->assertStatus(402);
    }

    public function test_an_exam_without_solutions_is_404(): void
    {
        Sanctum::actingAs(User::factory()->student()->create(['premium_until' => now()->addMonth()]));
        $this->getJson('/api/v1/files/solution/'.$this->exam()->id)->assertNotFound();
    }

    public function test_solutions_stop_with_their_own_switch_only(): void
    {
        $exam = $this->solved(['solution_is_premium' => false]);
        Sanctum::actingAs(User::factory()->student()->create());
        // The papers can be off while the quizzes and their solutions stay.
        app(Features::class)->set(['exams' => false]);
        $this->get('/api/v1/files/solution/'.$exam->id)->assertOk();
        app(Features::class)->set(['solutions' => false]);
        $this->getJson('/api/v1/files/solution/'.$exam->id)->assertStatus(403)->assertJsonPath('code', 'feature_off');
    }
}
