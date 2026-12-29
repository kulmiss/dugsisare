<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class BackupTest extends TestCase
{
    use RefreshDatabase;

    public function test_backup_writes_a_gzip_dump_and_keeps_seven_days(): void
    {
        Storage::fake('local');
        Carbon::setTestNow('2026-12-14 02:00:00');
        Storage::disk('local')->put('backups/db-2026-12-01.sql.gz', 'old');
        Storage::disk('local')->put('backups/db-2026-12-10.sql.gz', 'recent');
        User::factory()->create(['email' => 'dump-check@example.com']);

        $this->artisan('dugsi:backup')->assertSuccessful();

        Storage::disk('local')->assertExists('backups/db-2026-12-14.sql.gz');
        Storage::disk('local')->assertMissing('backups/db-2026-12-01.sql.gz');
        Storage::disk('local')->assertExists('backups/db-2026-12-10.sql.gz');
        $sql = gzdecode(Storage::disk('local')->get('backups/db-2026-12-14.sql.gz'));
        $this->assertStringContainsString('CREATE TABLE', $sql);
        $this->assertStringContainsString('dump-check@example.com', $sql);
    }

    public function test_backup_streams_to_disk_instead_of_building_the_whole_dump_in_memory(): void
    {
        // Shared hosting often allows 128 MB per PHP run: a dump built as one string
        // stops working once the database is bigger than that.
        Storage::fake('local');
        $row = str_repeat('x', 1000);
        foreach (array_chunk(range(1, 20000), 500) as $chunk) {
            DB::table('cache')->insert(array_map(fn ($i) => ['key' => "k$i", 'value' => $row, 'expiration' => 0], $chunk));
        }
        gc_collect_cycles();
        $before = memory_get_usage();
        memory_reset_peak_usage();

        $this->artisan('dugsi:backup')->assertSuccessful();

        $grew = memory_get_peak_usage() - $before;
        $this->assertLessThan(8 * 1024 * 1024, $grew, 'about 20 MB of rows must not be held in memory at once');
        $sql = gzdecode(Storage::disk('local')->get('backups/db-'.now()->format('Y-m-d').'.sql.gz'));
        $this->assertSame(20000, substr_count($sql, 'INSERT INTO `cache`'));
    }

    public function test_the_dump_says_which_text_encoding_it_uses(): void
    {
        // Without this a restore can turn Somali, Arabic and emoji text into "???".
        Storage::fake('local');
        $this->artisan('dugsi:backup')->assertSuccessful();
        $sql = gzdecode(Storage::disk('local')->get('backups/db-'.now()->format('Y-m-d').'.sql.gz'));
        if (DB::connection()->getDriverName() === 'sqlite') {
            $this->assertStringNotContainsString('SET NAMES', $sql);
        } else {
            $this->assertStringContainsString('SET NAMES utf8mb4', $sql);
        }
    }

    public function test_a_backup_that_could_not_be_saved_fails_and_keeps_the_old_ones(): void
    {
        // A full disk: saying "Saved" and still deleting old backups would leave none after a week.
        Storage::fake('local');
        Carbon::setTestNow('2026-12-14 02:00:00');
        Storage::disk('local')->put('backups/db-2026-12-01.sql.gz', 'last good one');
        Storage::disk('local')->makeDirectory('backups/db-2026-12-14.sql.gz'); // in the way: the write fails

        try {
            $code = Artisan::call('dugsi:backup');
        } catch (\RuntimeException) {
            $code = 1;
        }

        $this->assertNotSame(0, $code);
        Storage::disk('local')->assertExists('backups/db-2026-12-01.sql.gz');
    }

    public function test_a_backup_before_an_update_never_replaces_another_one(): void
    {
        Storage::fake('local');
        Carbon::setTestNow('2026-12-14 10:00:00');
        $this->artisan('dugsi:backup')->assertSuccessful();
        for ($i = 0; $i < 7; $i++) {
            $this->artisan('dugsi:backup --before-update')->assertSuccessful();
            Carbon::setTestNow(now()->addMinute());
        }

        $files = Storage::disk('local')->files('backups');
        $this->assertContains('backups/db-2026-12-14.sql.gz', $files);
        $this->assertContains('backups/before-update-2026-12-14-100600.sql.gz', $files);
        $this->assertNotContains('backups/before-update-2026-12-14-100100.sql.gz', $files);
        $this->assertCount(6, $files);
    }
}
