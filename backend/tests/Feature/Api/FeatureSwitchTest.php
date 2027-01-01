<?php

namespace Tests\Feature\Api;

use App\Filament\Pages\FeatureSwitches;
use App\Models\Device;
use App\Models\Exam;
use App\Models\Grade;
use App\Models\Quiz;
use App\Models\QuizQuestion;
use App\Models\Subject;
use App\Models\Textbook;
use App\Models\User;
use App\Support\Access;
use App\Support\Features;
use App\Support\Settings;
use Filament\Facades\Filament;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Livewire\Livewire;
use Tests\TestCase;

class FeatureSwitchTest extends TestCase
{
    use RefreshDatabase;

    private function off(string ...$keys): void
    {
        app(Features::class)->set(array_fill_keys($keys, false));
    }

    public function test_everything_is_on_by_default_and_sent_in_config(): void
    {
        $features = $this->getJson('/api/v1/config')->assertOk()->json('features');
        $this->assertSame(array_keys(Features::ALL), array_keys($features));
        $this->assertNotContains(false, $features);
    }

    public function test_admin_page_lists_every_feature_once(): void
    {
        $listed = array_merge(...array_values(FeatureSwitches::GROUPS));
        $this->assertEqualsCanonicalizing(array_keys(Features::ALL), $listed);
        $this->assertSame(count($listed), count(array_unique($listed)));
    }

    public function test_switches_are_saved_and_unknown_keys_ignored(): void
    {
        app(Features::class)->set(['quizzes' => false, 'hack' => false]);
        $all = app(Features::class)->all();
        $this->assertFalse($all['quizzes']);
        $this->assertTrue($all['exams']);
        $this->assertArrayNotHasKey('hack', $all);
        $this->getJson('/api/v1/config')->assertJsonPath('features.quizzes', false);
    }

    public function test_switched_off_content_is_hidden_from_lists(): void
    {
        $s = Subject::factory()->create();
        Exam::factory()->for($s)->create();
        Textbook::factory()->for($s)->create();
        Quiz::factory()->approved()->for($s)->create();
        $this->off('exams', 'quizzes');

        $this->getJson('/api/v1/catalog')
            ->assertJsonPath('grades.0.subjects.0.exam_count', 0)
            ->assertJsonPath('grades.0.subjects.0.book_count', 1)
            ->assertJsonPath('grades.0.subjects.0.quiz_count', 0);
        $this->getJson("/api/v1/subjects/{$s->id}")
            ->assertJsonCount(0, 'exams')->assertJsonCount(1, 'textbooks')->assertJsonCount(0, 'quizzes');
    }

    public function test_a_subject_with_only_switched_off_content_is_hidden(): void
    {
        $s = Subject::factory()->create();
        Exam::factory()->for($s)->create();
        $this->getJson('/api/v1/catalog')->assertJsonCount(1, 'grades.0.subjects');
        $this->off('exams');
        $this->getJson('/api/v1/catalog')->assertJsonCount(0, 'grades'); // and its grade with it
        Textbook::factory()->for(Subject::factory()->for($s->grade))->create();
        $this->getJson('/api/v1/catalog')->assertJsonCount(1, 'grades.0.subjects');
    }

    public function test_server_refuses_switched_off_features(): void
    {
        Storage::fake('content');
        Storage::disk('content')->put('exams/a.pdf', '%PDF');
        Storage::disk('content')->put('books/b.pdf', '%PDF');
        $exam = Exam::factory()->create(['file_path' => 'exams/a.pdf']);
        $book = Textbook::factory()->create(['file_path' => 'books/b.pdf']);
        $quiz = Quiz::factory()->approved()->create();
        QuizQuestion::create(['quiz_id' => $quiz->id, 'prompt' => 'Q', 'options' => ['a', 'b'], 'correct_index' => 0]);
        Sanctum::actingAs(User::factory()->student()->create(['premium_until' => now()->addMonth()]));
        $attempt = ['client_id' => (string) Str::uuid(), 'quiz_id' => $quiz->id, 'mode' => 'exam', 'answers' => []];

        $this->getJson("/api/v1/files/exam/{$exam->id}")->assertOk();
        $this->off('exams');
        $this->getJson("/api/v1/files/exam/{$exam->id}")->assertStatus(403)->assertJsonPath('code', 'feature_off');
        $this->getJson("/api/v1/files/textbook/{$book->id}")->assertOk();
        $this->off('downloads');
        $this->getJson("/api/v1/files/textbook/{$book->id}")->assertStatus(403)->assertJsonPath('code', 'feature_off');

        $this->off('quizzes');
        $this->getJson("/api/v1/quizzes/{$quiz->id}")->assertStatus(403);
        $this->postJson('/api/v1/attempts', $attempt)->assertStatus(403);

        $this->off('progress', 'study_plan', 'premium_purchase');
        $this->getJson('/api/v1/progress')->assertOk(); // streaks still need it
        $this->off('streaks');
        $this->getJson('/api/v1/progress')->assertStatus(403);
        $this->getJson('/api/v1/study-plan')->assertStatus(403);
        $this->putJson('/api/v1/study-plan', ['daily_goal' => 10])->assertStatus(403);
        $this->postJson('/api/v1/payments', ['plan' => 'monthly', 'phone' => '612345678'])->assertStatus(403);
    }

    public function test_countdown_switched_off_hides_the_exam_date(): void
    {
        $this->travelTo('2027-01-10');
        $g = Grade::factory()->create(['exam_date' => '2027-05-20']);
        Exam::factory()->for(Subject::factory()->for($g))->create();
        $this->getJson('/api/v1/config')->assertJsonPath('exam.date', '2027-05-20');
        $this->getJson('/api/v1/catalog')->assertJsonPath('grades.0.exam_date', '2027-05-20');
        $this->off('exam_countdown');
        $this->getJson('/api/v1/catalog')->assertJsonPath('grades.0.exam_date', null);
        $this->getJson('/api/v1/config')->assertJsonPath('exam.date', null)->assertJsonPath('exam.days_left', null);
    }

    public function test_switched_off_notifications_are_not_sent(): void
    {
        $key = openssl_pkey_new(['private_key_bits' => 2048]);
        openssl_pkey_export($key, $pem);
        $file = tempnam(sys_get_temp_dir(), 'fb');
        file_put_contents($file, json_encode(['project_id' => 'p', 'client_email' => 'a@p.iam.gserviceaccount.com', 'private_key' => $pem]));
        config(['services.firebase.credentials' => $file]);
        Http::fake(['oauth2.googleapis.com/*' => Http::response(['access_token' => 'x']), 'fcm.googleapis.com/*' => Http::response(['name' => 'm'])]);

        $u = User::factory()->student()->create(['reminder_time' => '00:00']);
        Device::create(['user_id' => $u->id, 'device_uuid' => 'd', 'push_token' => 't']);
        $this->off('notify_daily_reminder', 'notify_new_content', 'notify_new_quizzes');
        app(Settings::class)->set(['push_content_since' => now()->subHour()->toIso8601String()]);
        Exam::factory()->create();
        Quiz::factory()->approved()->create();

        $this->artisan('dugsi:study-reminders');
        $this->artisan('dugsi:push-new-content');
        Http::assertNothingSent();
        unlink($file);
    }

    public function test_admin_turns_features_off_and_on(): void
    {
        $admin = User::factory()->admin()->create();
        $this->actingAs($admin);
        Filament::setCurrentPanel(Filament::getPanel('admin'));
        $this->get('/admin/features')->assertOk()->assertSee('Study plan');

        Livewire::test(FeatureSwitches::class)
            ->assertSchemaStateSet(['quizzes' => true])
            ->fillForm(['quizzes' => false, 'share_app' => false])
            ->call('save')
            ->assertNotified('Saved');
        $all = app(Features::class)->all();
        $this->assertFalse($all['quizzes']);
        $this->assertFalse($all['share_app']);
        $this->assertTrue($all['exams']);
    }

    public function test_admin_makes_sections_free_or_premium(): void
    {
        $this->actingAs(User::factory()->admin()->create());
        Filament::setCurrentPanel(Filament::getPanel('admin'));
        Livewire::test(FeatureSwitches::class)
            ->assertSchemaStateSet(['access.exams' => 'choose', 'access.topics' => 'premium', 'free_questions' => 10])
            ->fillForm(['access.exams' => 'premium', 'access.topics' => 'free', 'free_questions' => 5, 'mistakes' => false])
            ->call('save')->assertHasNoFormErrors();
        $access = app(Access::class)->all();
        $this->assertSame(['premium', 'free', 'premium'], [$access['exams'], $access['topics'], $access['mistakes']]);
        $this->assertSame(5, app(Settings::class)->fresh()->freeQuestions());
        $this->assertFalse(app(Features::class)->on('mistakes'));
    }
}
