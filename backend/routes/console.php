<?php

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schedule;

// Shared hosting: one cPanel cron line runs this every minute:
// * * * * * cd /path/to/backend && php artisan schedule:run >> /dev/null 2>&1

Schedule::command('dugsi:payments-check')->hourly()->withoutOverlapping();
Schedule::command('dugsi:backup')->dailyAt('02:00')->timezone('Africa/Mogadishu')->withoutOverlapping();
Schedule::command('dugsi:daily-sales')->dailyAt('08:00')->timezone('Africa/Mogadishu');
// Webhook ids are only needed to spot repeats within minutes; keep 30 days.
Schedule::call(fn () => DB::table('webhook_events')->where('created_at', '<', now()->subDays(30))->delete())
    ->name('prune-webhook-events')->dailyAt('03:00')->timezone('Africa/Mogadishu');
Schedule::command('dugsi:push-new-content')->everyFifteenMinutes()->withoutOverlapping();
Schedule::command('dugsi:study-reminders')->everyMinute()->withoutOverlapping();
Schedule::command('dugsi:streak-warnings')->fridays()->at('18:00')->timezone('Africa/Mogadishu')->withoutOverlapping();
