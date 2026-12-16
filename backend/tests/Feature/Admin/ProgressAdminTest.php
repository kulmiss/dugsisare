<?php

namespace Tests\Feature\Admin;

use App\Filament\Pages\AppSettings;
use App\Filament\Pages\SendNotification;
use App\Filament\Resources\Users\Schemas\UserForm;
use App\Models\QuizAttempt;
use App\Models\Subject;
use App\Models\User;
use App\Support\Settings;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Livewire\Livewire;

class ProgressAdminTest extends AdminTestCase
{
    public function test_admin_sets_and_clears_the_national_exam_date(): void
    {
        Livewire::test(AppSettings::class)->fillForm(['exam_date' => '2027-05-20'])->call('save')->assertHasNoFormErrors();
        $this->assertSame('2027-05-20', app(Settings::class)->fresh()->get('exam_date'));

        Livewire::test(AppSettings::class)->assertSchemaStateSet(['exam_date' => '2027-05-20'])
            ->fillForm(['exam_date' => null])->call('save');
        $this->assertNull(app(Settings::class)->fresh()->get('exam_date'));
    }

    public function test_student_summary_shows_average_weak_subjects_and_streak(): void
    {
        $student = User::factory()->student()->create();
        $math = Subject::factory()->create(['name' => 'Mathematics']);
        $bio = Subject::factory()->create(['name' => 'Biology']);
        foreach ([[$math, 1, 10], [$bio, 9, 10]] as [$s, $c, $t]) {
            QuizAttempt::create(['user_id' => $student->id, 'subject_id' => $s->id, 'client_id' => Str::uuid(), 'quiz_title' => 'x',
                'mode' => 'exam', 'correct' => $c, 'total' => $t, 'completed_at' => now()]);
        }

        $s = UserForm::summary($student);
        $this->assertSame('50%', $s['average']);
        $this->assertSame('2', $s['quizzes']);
        $this->assertSame('1 wk (best 1)', $s['streak']);
        $this->assertSame('Mathematics', $s['weak']);

        $this->get("/admin/users/{$student->id}/edit")->assertOk()->assertSee('Weak subjects')->assertSee('Mathematics');
        $this->get('/admin/users')->assertOk()->assertSee('Avg score')->assertSee('50%');
    }

    public function test_send_notification_page_without_firebase_explains_what_to_do(): void
    {
        Http::fake();
        config(['services.firebase.credentials' => null]);
        $this->get('/admin/send-notification')->assertOk()->assertSee('FIREBASE_CREDENTIALS');
        Livewire::test(SendNotification::class)->fillForm(['title' => 'Hi', 'body' => 'Exams soon'])->call('send')->assertNotified('Push is not set up yet');
        Http::assertNothingSent();
    }

    public function test_admin_sends_a_custom_message_to_all_students(): void
    {
        $key = openssl_pkey_new(['private_key_bits' => 2048]);
        openssl_pkey_export($key, $pem);
        $file = tempnam(sys_get_temp_dir(), 'fb');
        file_put_contents($file, json_encode(['project_id' => 'p', 'client_email' => 'a@p.iam.gserviceaccount.com', 'private_key' => $pem]));
        config(['services.firebase.credentials' => $file]);
        Http::fake([
            'oauth2.googleapis.com/*' => Http::response(['access_token' => 'x']),
            'fcm.googleapis.com/*' => Http::response(['name' => 'm']),
        ]);

        Livewire::test(SendNotification::class)->fillForm(['title' => '', 'body' => ''])->call('send')->assertHasFormErrors(['title', 'body']);
        Livewire::test(SendNotification::class)->fillForm(['title' => 'Exam timetable', 'body' => 'It is out now.'])->call('send')
            ->assertHasNoFormErrors()->assertNotified('Sent to all students');

        Http::assertSent(fn ($r) => str_contains($r->url(), 'fcm.googleapis.com')
            && $r['message']['topic'] === 'announcements'
            && $r['message']['notification'] === ['title' => 'Exam timetable', 'body' => 'It is out now.']);
        unlink($file);
    }
}
