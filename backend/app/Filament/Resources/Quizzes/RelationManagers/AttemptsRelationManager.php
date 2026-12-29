<?php

namespace App\Filament\Resources\Quizzes\RelationManagers;

use App\Filament\Support\QuizAttemptsTable;
use App\Filament\Support\RelatedRecords;
use Filament\Tables\Table;

/** Who finished this quiz, and their score. */
class AttemptsRelationManager extends RelatedRecords
{
    protected static string $relationship = 'attempts';

    protected static ?string $title = 'Students who did this quiz';

    public function table(Table $table): Table
    {
        return QuizAttemptsTable::forQuiz($table);
    }
}
