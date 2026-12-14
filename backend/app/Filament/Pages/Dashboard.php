<?php

namespace App\Filament\Pages;

use App\Filament\Widgets\StatsOverview;
use App\Filament\Widgets\TopDownloads;
use Filament\Pages\Dashboard as BaseDashboard;

class Dashboard extends BaseDashboard
{
    public function getWidgets(): array
    {
        return [StatsOverview::class, TopDownloads::class];
    }

    public function getColumns(): int|array
    {
        return 1;
    }
}
