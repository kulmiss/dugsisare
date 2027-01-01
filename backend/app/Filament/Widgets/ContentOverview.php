<?php

namespace App\Filament\Widgets;

use App\Filament\Resources\Reports\ReportResource;
use App\Support\Stats;
use Filament\Widgets\StatsOverviewWidget;
use Filament\Widgets\StatsOverviewWidget\Stat;

/** What the library holds. */
class ContentOverview extends StatsOverviewWidget
{
    protected static ?int $sort = 2;

    // Refresh once a minute, not every 5 seconds: each refresh runs the counts again.
    protected ?string $pollingInterval = '60s';

    protected int|array|null $columns = 4;

    protected function getStats(): array
    {
        $s = app(Stats::class)->cachedSummary();

        return [
            Stat::make('Exam papers', number_format($s['exams'])),
            Stat::make('Textbooks', number_format($s['textbooks'])),
            Stat::make('Live exam quizzes', number_format($s['quizzes'])),
            Stat::make('Reported mistakes', number_format($s['open_reports']))
                ->color($s['open_reports'] > 0 ? 'warning' : 'gray')
                ->url(ReportResource::getUrl('index')),
        ];
    }
}
