<?php

namespace Tests\Feature\Push;

use App\Filament\Resources\Users\Pages\EditUser;
use App\Filament\Resources\Users\RelationManagers\SentNotificationsRelationManager;
use App\Models\Exam;
use App\Models\Grade;
use App\Models\SentNotification;
use App\Models\Subject;
use App\Models\User;
use App\Services\Push\Push;
use Illuminate\Console\Scheduling\Schedule;
use Illuminate\Support\Facades\Http;
use Laravel\Sanctum\Sanctum;
use Livewire\Livewire;

/** The list of notifications a student was sent: in the admin and in the app. */
class SentNotificationsTest extends PushTestCase
{
    /** @return list<string> */
    private function titles(User $u): array
    {
        return $u->sentNotifications()->orderBy('id')->pluck('title')->all();
    }

    public function test_a_student_has_own_grade_and_general_notifications_only(): void
    {
        $this->fakeFirebase();
        [$g1, $g2] = Grade::factory()->count(2)->create()->all();
        $a = $this->studentWithPhone(['grade_id' => $g1->id], 'a');
        $b = $this->studentWithPhone(['grade_id' => $g2->id], 'b');
        $none = $this->studentWithPhone(['grade_id' => null], 'c');
        $push = app(Push::class);
        $push->toUser($a, 'For A', 'x', ['type' => 'announcements']);
        $push->toTopic(Push::newContentTopic($g1->id), 'New exam', 'x', ['subject_id' => 7], $g1->id);
        $push->toTopic(Push::newQuizzesTopic($g2->id), 'New quiz', 'x', gradeId: $g2->id);
        $push->toTopic(Push::TOPIC_ANNOUNCEMENTS, 'For all', 'x');

        $this->assertSame(['For A', 'New exam', 'For all'], $this->titles($a));
        $this->assertSame(['New quiz', 'For all'], $this->titles($b));
        $this->assertSame(['For all'], $this->titles($none));

        $b->update(['notify_new_quizzes' => false]);
        $this->assertSame(['For all'], $this->titles($b));

        $this->travel(1)->minutes();
        $this->assertSame([], $this->titles($this->studentWithPhone(['grade_id' => $g1->id], 'late')));
    }

    public function test_new_papers_are_saved_for_their_grade(): void
    {
        $this->fakeFirebase();
        $this->artisan('dugsi:push-new-content');
        $this->travel(5)->minutes();
        $subject = Subject::factory()->create();
        Exam::factory()->create(['subject_id' => $subject->id]);
        $this->travel(5)->minutes();
        $this->artisan('dugsi:push-new-content');

        $n = SentNotification::sole();
        $this->assertSame([$subject->grade_id, 'new_content'], [$n->grade_id, $n->type]);
        $this->assertSame($subject->id, $n->data['subject_id']);
    }

    public function test_one_that_could_not_be_sent_is_not_listed(): void
    {
        $this->fakeFirebase(['fcm.googleapis.com/*' => Http::response([], 500)]);
        $u = $this->studentWithPhone();
        app(Push::class)->toUser($u, 'Lost', 'x', ['type' => 'announcements']);
        app(Push::class)->toTopic(Push::TOPIC_ANNOUNCEMENTS, 'Lost', 'x');
        $this->assertSame(0, SentNotification::count());
    }

    public function test_it_is_already_saved_when_the_phone_gets_it(): void
    {
        $saved = null;
        $this->fakeFirebase(['fcm.googleapis.com/*' => function () use (&$saved) {
            $saved = SentNotification::count();

            return Http::response(['name' => 'm']);
        }]);
        app(Push::class)->toUser($this->studentWithPhone(), 'Hi', 'x', ['type' => 'announcements']);
        $this->assertSame(1, $saved);
    }

    public function test_the_app_gets_the_newest_first(): void
    {
        $this->getJson('/api/v1/notifications/history')->assertUnauthorized();

        $this->fakeFirebase();
        $u = $this->studentWithPhone();
        app(Push::class)->toUser($u, 'First', 'One', ['type' => 'announcements']);
        app(Push::class)->toUser($u, 'Second', 'Two', ['type' => 'streak']);
        app(Push::class)->toUser($this->studentWithPhone(token: 'other'), 'Private', 'x', ['type' => 'announcements']);

        Sanctum::actingAs($u);
        $this->getJson('/api/v1/notifications/history')->assertOk()
            ->assertJsonCount(2, 'notifications')
            ->assertJsonPath('notifications.0.title', 'Second')
            ->assertJsonPath('notifications.0.body', 'Two')
            ->assertJsonPath('notifications.0.data.type', 'streak')
            ->assertJsonStructure(['notifications' => [['id', 'title', 'body', 'data', 'sent_at']]]);
    }

    public function test_the_admin_sees_them_on_the_students_page(): void
    {
        $this->fakeFirebase();
        $this->actingAs(User::factory()->create(['is_admin' => true]));
        [$u, $other] = [$this->studentWithPhone(token: 'a'), $this->studentWithPhone(token: 'b')];
        app(Push::class)->toUser($u, 'Exam week', 'Good luck!', ['type' => 'announcements']);
        app(Push::class)->toUser($other, 'Private', 'x', ['type' => 'announcements']);
        app(Push::class)->toTopic(Push::TOPIC_ANNOUNCEMENTS, 'Holiday', 'x');

        Livewire::test(SentNotificationsRelationManager::class, ['ownerRecord' => $u, 'pageClass' => EditUser::class])
            ->assertCountTableRecords(2)
            ->assertSee(['Exam week', 'Good luck!', 'This student', 'Holiday', 'All students'])->assertDontSee('Private');
        $this->assertSame('2', SentNotificationsRelationManager::getBadge($u, EditUser::class));
        $this->get("/admin/users/{$u->id}/edit")->assertOk();
    }

    public function test_they_are_deleted_after_90_days_or_with_the_account(): void
    {
        $this->fakeFirebase();
        $u = $this->studentWithPhone();
        app(Push::class)->toUser($u, 'Old', 'x', ['type' => 'announcements']);
        $this->travel(91)->days();
        app(Push::class)->toUser($u, 'New', 'x', ['type' => 'announcements']);
        collect(app(Schedule::class)->events())->first(fn ($e) => $e->description === 'prune-sent-notifications')->run(app());
        $this->assertSame(['New'], SentNotification::pluck('title')->all());

        $u->delete();
        $this->assertSame(0, SentNotification::count());
    }
}
