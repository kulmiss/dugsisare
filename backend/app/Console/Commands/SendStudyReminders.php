<?php

namespace App\Console\Commands;

use App\Models\User;
use App\Services\Progress\ProgressService;
use App\Services\Push\Push;
use App\Support\Features;
use Illuminate\Console\Command;

/** Daily study reminder at the time each student picked (Somalia time). Runs every minute. */
class SendStudyReminders extends Command
{
    protected $signature = 'dugsi:study-reminders';

    protected $description = 'Send the daily study reminder to students whose time has come.';

    public function handle(Push $push, ProgressService $progress, Features $features): int
    {
        if (! $push->enabled() || ! $features->on('notify_daily_reminder')) {
            return self::SUCCESS;
        }
        $now = $progress->now();
        $today = $now->toDateString();
        $startOfDay = $now->startOfDay()->utc();
        $sent = 0;

        User::query()->where('is_admin', false)->whereNull('banned_at')
            ->where('notify_daily_reminder', true)
            ->where('reminder_time', '<=', $now->format('H:i'))
            ->where(fn ($q) => $q->whereNull('reminded_on')->orWhere('reminded_on', '<', $today))
            ->whereHas('devices', fn ($q) => $q->whereNotNull('push_token'))
            ->chunkById(200, function ($users) use ($push, $today, $startOfDay, &$sent) {
                foreach ($users as $user) {
                    // Already studied today: no need to remind.
                    $studied = $user->quizAttempts()->where('completed_at', '>=', $startOfDay)->exists();
                    if (! $studied) {
                        $sent += $push->toUser($user, 'Time to study', 'A short quiz today keeps your streak going.', ['type' => 'daily_reminder']) > 0 ? 1 : 0;
                    }
                    $user->forceFill(['reminded_on' => $today])->saveQuietly();
                }
            });
        $this->info("Reminders sent: {$sent}.");

        return self::SUCCESS;
    }
}
