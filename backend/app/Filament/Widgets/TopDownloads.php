<?php

namespace App\Filament\Widgets;

use App\Support\Stats;
use Filament\Widgets\Widget;

class TopDownloads extends Widget
{
    protected static ?int $sort = 3;

    protected string $view = 'filament.widgets.top-downloads';

    protected int|string|array $columnSpan = 'full';

    protected function getViewData(): array
    {
        return ['rows' => app(Stats::class)->topDownloads()];
    }
}
