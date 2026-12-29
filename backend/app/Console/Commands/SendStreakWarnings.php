<?php

namespace App\Console\Commands;

use App\Models\User;
use App\Services\Progress\ProgressService;
use App\Services\Push\Push;
use App\Support\Features;
use Illuminate\Console\Command;

/**
 * Friday evening (the last day of the Saturday-to-Friday week): warn students who had
 * a streak going but have not finished a quiz this week yet.
 */
class SendStreakWarnings extends Command
{
    protected $signature = 'dugsi:streak-warnings';

    protected $description = 'Warn students whose weekly streak ends tonight.';

    public function handle(Push $push, ProgressService $progress, Features $features): int
    {
        if (! $push->enabled() || ! $features->on('notify_streak') || ! $features->on('streaks')) {
            return self::SUCCESS;
        }
        $now = $progress->now();
        $thisWeek = ProgressService::weekStart($now);
        $lastWeek = $thisWeek->subWeek();
        $today = $now->toDateString();
        $sent = 0;

        User::query()->where('is_admin', false)->whereNull('banned_at')
            ->where('notify_streak', true)
            ->where(fn ($q) => $q->whereNull('streak_warned_on')->orWhere('streak_warned_on', '<', $today))
            ->whereHas('devices', fn ($q) => $q->whereNotNull('push_token'))
            ->whereHas('quizAttempts', fn ($q) => $q->where('completed_at', '>=', $lastWeek->utc())->where('completed_at', '<', $thisWeek->utc()))
            ->whereDoesntHave('quizAttempts', fn ($q) => $q->where('completed_at', '>=', $thisWeek->utc()))
            ->chunkById(200, function ($users) use ($push, $progress, $today, &$sent) {
                foreach ($users as $user) {
                    if (! $user->claimToday('streak_warned_on', $today)) {
                        continue; // another run took this student
                    }
                    $weeks = $progress->streak($user)['current'];
                    $title = $weeks === 1 ? 'Keep your streak going' : "Your {$weeks}-week streak ends tonight";
                    $sent += $push->toUser($user, $title, 'Finish one quiz before Saturday to keep it.', ['type' => 'streak']) > 0 ? 1 : 0;
                }
            });
        $this->info("Streak warnings sent: {$sent}.");

        return self::SUCCESS;
    }
}
