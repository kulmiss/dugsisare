<?php

use App\Models\SentNotification;
use App\Support\ServerUpdate;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schedule;

// Shared hosting: one cPanel cron line runs this every minute:
// * * * * * cd /path/to/backend && php artisan schedule:run >> /dev/null 2>&1

// withoutOverlapping(minutes): shared hosting can kill a run half way. Its lock then ends after
// these minutes; Laravel's default is 24 hours, a whole day without reminders.
Schedule::command('dugsi:payments-check')->everyMinute()->withoutOverlapping(10);
Schedule::command('dugsi:backup')->dailyAt('02:00')->timezone('Africa/Mogadishu')->withoutOverlapping(60);
Schedule::command('dugsi:daily-sales')->dailyAt('08:00')->timezone('Africa/Mogadishu');
// Webhook ids are only needed to spot repeats within minutes; keep 30 days.
Schedule::call(fn () => DB::table('webhook_events')->where('created_at', '<', now()->subDays(30))->delete())
    ->name('prune-webhook-events')->dailyAt('03:00')->timezone('Africa/Mogadishu');
Schedule::call(fn () => SentNotification::where('created_at', '<', now()->subDays(SentNotification::KEEP_DAYS))->delete())
    ->name('prune-sent-notifications')->dailyAt('03:15')->timezone('Africa/Mogadishu');
Schedule::command('dugsi:push-new-content')->everyFifteenMinutes()->withoutOverlapping(30);
Schedule::command('dugsi:study-reminders')->everyMinute()->withoutOverlapping(10);
// Friday evening. Each student is warned once: the later runs reach those missed while Firebase was down or a run was killed.
Schedule::command('dugsi:streak-warnings')->cron('*/10 18-21 * * 5')->timezone('Africa/Mogadishu')->withoutOverlapping(60);
Schedule::command('dugsi:send-group-messages')->everyMinute()->withoutOverlapping(10);

// "Update now" in the admin. Last in this file, because it replaces the code. Also runs while the site is
// paused, to put the old version back if the server stopped an update half way.
Schedule::command('dugsi:update')->everyMinute()->when(fn () => app(ServerUpdate::class)->pending())->evenInMaintenanceMode();
