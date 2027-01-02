<?php

namespace App\Filament\Resources\Exams\Pages;

use App\Filament\Resources\Exams\ExamResource;
use App\Filament\Support\LoadExamFile;
use App\Filament\Support\ShowsExamFileResult;
use Filament\Actions\CreateAction;
use Filament\Resources\Pages\ListRecords;

class ListExams extends ListRecords
{
    use ShowsExamFileResult;

    protected static string $resource = ExamResource::class;

    protected function getHeaderActions(): array
    {
        return [
            LoadExamFile::action(),
            CreateAction::make(),
        ];
    }
}
