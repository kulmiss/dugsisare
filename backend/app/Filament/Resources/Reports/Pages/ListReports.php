<?php

namespace App\Filament\Resources\Reports\Pages;

use App\Filament\Resources\Reports\ReportResource;
use App\Models\QuestionReport;
use Filament\Resources\Pages\ListRecords;
use Filament\Schemas\Components\Tabs\Tab;

class ListReports extends ListRecords
{
    protected static string $resource = ReportResource::class;

    public function getTabs(): array
    {
        return [
            'open' => Tab::make('To check')->badge(QuestionReport::open()->count())->modifyQueryUsing(fn ($query) => $query->open()),
            'fixed' => Tab::make('Fixed')->modifyQueryUsing(fn ($query) => $query->whereNotNull('fixed_at')),
        ];
    }
}
