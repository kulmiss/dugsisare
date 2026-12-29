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
        // Never mention a quiz or a streak the admin has switched off.
        $body = match (true) {
            $features->on('quizzes') && $features->on('streaks') => 'A short quiz today keeps your streak going.',
            $features->on('quizzes') => 'A short quiz today helps you remember more.',
            default => 'Open Dugsi Sare and study for a few minutes today.',
        };
        $now = $progress->now();
        $today = $now->toDateString();
        $startOfDay = $now->startOfDay()->utc();
        $sent = 0;

        User::query()->where('is_admin', false)->whereNull('banned_at')
            ->where('notify_daily_reminder', true)
            ->where('reminder_time', '<=', $now->format('H:i'))
            ->where(fn ($q) => $q->whereNull('reminded_on')->orWhere('reminded_on', '<', $today))
            ->whereHas('devices', fn ($q) => $q->whereNotNull('push_token'))
            ->chunkById(200, function ($users) use ($push, $today, $startOfDay, $body, &$sent) {
                foreach ($users as $user) {
                    if (! $user->claimToday('reminded_on', $today)) {
                        continue; // another run took this student
                    }
                    // Already studied today: no need to remind.
                    $studied = $user->quizAttempts()->where('completed_at', '>=', $startOfDay)->exists();
                    if (! $studied) {
                        $sent += $push->toUser($user, 'Time to study', $body, ['type' => 'daily_reminder']) > 0 ? 1 : 0;
                    }
                }
            });
        $this->info("Reminders sent: {$sent}.");

        return self::SUCCESS;
    }
}
