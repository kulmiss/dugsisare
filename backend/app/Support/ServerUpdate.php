<?php

namespace App\Support;

use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\File;
use Symfony\Component\Process\Process;

use function Illuminate\Support\php_binary;

/**
 * The "Update now" button. The web page only leaves a note; cron picks it up within a minute and runs
 * scripts/server-update.sh, because shared hosting often stops web pages from starting programs.
 * The state is kept in files, not in the database, so it can be read while the update runs.
 */
class ServerUpdate
{
    public const IDLE = 'idle';

    public const QUEUED = 'queued';

    public const RUNNING = 'running';

    public const OK = 'ok';

    public const FAILED = 'failed';

    public function __construct(private ?string $dir = null, private ?string $backend = null)
    {
        $this->dir ??= storage_path('app/private/update');
        $this->backend ??= base_path();
    }

    /** @return array{state: string, message: string, from: string, to: string, at: ?Carbon, steps: list<string>, changes: list<string>, output: string} */
    public function status(): array
    {
        $s = [];
        foreach ($this->lines('status') as $line) {
            [$key, $value] = array_pad(explode('=', $line, 2), 2, '');
            $s[$key] = $value;
        }
        $state = $s['state'] ?? self::IDLE;

        return [
            'state' => $state,
            'message' => $s['message'] ?? '',
            'from' => substr($s['from'] ?? '', 0, 7),
            'to' => substr($s['to'] ?? '', 0, 7),
            'at' => empty($s['at']) ? null : Carbon::createFromTimestamp((int) $s['at']),
            // While waiting, the files still hold the update before this one.
            'steps' => $state === self::QUEUED ? [] : $this->lines('steps'),
            'changes' => $state === self::QUEUED ? [] : $this->lines('changes'),
            'output' => $state === self::FAILED ? implode("\n", $this->lines('error')) : '',
        ];
    }

    public function busy(): bool
    {
        return in_array($this->status()['state'], [self::QUEUED, self::RUNNING], true);
    }

    /** Asks cron to update. False when an update is already waiting or running. */
    public function queue(): bool
    {
        if ($this->busy()) {
            return false;
        }
        $this->write(self::QUEUED, 'Waiting for the server to start.');

        return true;
    }

    /** Is there something for cron to do? Also true when a running update was stopped half way. */
    public function pending(): bool
    {
        $state = $this->status()['state'];
        if ($state !== self::RUNNING) {
            return $state === self::QUEUED;
        }
        if (! $lock = $this->lock()) {
            return false;
        }
        fclose($lock);

        return true;
    }

    /** Runs the update now and waits for it. Null when another one is running. */
    public function run(?callable $output = null): ?bool
    {
        if (! $lock = $this->lock()) {
            return null;
        }
        try {
            if (! function_exists('proc_open')) {
                $this->write(self::FAILED, 'This server does not let PHP start programs (proc_open is off). Nothing was changed.');

                return false;
            }
            $mode = $this->status()['state'] === self::RUNNING ? 'recover' : 'run';
            // The script keeps the lock open too: if only this PHP is stopped, nothing else starts.
            $process = new Process(
                ['bash', $this->backend.'/scripts/server-update.sh', $mode, $this->backend, $this->dir, php_binary()],
                $this->backend, timeout: null,
            );
            $ok = $process->run($output) === 0;
            if (! $ok && $this->status()['state'] === self::QUEUED) {
                $this->write(self::FAILED, 'The update could not start. Nothing was changed.');
            }

            return $ok;
        } finally {
            fclose($lock);
        }
    }

    /** The commit the site runs now, read from git's own files (the web page cannot run git). */
    public function version(): ?string
    {
        $git = dirname($this->backend).'/.git';
        $head = trim((string) @file_get_contents("$git/HEAD"));
        if (str_starts_with($head, 'ref: ')) {
            $ref = substr($head, 5);
            $head = trim((string) @file_get_contents("$git/$ref"));
            if ($head === '' && preg_match('/^([0-9a-f]{40}) '.preg_quote($ref, '/').'$/m', (string) @file_get_contents("$git/packed-refs"), $m)) {
                $head = $m[1];
            }
        }

        return preg_match('/^[0-9a-f]{40}$/', $head) ? substr($head, 0, 7) : null;
    }

    private function write(string $state, string $message): void
    {
        $this->ensureDir();
        File::replace("$this->dir/status", "state=$state\nmessage=$message\nat=".now()->getTimestamp()."\n");
    }

    /** @return resource|null */
    private function lock()
    {
        $this->ensureDir();
        $lock = fopen("$this->dir/lock", 'c');

        return $lock && flock($lock, LOCK_EX | LOCK_NB) ? $lock : null;
    }

    private function ensureDir(): void
    {
        File::ensureDirectoryExists($this->dir, 0700);
    }

    /** @return list<string> */
    private function lines(string $file): array
    {
        return @file("$this->dir/$file", FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES) ?: [];
    }
}
