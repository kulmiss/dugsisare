<?php

namespace Tests\Feature\Push;

use App\Models\Device;
use App\Models\Exam;
use App\Models\Grade;
use App\Models\GroupMessage;
use App\Models\Quiz;
use App\Models\SentNotification;
use App\Models\Subject;
use App\Models\Textbook;
use App\Services\Google\GoogleKeyProvider;
use App\Services\Push\FcmClient;
use App\Support\Features;
use App\Support\Settings;
use Illuminate\Console\Scheduling\Schedule;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use Laravel\Sanctum\Sanctum;
use Tests\Support\FakeGoogle;

class PushCommandsTest extends PushTestCase
{
    public function test_without_firebase_nothing_is_sent_and_nothing_breaks(): void
    {
        Http::fake();
        config(['services.firebase.credentials' => null]);
        $this->studentWithPhone(['reminder_time' => '00:00']);
        $this->artisan('dugsi:study-reminders')->assertSuccessful();
        $this->artisan('dugsi:streak-warnings')->assertSuccessful();
        $this->artisan('dugsi:push-new-content')->assertSuccessful();
        Http::assertNothingSent();
        $this->assertFalse(app(FcmClient::class)->isConfigured());
    }

    public function test_daily_reminder_goes_out_at_the_students_time_once(): void
    {
        $this->fakeFirebase();
        $u = $this->studentWithPhone(['reminder_time' => '19:00']);

        $this->travelTo($this->at('2026-12-16 18:59'));
        $this->artisan('dugsi:study-reminders');
        $this->assertSame([], $this->sentMessages());

        $this->travelTo($this->at('2026-12-16 19:00'));
        $this->artisan('dugsi:study-reminders');
        $this->artisan('dugsi:study-reminders');
        $sent = $this->sentMessages();
        $this->assertCount(1, $sent);
        $this->assertSame('tok', $sent[0]['token']);
        $this->assertSame('Time to study', $sent[0]['notification']['title']);
        $this->assertSame('daily_reminder', $sent[0]['data']['type']);
        $this->assertAuthorizedFcmCall();
        $this->assertSame('2026-12-16', $u->fresh()->reminded_on->toDateString());

        $this->travelTo($this->at('2026-12-17 19:05'));
        $this->artisan('dugsi:study-reminders');
        $this->assertCount(2, $this->sentMessages());
    }

    public function test_moving_the_reminder_earlier_after_today_s_reminder_does_not_send_a_second_one(): void
    {
        $this->fakeFirebase();
        $u = $this->studentWithPhone(['reminder_time' => '19:00']);
        $this->travelTo($this->at('2026-12-16 19:00'));
        $this->artisan('dugsi:study-reminders');
        $this->assertCount(1, $this->sentMessages());

        // 20:00: the student moves tomorrow's reminder to the morning.
        $this->travelTo($this->at('2026-12-16 20:00'));
        Sanctum::actingAs($u);
        $this->putJson('/api/v1/notifications', ['reminder_time' => '07:00'])->assertOk();
        $this->artisan('dugsi:study-reminders');
        $this->assertCount(1, $this->sentMessages());

        $this->travelTo($this->at('2026-12-17 07:00'));
        $this->artisan('dugsi:study-reminders');
        $this->assertCount(2, $this->sentMessages());
    }

    public function test_moving_the_reminder_later_today_sends_it_again_at_the_new_time(): void
    {
        $this->fakeFirebase();
        $u = $this->studentWithPhone(['reminder_time' => '07:00']);
        $this->travelTo($this->at('2026-12-16 07:00'));
        $this->artisan('dugsi:study-reminders');

        $this->travelTo($this->at('2026-12-16 12:00'));
        Sanctum::actingAs($u);
        $this->putJson('/api/v1/notifications', ['reminder_time' => '19:00'])->assertOk();
        $this->artisan('dugsi:study-reminders');
        $this->assertCount(1, $this->sentMessages());

        $this->travelTo($this->at('2026-12-16 19:00'));
        $this->artisan('dugsi:study-reminders');
        $this->assertCount(2, $this->sentMessages());
    }

    public function test_reminder_text_never_mentions_a_switched_off_feature(): void
    {
        $this->fakeFirebase();
        $this->travelTo($this->at('2026-12-16 20:00'));
        $bodies = [];
        foreach ([[], ['streaks'], ['quizzes']] as $i => $off) {
            app(Features::class)->set(['streaks' => true, 'quizzes' => true]);
            app(Features::class)->set(array_fill_keys($off, false));
            $this->studentWithPhone(['email' => "s$i@example.com"]);
            $this->artisan('dugsi:study-reminders');
            $bodies[] = collect($this->sentMessages())->last()['notification']['body'];
        }
        $this->assertStringContainsString('streak', $bodies[0]);
        $this->assertStringNotContainsString('streak', $bodies[1]);
        $this->assertStringContainsString('quiz', $bodies[1]);
        $this->assertStringNotContainsString('quiz', $bodies[2]);
    }

    public function test_no_reminder_when_turned_off_or_already_studied_today(): void
    {
        $this->fakeFirebase();
        $this->travelTo($this->at('2026-12-16 20:00'));
        $this->studentWithPhone(['notify_daily_reminder' => false]);
        $studied = $this->studentWithPhone();
        $this->attempt($studied, $this->at('2026-12-16 08:00'));
        $this->studentWithPhone(['banned_at' => now()]);

        $this->artisan('dugsi:study-reminders');
        $this->assertSame([], $this->sentMessages());
    }

    public function test_a_token_firebase_no_longer_knows_is_removed(): void
    {
        $this->fakeFirebase(['fcm.googleapis.com/*' => Http::response(['error' => ['status' => 'NOT_FOUND', 'details' => [['errorCode' => 'UNREGISTERED']]]], 404)]);
        $this->travelTo($this->at('2026-12-16 20:00'));
        $u = $this->studentWithPhone();
        $this->artisan('dugsi:study-reminders');
        $this->assertSame([], $u->pushTokens());
        $this->assertSame(1, Device::count());
    }

    public function test_streak_warning_on_friday_for_students_about_to_lose_it(): void
    {
        $this->fakeFirebase();
        $atRisk = $this->studentWithPhone([], 'risk');
        $this->attempt($atRisk, $this->at('2026-12-01 10:00')); // week of 28 Nov
        $this->attempt($atRisk, $this->at('2026-12-08 10:00')); // last week (5-11 Dec)
        $safe = $this->studentWithPhone([], 'safe');
        $this->attempt($safe, $this->at('2026-12-08 10:00'));
        $this->attempt($safe, $this->at('2026-12-14 10:00')); // already active this week
        $off = $this->studentWithPhone(['notify_streak' => false], 'off');
        $this->attempt($off, $this->at('2026-12-08 10:00'));
        $this->studentWithPhone([], 'nostreak');

        $this->travelTo($this->at('2026-12-18 18:00'));
        $this->artisan('dugsi:streak-warnings');
        $this->artisan('dugsi:streak-warnings');

        $sent = $this->sentMessages();
        $this->assertCount(1, $sent);
        $this->assertSame('risk', $sent[0]['token']);
        $this->assertSame('Your 2-week streak ends tonight', $sent[0]['notification']['title']);
        $this->assertSame('streak', $sent[0]['data']['type']);
    }

    public function test_new_content_is_announced_once_per_batch(): void
    {
        $this->fakeFirebase();
        $this->travelTo($this->at('2026-12-16 10:00'));
        $this->artisan('dugsi:push-new-content'); // first run only starts the clock
        $this->assertSame([], $this->sentMessages());

        $this->travelTo($this->at('2026-12-16 10:15'));
        $bio = Subject::factory()->create(['name' => 'Biology']);
        Exam::factory()->count(2)->create(['subject_id' => $bio->id]);
        Textbook::factory()->create(['subject_id' => $bio->id]);
        $quiz = Quiz::factory()->create(['title' => 'Cells', 'subject_id' => $bio->id]);
        $quiz->update(['status' => Quiz::APPROVED]);
        Quiz::factory()->create(); // still in review: never announced
        $this->travelTo($this->at('2026-12-16 10:30'));
        $this->artisan('dugsi:push-new-content');

        $sent = collect($this->sentMessages())->keyBy('topic');
        $files = "new_content_grade_{$bio->grade_id}";
        $quizzes = "new_quizzes_grade_{$bio->grade_id}";
        $this->assertSame('3 new papers and books', $sent[$files]['notification']['title']);
        $this->assertSame('Biology', $sent[$files]['notification']['body']);
        $this->assertSame('New exam quiz', $sent[$quizzes]['notification']['title']);
        $this->assertSame('Cells', $sent[$quizzes]['notification']['body']);
        // The subject and the exam, not the quiz: app versions from before would open it and show raw formulas.
        $this->assertSame((string) $quiz->exam_id, $sent[$quizzes]['data']['exam_id']);
        $this->assertArrayNotHasKey('quiz_id', $sent[$quizzes]['data']);

        $this->travelTo($this->at('2026-12-16 10:45'));
        $this->artisan('dugsi:push-new-content');
        $this->assertCount(2, $this->sentMessages());
    }

    public function test_solutions_added_to_an_old_exam_are_announced_and_corrected_ones_are_not(): void
    {
        $this->fakeFirebase();
        $this->travelTo($this->at('2026-12-16 10:00'));
        $bio = Subject::factory()->create(['name' => 'Biology']);
        [$a, $b] = Exam::factory()->count(2)->sequence(['year' => 2022], ['year' => 2023])->create(['subject_id' => $bio->id]);
        $titles = fn () => array_map(fn ($m) => $m['notification']['title'].': '.$m['notification']['body'], $this->sentMessages());
        $run = function (string $time) {
            $this->travelTo($this->at("2026-12-16 $time"));
            $this->artisan('dugsi:push-new-content');
            $this->travel(5)->minutes();
        };
        $run('10:10');

        $a->update(['solution_path' => 'solutions/a.pdf']);
        $run('10:25');
        $this->assertSame(['New solved exam: Biology 2022'], $titles());

        $a->update(['solution_path' => 'solutions/a-corrected.pdf']);
        $run('10:40');
        $this->assertCount(1, $titles());

        // Together with its paper: one new paper, not two pieces of news.
        Exam::factory()->create(['subject_id' => $bio->id, 'year' => 2024, 'solution_path' => 'solutions/c.pdf']);
        $run('10:55');
        $this->assertSame('New exam paper: Biology 2024', $titles()[1]);

        $b->update(['solution_path' => 'solutions/b.pdf']);
        Textbook::factory()->create(['subject_id' => $bio->id]);
        $run('11:10');
        $this->assertSame('2 new papers, solutions and books: Biology', $titles()[2]);
        $this->assertCount(3, $titles());
    }

    public function test_new_content_is_announced_later_when_firebase_was_down(): void
    {
        $up = false;
        $this->fakeFirebase(['fcm.googleapis.com/*' => function () use (&$up) {
            return $up ? Http::response(['name' => 'ok']) : Http::response(['error' => ['status' => 'UNAVAILABLE']], 503);
        }]);
        $this->travelTo($this->at('2026-12-16 10:00'));
        $this->artisan('dugsi:push-new-content');
        $this->travelTo($this->at('2026-12-16 10:10'));
        Textbook::factory()->create();
        $this->travelTo($this->at('2026-12-16 10:15'));
        $this->artisan('dugsi:push-new-content');
        $this->assertSame(0, SentNotification::count());

        $up = true;
        $this->travelTo($this->at('2026-12-16 10:30'));
        $this->artisan('dugsi:push-new-content');
        $this->assertSame(['New textbook'], SentNotification::pluck('title')->all());

        $this->travelTo($this->at('2026-12-16 10:45'));
        $this->artisan('dugsi:push-new-content');
        $this->assertSame(1, SentNotification::count());
    }

    public function test_content_is_no_longer_new_after_a_day_without_firebase(): void
    {
        $this->fakeFirebase(['fcm.googleapis.com/*' => Http::response([], 503)]);
        $this->travelTo($this->at('2026-12-16 10:00'));
        $this->artisan('dugsi:push-new-content');
        $this->travelTo($this->at('2026-12-16 10:10'));
        Textbook::factory()->create();
        $this->travelTo($this->at('2026-12-17 10:15'));
        $this->artisan('dugsi:push-new-content');
        $this->assertTrue(now()->equalTo(app(Settings::class)->fresh()->get('push_content_since')));
    }

    public function test_a_new_token_saved_while_the_old_one_is_refused_is_kept(): void
    {
        $this->travelTo($this->at('2026-12-16 20:00'));
        $u = $this->studentWithPhone();
        $this->fakeFirebase(['fcm.googleapis.com/*' => function () {
            // The phone reports its new token while Firebase is still answering about the old one.
            Device::query()->update(['push_token' => 'new']);

            return Http::response(['error' => ['status' => 'NOT_FOUND']], 404);
        }]);
        $this->artisan('dugsi:study-reminders');
        $this->assertSame(['new'], $u->pushTokens());
    }

    public function test_each_grade_hears_only_about_its_own_papers_and_a_hidden_grade_about_nothing(): void
    {
        $this->fakeFirebase();
        app(Settings::class)->set(['push_content_since' => now()->subHour()->toIso8601String()]);
        [$g8, $g12, $hidden] = [
            Grade::factory()->create(['name' => 'Grade 8']), Grade::factory()->create(), Grade::factory()->create(['name' => 'X', 'is_active' => false]),
        ];
        foreach ([[$g8, 1], [$g12, 2], [$hidden, 1]] as [$g, $n]) {
            Textbook::factory()->count($n)->create(['subject_id' => Subject::factory()->create(['grade_id' => $g->id])->id]);
        }
        $this->artisan('dugsi:push-new-content')->assertSuccessful();

        $titles = collect($this->sentMessages())->pluck('notification.title', 'topic')->all();
        $this->assertEquals([
            "new_content_grade_{$g8->id}" => 'New textbook',
            "new_content_grade_{$g12->id}" => '2 new papers and books',
        ], $titles);
    }

    public function test_first_run_never_announces_old_content(): void
    {
        $this->fakeFirebase();
        Exam::factory()->count(3)->create();
        $this->artisan('dugsi:push-new-content');
        $this->assertSame([], $this->sentMessages());
        $this->assertNotNull(app(Settings::class)->fresh()->get('push_content_since'));
    }

    public function test_approving_a_quiz_sets_approved_at_once(): void
    {
        $quiz = Quiz::factory()->create();
        $this->assertNull($quiz->approved_at);
        $quiz->update(['status' => Quiz::APPROVED]);
        $first = $quiz->fresh()->approved_at;
        $this->assertNotNull($first);
        $this->travel(1)->days();
        $quiz->update(['title' => 'Renamed']);
        $this->assertTrue($first->equalTo($quiz->fresh()->approved_at));
    }

    public function test_firebase_sign_in_uses_a_signed_jwt(): void
    {
        $this->fakeFirebase();
        $this->studentWithPhone();
        $this->travelTo($this->at('2026-12-16 20:00'));
        $this->artisan('dugsi:study-reminders');
        Http::assertSent(function (Request $r) {
            if (! str_contains($r->url(), 'oauth2.googleapis.com')) {
                return false;
            }
            [$h, $claims] = array_map(fn ($p) => json_decode(base64_decode(strtr($p, '-_', '+/')), true), array_slice(explode('.', $r['assertion']), 0, 2));

            return $r['grant_type'] === 'urn:ietf:params:oauth:grant-type:jwt-bearer'
                && $h['alg'] === 'RS256'
                && $claims['scope'] === FcmClient::SCOPE
                && $claims['iss'] === 'push@dugsi-test.iam.gserviceaccount.com';
        });
    }

    public function test_a_student_who_joins_in_the_evening_gets_the_first_reminder_the_next_day(): void
    {
        $this->fakeFirebase();
        $google = new FakeGoogle;
        $this->app->instance(GoogleKeyProvider::class, $google);
        config(['services.google.client_ids' => [FakeGoogle::CLIENT_ID]]);

        $this->travelTo($this->at('2026-12-16 21:00'));
        $this->postJson('/api/v1/auth/google', ['id_token' => $google->token([]), 'device_id' => 'd'])->assertOk();
        Device::query()->update(['push_token' => 'tok']);
        $this->artisan('dugsi:study-reminders');
        $this->assertSame([], $this->sentMessages());

        $this->travelTo($this->at('2026-12-17 19:00'));
        $this->artisan('dugsi:study-reminders');
        $this->assertCount(1, $this->sentMessages());
    }

    public function test_turning_reminders_on_after_the_time_waits_for_tomorrow(): void
    {
        $this->fakeFirebase();
        $u = $this->studentWithPhone(['notify_daily_reminder' => false, 'reminder_time' => '19:00']);
        Sanctum::actingAs($u);

        $this->travelTo($this->at('2026-12-16 21:00'));
        $this->putJson('/api/v1/notifications', ['daily_reminder' => true])->assertOk();
        $this->artisan('dugsi:study-reminders');
        $this->assertSame([], $this->sentMessages());

        $this->travelTo($this->at('2026-12-17 19:00'));
        $this->artisan('dugsi:study-reminders');
        $this->assertCount(1, $this->sentMessages());
    }

    public function test_a_tap_on_a_notification_opens_the_app(): void
    {
        // Android looks for a screen that declares click_action. The app has none, so with it
        // a tap does nothing. Without it Android opens the app's normal start screen.
        $this->fakeFirebase();
        app(FcmClient::class)->send(['topic' => 'x'], 'T', 'B', ['quiz_id' => 3]);
        $this->assertArrayNotHasKey('click_action', $this->sentMessages()[0]['android']['notification'] ?? []);
        $this->assertSame('3', $this->sentMessages()[0]['data']['quiz_id']);
    }

    public function test_a_killed_cron_run_does_not_block_the_next_ones_for_a_day(): void
    {
        $locks = collect(app(Schedule::class)->events())->filter(fn ($e) => $e->withoutOverlapping);
        $this->assertGreaterThanOrEqual(4, $locks->count());
        foreach ($locks as $e) {
            $this->assertLessThanOrEqual(60, $e->expiresAt, $e->command);
        }
    }

    public function test_two_reminder_runs_at_once_send_one_reminder(): void
    {
        $this->travelTo($this->at('2026-12-16 19:00'));
        $u = $this->studentWithPhone(['reminder_time' => '19:00']);
        $this->fakeFirebase(['fcm.googleapis.com/*' => function () use ($u) {
            // While Firebase is answering, a second run must already see this student as done.
            $this->assertSame('2026-12-16', $u->fresh()->reminded_on?->toDateString());

            return Http::response(['name' => 'ok']);
        }]);
        $this->artisan('dugsi:study-reminders')->assertSuccessful();
        $this->assertCount(1, $this->sentMessages());
    }

    public function test_nobody_misses_a_message_because_firebase_sign_in_was_down(): void
    {
        $this->fakeFirebase(['oauth2.googleapis.com/*' => Http::sequence()
            ->pushStatus(503)->pushStatus(503)->pushStatus(503)
            ->push(['access_token' => 'ya29.test', 'expires_in' => 3600])]);
        // Friday evening, one quiz last week and none this week.
        $this->travelTo($this->at('2026-12-18 19:30'));
        $u = $this->studentWithPhone(['reminder_time' => '19:00']);
        $this->attempt($u, $this->at('2026-12-10 10:00'));
        $message = GroupMessage::create(['title' => 'Hello', 'body' => 'To all', 'audience' => 'All', 'total' => 1]);

        $commands = ['dugsi:study-reminders', 'dugsi:streak-warnings', 'dugsi:send-group-messages'];
        foreach ($commands as $c) {
            $this->artisan($c)->assertSuccessful();
        }
        $this->assertSame([], $this->sentMessages());

        foreach ($commands as $c) {
            $this->artisan($c)->assertSuccessful();
        }
        $this->assertCount(3, $this->sentMessages());
        $this->assertSame(1, $message->fresh()->reached);
    }

    public function test_streak_warnings_run_again_on_friday_evening_only(): void
    {
        $event = collect(app(Schedule::class)->events())->sole(fn ($e) => str_contains($e->command ?? '', 'dugsi:streak-warnings'));
        $due = function (string $local) use ($event) {
            $this->travelTo($this->at($local));

            return $event->isDue($this->app) && $event->filtersPass($this->app);
        };
        $this->assertTrue($due('2026-12-18 18:00'));
        $this->assertTrue($due('2026-12-18 21:50'));
        $this->assertFalse($due('2026-12-18 17:50'));
        $this->assertFalse($due('2026-12-18 22:00'));
        $this->assertFalse($due('2026-12-17 18:00'));
    }
}
