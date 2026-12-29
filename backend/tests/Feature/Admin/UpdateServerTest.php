<?php

namespace Tests\Feature\Admin;

use App\Filament\Pages\UpdateServer;
use App\Models\User;
use App\Support\ServerUpdate;
use Illuminate\Console\Scheduling\Event;
use Illuminate\Console\Scheduling\Schedule;
use Illuminate\Support\Facades\File;
use Livewire\Livewire;

class UpdateServerTest extends AdminTestCase
{
    private string $dir;

    protected function setUp(): void
    {
        parent::setUp();
        $this->dir = sys_get_temp_dir().'/dugsi-update-page-'.uniqid();
        $this->app->instance(ServerUpdate::class, new ServerUpdate($this->dir));
    }

    protected function tearDown(): void
    {
        File::deleteDirectory($this->dir);
        parent::tearDown();
    }

    private function putStatus(string $text): void
    {
        File::ensureDirectoryExists($this->dir);
        File::put("$this->dir/status", $text);
    }

    private function due(): bool
    {
        $event = collect($this->app->make(Schedule::class)->events())
            ->first(fn (Event $e) => str_contains((string) $e->command, 'dugsi:update'));
        $this->assertTrue($event->runsInMaintenanceMode());

        return $event->filtersPass($this->app);
    }

    public function test_the_button_asks_cron_to_update(): void
    {
        $this->assertFalse($this->due());

        Livewire::test(UpdateServer::class)
            ->callAction('update')
            ->assertNotified('Update requested')
            ->assertSee('Waiting to start')
            ->assertActionDisabled('update');

        $this->assertTrue($this->due());
        $this->assertFalse(app(ServerUpdate::class)->queue(), 'a second press must not start another one');
    }

    public function test_a_running_update_is_left_alone_and_a_stopped_one_is_picked_up_again(): void
    {
        $this->putStatus("state=running\nmessage=Update in progress.\n");
        $lock = fopen("$this->dir/lock", 'c');
        flock($lock, LOCK_EX);
        $this->assertFalse($this->due());
        $this->assertNull(app(ServerUpdate::class)->run());

        fclose($lock); // the server killed it
        $this->assertTrue($this->due());
    }

    public function test_it_says_when_cron_does_not_run(): void
    {
        $this->putStatus("state=queued\nmessage=Waiting\nat=".now()->subMinutes(5)->getTimestamp()."\n");
        $this->get('/admin/update')->assertOk()->assertSee('Check that the cron job');
    }

    public function test_a_failed_update_shows_what_went_wrong_as_plain_text(): void
    {
        $this->putStatus("state=failed\nmessage=The database update failed.\nfrom=aaaaaaaaaa\nto=bbbbbbbbbb\nat=1\n");
        File::put("$this->dir/error", "<script>alert(1)</script>\n");
        File::put("$this->dir/steps", "Updating the database\nPutting the old version back\n");
        File::put("$this->dir/changes", "A new page\n");
        $this->get('/admin/update')->assertOk()
            ->assertSee(['✕ Updating the database', '✓ Putting the old version back', 'Not installed yet'])
            ->assertSee('The database update failed.')
            ->assertSee('<script>alert(1)</script>') // escaped
            ->assertDontSee('<script>alert(1)</script>', false);
    }

    public function test_only_the_admin_can_open_it(): void
    {
        $this->actingAs(User::factory()->student()->create());
        $this->get('/admin/update')->assertForbidden();
    }
}
