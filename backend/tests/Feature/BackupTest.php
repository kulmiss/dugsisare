<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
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
}
