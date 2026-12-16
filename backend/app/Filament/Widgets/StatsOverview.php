<?php

namespace App\Filament\Widgets;

use App\Filament\Resources\Payments\PaymentResource;
use App\Filament\Resources\Users\UserResource;
use App\Support\Stats;
use Filament\Widgets\StatsOverviewWidget;
use Filament\Widgets\StatsOverviewWidget\Stat;

/** Students, money and study at a glance. */
class StatsOverview extends StatsOverviewWidget
{
    protected static ?int $sort = 1;

    // Refresh once a minute, not every 5 seconds: each refresh runs the counts again.
    protected ?string $pollingInterval = '60s';

    protected int|array|null $columns = 3;

    protected function getStats(): array
    {
        $stats = app(Stats::class);
        $s = $stats->cachedSummary();
        $activePct = $s['students'] > 0 ? round($s['active_7d'] * 100 / $s['students']) : 0;

        return [
            Stat::make('Students', number_format($s['students']))
                ->description('+'.number_format($s['new_this_week']).' joined this week')
                ->descriptionIcon('heroicon-m-user-plus')->color('primary')
                ->url(UserResource::getUrl('index')),
            Stat::make('Active in the last 7 days', number_format($s['active_7d']))
                ->description($activePct.'% of students'),
            Stat::make('Revenue this month', '$'.number_format($s['revenue_month'], 2))
                ->description(number_format($s['payments_month']).' payments · '.number_format($s['premium']).' Premium now')
                ->descriptionIcon('heroicon-m-banknotes')->color('success')
                ->url(PaymentResource::getUrl('index')),
            Stat::make('Quizzes done', number_format($s['quizzes_done']))
                ->description(number_format($s['quizzes_this_week']).' this week')
                ->chart($stats->quizzesPerDay())->color('info'),
            Stat::make('Average score', $s['avg_score_30d'] === null ? '-' : $s['avg_score_30d'].'%')
                ->description('Last 30 days'),
            Stat::make('Students with a streak', number_format($s['streak_students']))
                ->description('A quiz this week or last week')
                ->descriptionIcon('heroicon-m-fire')->color('warning'),
        ];
    }
}
