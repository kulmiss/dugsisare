<?php

namespace Tests\Feature\Api;

use App\Models\Exam;
use App\Models\Grade;
use App\Models\Quiz;
use App\Models\Subject;
use App\Models\Textbook;
use App\Support\Access;
use App\Support\Features;
use App\Support\Settings;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class CatalogTest extends TestCase
{
    use RefreshDatabase;

    public function test_catalog_lists_only_subjects_with_content_in_admin_order(): void
    {
        $g = Grade::factory()->create();
        $bio = Subject::factory()->for($g)->create(['name' => 'Biology', 'sort_order' => 2, 'icon' => 'biology']);
        $math = Subject::factory()->for($g)->create(['name' => 'Mathematics', 'sort_order' => 1, 'icon' => 'math']);
        Subject::factory()->for($g)->create(['name' => 'Empty', 'sort_order' => 0]);
        $hiddenQuizOnly = Subject::factory()->for($g)->create(['name' => 'Draft quiz only']);
        Quiz::factory()->for($hiddenQuizOnly)->create(); // needs review => hidden

        Exam::factory()->for($math)->count(2)->sequence(['year' => 2023], ['year' => 2022])->create();
        Textbook::factory()->for($bio)->create();

        $res = $this->getJson('/api/v1/catalog')->assertOk();

        $subjects = $res->json('grades.0.subjects');
        $this->assertSame(['Mathematics', 'Biology'], array_column($subjects, 'name'));
        $this->assertSame(2, $subjects[0]['exam_count']);
        $this->assertSame(1, $subjects[1]['book_count']);
        $this->assertSame('math', $subjects[0]['icon']);
        $this->assertSame('Grade 12', $res->json('grades.0.name'));
    }

    public function test_unchanged_lists_answer_304_with_no_body(): void
    {
        $s = Subject::factory()->create();
        Exam::factory()->for($s)->create();
        foreach (['/api/v1/config', '/api/v1/catalog', "/api/v1/subjects/{$s->id}"] as $url) {
            $first = $this->getJson($url)->assertOk();
            $etag = $first->headers->get('ETag');
            $this->assertNotEmpty($etag, $url);

            $again = $this->getJson($url, ['If-None-Match' => $etag])->assertStatus(304);
            $this->assertSame('', $again->getContent());
        }

        // A change gives a new ETag and the full answer.
        $etag = $this->getJson('/api/v1/catalog')->headers->get('ETag');
        Exam::factory()->for($s)->create(['year' => 1999]);
        $this->getJson('/api/v1/catalog', ['If-None-Match' => $etag])->assertOk()
            ->assertJsonPath('grades.0.subjects.0.exam_count', 2);
    }

    public function test_subject_detail_lists_exams_newest_first(): void
    {
        $s = Subject::factory()->create(['name' => 'Physics']);
        Exam::factory()->for($s)->create(['year' => 2021]);
        Exam::factory()->for($s)->create(['year' => 2023, 'is_premium' => true]);
        Exam::factory()->for($s)->create(['year' => 2024, 'created_at' => now()->subDays(10)]);

        $exams = $this->getJson("/api/v1/subjects/{$s->id}")->assertOk()->json('exams');

        $this->assertSame([2024, 2023, 2021], array_column($exams, 'year'));
        $this->assertTrue($exams[1]['is_premium']);
        $this->assertFalse($exams[0]['is_new']);
        $this->assertTrue($exams[1]['is_new']);
        $this->assertSame('Physics 2024', $exams[0]['title']);
        $this->assertArrayHasKey('size', $exams[0]);
        $this->assertArrayHasKey('sha256', $exams[0]);
        $this->assertArrayNotHasKey('file_path', $exams[0]);
    }

    public function test_an_exam_carries_its_quiz_and_older_apps_see_no_quizzes(): void
    {
        $s = Subject::factory()->create(['name' => 'Physics']);
        $paper = Exam::factory()->for($s)->create(['year' => 2024]);
        $live = Quiz::factory()->for($s)->approved()->create(['exam_id' => $paper->id, 'time_limit_minutes' => 90]);
        $live->questions()->create(['number' => 1, 'prompt' => 'Q', 'topic' => 'Waves', 'options' => ['a', 'b'], 'correct_index' => 0]);
        $hidden = Exam::factory()->for($s)->create(['year' => 2023]);
        Quiz::factory()->for($s)->create(['exam_id' => $hidden->id]);
        $noPdf = Exam::factory()->for($s)->create(['year' => 2022, 'file_path' => null]);
        Quiz::factory()->for($s)->approved()->create(['exam_id' => $noPdf->id]);
        Exam::factory()->for($s)->create(['year' => 2021, 'file_path' => null]); // nothing to open
        Quiz::factory()->for($s)->approved()->create(['exam_id' => null]); // from before quizzes were exams

        $data = $this->getJson("/api/v1/subjects/{$s->id}")->assertOk()->json();
        $this->assertSame([], $data['quizzes']);
        $this->assertSame([2024, 2023], array_column($data['exams'], 'year'));
        $this->assertSame(['id' => $live->id, 'is_premium' => false, 'question_count' => 1, 'time_limit_minutes' => 90, 'size' => 1024], $data['exams'][0]['quiz']);
        $this->assertNull($data['exams'][1]['quiz']);
        $this->assertSame([2022], array_column($data['quiz_only_exams'], 'year'));
        $this->assertSame([['name' => 'Waves', 'question_count' => 1]], $data['topics']);
        $this->getJson('/api/v1/catalog')->assertJsonPath('grades.0.subjects.0.exam_count', 2)
            ->assertJsonPath('grades.0.subjects.0.all_exam_count', 3)->assertJsonPath('grades.0.subjects.0.quiz_count', 2);

        // Papers off: the quizzes stay.
        app(Features::class)->set(['exams' => false, 'topics' => false]);
        $data = $this->getJson("/api/v1/subjects/{$s->id}")->json();
        $this->assertSame([], $data['exams']);
        $this->assertSame([2024, 2022], array_column($data['quiz_only_exams'], 'year'));
        $this->assertSame([], $data['topics']);
        $this->getJson('/api/v1/catalog')->assertJsonPath('grades.0.subjects.0.all_exam_count', 2);
    }

    public function test_lists_say_free_or_premium_as_the_features_page_decides(): void
    {
        $s = Subject::factory()->create();
        Exam::factory()->for($s)->create(['is_premium' => true, 'solution_path' => 'solutions/x.pdf']);
        Textbook::factory()->for($s)->create(['is_premium' => false]);
        $get = fn () => $this->getJson("/api/v1/subjects/{$s->id}")->json();
        $this->assertSame([true, true, false], [$get()['exams'][0]['is_premium'], $get()['exams'][0]['solution']['is_premium'], $get()['textbooks'][0]['is_premium']]);

        app(Access::class)->set(['exams' => 'free', 'solutions' => 'free', 'textbooks' => 'premium', 'topics' => 'choose', 'hack' => 'free']);
        $this->assertSame([false, false, true], [$get()['exams'][0]['is_premium'], $get()['exams'][0]['solution']['is_premium'], $get()['textbooks'][0]['is_premium']]);
        $access = $this->getJson('/api/v1/config')->json('access');
        $this->assertSame('premium', $access['topics']); // topics cannot be set one by one
        $this->assertArrayNotHasKey('hack', $access);
    }

    public function test_app_config_has_prices_switches_and_support(): void
    {
        app(Settings::class)->set(['announcement' => 'Hello', 'min_app_version' => '1.1.0', 'price_yearly' => '9']);

        $this->getJson('/api/v1/config')->assertOk()
            ->assertJsonPath('announcement', 'Hello')
            ->assertJsonPath('min_app_version', '1.1.0')
            ->assertJsonPath('maintenance', false)
            ->assertJsonPath('prices.monthly', '1.00')
            ->assertJsonPath('prices.season', '2.50')->assertJsonPath('free_questions', 10)
            ->assertJsonPath('prices.yearly', '9.00')
            ->assertJsonPath('prices.currency', 'USD');
    }

    public function test_an_etag_renamed_by_apache_compression_still_gets_a_304(): void
    {
        $etag = $this->getJson('/api/v1/config')->headers->get('ETag');
        $this->getJson('/api/v1/config', ['If-None-Match' => substr($etag, 0, -1).'-gzip"'])->assertStatus(304);
    }

    public function test_an_exam_carries_its_solutions_and_everything_older_apps_read_stays_the_same(): void
    {
        Storage::fake('content');
        Storage::disk('content')->put('solutions/s.pdf', '%PDF-1.4 solved');
        $s = Subject::factory()->create(['name' => 'Physics']);
        Exam::factory()->for($s)->create(['year' => 2023, 'solution_path' => 'solutions/s.pdf']);
        Exam::factory()->for($s)->create(['year' => 2022]);

        $exams = $this->getJson("/api/v1/subjects/{$s->id}")->assertOk()->json('exams');
        $this->assertSame(
            ['title' => 'Physics 2023 solutions', 'is_premium' => true, 'is_new' => true, 'size' => 15, 'sha256' => hash('sha256', '%PDF-1.4 solved')],
            $exams[0]['solution'],
        );
        $this->assertNull($exams[1]['solution']);
        // Older apps print the paper number, so they still get one.
        $this->assertSame([1, 1], array_column($exams, 'paper'));
        // The exam itself: same keys, same free/Premium, and no extra exam in the list.
        $this->assertCount(2, $exams);
        $this->assertFalse($exams[0]['is_premium']);
        $this->assertSame(['id', 'title', 'year', 'paper', 'is_premium', 'is_new', 'size', 'sha256', 'updated_at', 'solution', 'quiz'], array_keys($exams[0]));

        app(Features::class)->set(['solutions' => false]);
        $this->assertNull($this->getJson("/api/v1/subjects/{$s->id}")->json('exams.0.solution'));
    }
}
