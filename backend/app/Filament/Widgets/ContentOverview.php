<?php

namespace App\Filament\Widgets;

use App\Filament\Resources\Quizzes\QuizResource;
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
            Stat::make('Live quizzes', number_format($s['quizzes'])),
            Stat::make('Quizzes waiting for you', number_format($s['quizzes_waiting']))
                ->color($s['quizzes_waiting'] > 0 ? 'warning' : 'gray')
                ->url(QuizResource::getUrl('index')),
        ];
    }
}
