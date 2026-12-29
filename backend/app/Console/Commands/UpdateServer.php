<?php

namespace App\Console\Commands;

use App\Support\ServerUpdate;
use Illuminate\Console\Command;

/** Updates this server to the newest main. Cron runs it after "Update now" in the admin; it also works by hand. */
class UpdateServer extends Command
{
    protected $signature = 'dugsi:update';

    protected $description = 'Update the server: new code, packages and database, with a backup first.';

    public function handle(ServerUpdate $update): int
    {
        $ok = $update->run(fn (string $type, string $text) => $this->output->write($text, false, $this->output::OUTPUT_RAW));
        if ($ok === null) {
            $this->warn('An update is already running.');
        }

        return $ok ? self::SUCCESS : self::FAILURE;
    }
}
