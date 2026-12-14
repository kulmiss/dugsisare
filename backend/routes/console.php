<?php

use Illuminate\Support\Facades\Schedule;

// Shared hosting: one cPanel cron line runs this every minute:
// * * * * * cd /path/to/backend && php artisan schedule:run >> /dev/null 2>&1

Schedule::command('dugsi:payments-check')->hourly()->withoutOverlapping();
Schedule::command('dugsi:backup')->dailyAt('02:00')->timezone('Africa/Mogadishu')->withoutOverlapping();
Schedule::command('dugsi:daily-sales')->dailyAt('08:00')->timezone('Africa/Mogadishu');
