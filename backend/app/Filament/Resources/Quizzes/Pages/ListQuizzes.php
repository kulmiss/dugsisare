<?php

namespace App\Filament\Resources\Quizzes\Pages;

use App\Filament\Resources\Quizzes\QuizResource;
use App\Filament\Support\LoadExamFile;
use App\Filament\Support\ShowsExamFileResult;
use Filament\Resources\Pages\ListRecords;

class ListQuizzes extends ListRecords
{
    use ShowsExamFileResult;

    protected static string $resource = QuizResource::class;

    protected function getHeaderActions(): array
    {
        return [
            LoadExamFile::action(),
        ];
    }
}
