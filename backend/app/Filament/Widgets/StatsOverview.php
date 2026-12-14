<?php

namespace App\Filament\Widgets;

use App\Support\Stats;
use Filament\Widgets\StatsOverviewWidget;
use Filament\Widgets\StatsOverviewWidget\Stat;

class StatsOverview extends StatsOverviewWidget
{
    protected static ?int $sort = 1;

    protected function getStats(): array
    {
        $s = app(Stats::class)->summary();

        return [
            Stat::make('Students', number_format($s['students']))->description(number_format($s['active_7d']).' active in the last 7 days'),
            Stat::make('Exam papers', number_format($s['exams'])),
            Stat::make('Textbooks', number_format($s['textbooks'])),
            Stat::make('Live quizzes', number_format($s['quizzes'])),
        ];
    }
}
