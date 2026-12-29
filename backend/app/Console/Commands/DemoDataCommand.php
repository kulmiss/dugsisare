<?php

namespace App\Console\Commands;

use App\Models\Subject;
use App\Support\DemoData;
use Illuminate\Console\Command;

class DemoDataCommand extends Command
{
    protected $signature = 'dugsi:demo-data {action : add or remove}';

    protected $description = 'Fill the app and the admin with sample data, or remove it again. Real data is never touched.';

    public function handle(DemoData $demo): int
    {
        if ($this->argument('action') === 'remove') {
            $counts = $demo->counts();
            $demo->remove();
            $this->info('DEMO-REMOVED '.$this->list($counts));

            return self::SUCCESS;
        }
        if ($this->argument('action') !== 'add') {
            $this->error('Use "add" or "remove".');

            return self::FAILURE;
        }
        if ($demo->exists()) {
            $this->warn('Demo data is already there. Remove it first to start again.');

            return self::FAILURE;
        }
        if (Subject::doesntExist()) {
            $this->error('There are no subjects yet. Run "php artisan db:seed" first.');

            return self::FAILURE;
        }
        $this->line('Adding demo data. This takes up to a minute.');
        $demo->add();
        $this->info('DEMO-ADDED '.$this->list($demo->counts()));

        return self::SUCCESS;
    }

    /** @param array<string,int> $counts */
    private function list(array $counts): string
    {
        return collect($counts)->map(fn (int $n, string $kind) => "$n $kind")->implode(', ');
    }
}
