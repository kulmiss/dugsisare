<?php

namespace Tests\Feature;

use App\Support\ServerUpdate;
use Illuminate\Support\Facades\File;
use Symfony\Component\Process\Process;
use Tests\TestCase;

/**
 * Runs the real scripts/server-update.sh on a small copy of the server: a git remote, a clone of it,
 * and stand-ins for artisan and composer that write down what they were asked to do.
 */
class ServerUpdateScriptTest extends TestCase
{
    private string $tmp;

    private string $backend;

    protected function setUp(): void
    {
        parent::setUp();
        $this->tmp = sys_get_temp_dir().'/dugsi-update-'.uniqid();
        $this->backend = "$this->tmp/server/backend";
        File::makeDirectory("$this->tmp/home/bin", 0755, true);
        // Installs "packages" that match composer.lock.
        File::put("$this->tmp/home/bin/composer", <<<'PHP'
            <?php
            if ($argv[1] === '--version') { echo "Composer version 2\n"; exit; }
            $lock = trim(file_get_contents('composer.lock'));
            if ($lock === 'broken') { echo "no such package\n"; exit(1); }
            file_put_contents('vendor/version', $lock);
            PHP);

        $this->sh('git init -q -b main dev && mkdir -p dev/backend/bootstrap/cache dev/backend/scripts dev/backend/storage/framework && cd dev && git config user.email t@example.com && git config user.name T');
        File::put("$this->tmp/dev/backend/bootstrap/cache/.gitignore", "*\n!.gitignore\n");
        File::put("$this->tmp/dev/backend/storage/framework/.gitignore", "*\n!.gitignore\n");
        File::put("$this->tmp/dev/backend/.gitignore", "/vendor\n.env\n/calls\n");
        File::copy(base_path('scripts/server-update.sh'), "$this->tmp/dev/backend/scripts/server-update.sh");
        // "fail" holds the command that must fail in this version.
        File::put("$this->tmp/dev/backend/artisan", <<<'PHP'
            <?php
            file_put_contents(__DIR__.'/calls', implode(' ', array_slice($argv, 1)).' code='.trim(file_get_contents(__DIR__.'/code')).' vendor='.file_get_contents(__DIR__.'/vendor/version')."\n", FILE_APPEND);
            if ($argv[1] === 'down') { touch(__DIR__.'/storage/framework/down'); }
            if ($argv[1] === 'up') { unlink(__DIR__.'/storage/framework/down'); }
            $live = ! str_contains(__DIR__, '/stage/');
            if (in_array($argv[1].($live ? ':live' : ':stage'), explode(' ', trim(@file_get_contents(__DIR__.'/fail'))))) { echo "boom https://bot:s3cret@github.com/x\n"; exit(1); }
            PHP);
        $this->release('v1');
        $this->sh('git clone -q dev server && mkdir server/backend/vendor && printf v1 > server/backend/vendor/version && printf X=1 > server/backend/.env');
    }

    protected function tearDown(): void
    {
        File::deleteDirectory($this->tmp);
        parent::tearDown();
    }

    private function sh(string $cmd): string
    {
        return trim((new Process(['bash', '-c', $cmd], $this->tmp))->mustRun()->getOutput());
    }

    private function release(string $version, string $fail = '', ?string $lock = null): void
    {
        File::put("$this->tmp/dev/backend/code", $version);
        File::put("$this->tmp/dev/backend/composer.lock", $lock ?? $version);
        File::put("$this->tmp/dev/backend/fail", $fail);
        $this->sh("cd dev && git add -A && git commit -q -m 'Release $version'");
    }

    private function server(): ServerUpdate
    {
        return new ServerUpdate("$this->tmp/work", $this->backend);
    }

    /** @return array<string, mixed> */
    private function update(): array
    {
        $home = getenv('HOME');
        putenv("HOME=$this->tmp/home");
        try {
            $this->server()->run();
        } finally {
            putenv("HOME=$home");
        }

        return $this->server()->status();
    }

    private function assertServerRuns(string $version): void
    {
        $this->assertSame($version, File::get("$this->backend/code"));
        $this->assertSame($version, File::get("$this->backend/vendor/version"));
        $this->assertFileDoesNotExist("$this->backend/storage/framework/down", 'the site must be open');
        $this->assertDirectoryDoesNotExist("$this->tmp/work/stage");
        $this->assertDirectoryDoesNotExist("$this->tmp/work/old-vendor");
        $this->assertFileDoesNotExist("$this->tmp/work/live");
        $this->assertSame('X=1', File::get("$this->backend/.env"));
    }

    public function test_it_does_the_whole_update_and_backs_up_before_the_database_changes(): void
    {
        $this->release('v2');
        $s = $this->update();

        $this->assertSame('ok', $s['state'], $s['message']);
        $this->assertSame(['Release v2'], $s['changes']);
        $this->assertServerRuns('v2');
        $this->assertSame($this->server()->version(), $s['to']);
        $this->assertSame([
            'down --retry=30 code=v1 vendor=v1',
            'dugsi:backup --before-update code=v1 vendor=v1',
            'filament:assets code=v2 vendor=v2',
            'migrate --force code=v2 vendor=v2',
            'optimize code=v2 vendor=v2',
            'up code=v2 vendor=v2',
        ], File::lines("$this->backend/calls")->filter()->values()->all());
    }

    public function test_nothing_new_changes_nothing(): void
    {
        $s = $this->update();
        $this->assertSame(['ok', 'Already up to date.'], [$s['state'], $s['message']]);
        $this->assertServerRuns('v1');
        $this->assertFileDoesNotExist("$this->backend/calls");
    }

    public function test_a_version_that_cannot_be_installed_or_started_never_touches_the_live_site(): void
    {
        $this->release('v2', lock: 'broken');
        $s = $this->update();
        $this->assertSame('failed', $s['state']);
        $this->assertStringContainsString('no such package', $s['output']);
        $this->assertServerRuns('v1');

        $this->release('v3', fail: 'optimize:stage');
        $s = $this->update();
        $this->assertSame('failed', $s['state']);
        $this->assertServerRuns('v1');
        $this->assertFileDoesNotExist("$this->backend/calls", 'the site was never paused');
        $this->assertStringNotContainsString('s3cret', $s['output']);
    }

    public function test_a_failed_database_update_puts_the_old_version_back(): void
    {
        $this->release('v2', fail: 'migrate:live');
        $s = $this->update();
        $this->assertSame('failed', $s['state']);
        $this->assertStringContainsString('The old version is back', $s['message']);
        $this->assertStringEndsWith("== Updating the database\nboom https://***@github.com/x", $s['output'], 'the reason, not the clean-up after it');
        $this->assertServerRuns('v1');

        $this->release('v3'); // the fix
        $this->assertSame('ok', $this->update()['state']);
        $this->assertServerRuns('v3');
    }

    public function test_an_update_the_server_killed_half_way_is_undone(): void
    {
        // Killed after the new files went in and while the site was paused.
        $old = $this->sh('git -C server rev-parse HEAD');
        $this->release('v2');
        $this->sh("cd server && git pull -q && mkdir -p ../work && mv backend/vendor ../work/old-vendor && mkdir backend/vendor && printf v2 > backend/vendor/version && touch backend/storage/framework/down && echo $old > ../work/live && echo state=running > ../work/status");

        $s = $this->update();
        $this->assertSame('failed', $s['state']);
        $this->assertStringContainsString('half way', $s['message']);
        $this->assertServerRuns('v1');
    }

    public function test_hand_edits_on_the_server_are_never_overwritten(): void
    {
        $this->release('v2');
        File::put("$this->backend/code", 'my edit');
        $s = $this->update();
        $this->assertSame('failed', $s['state']);
        $this->assertStringContainsString('backend/code', $s['message']);
        $this->assertSame('my edit', File::get("$this->backend/code"));
    }
}
