<?php

namespace App\Filament\Resources\Users\RelationManagers;

use App\Filament\Support\QuizAttemptsTable;
use App\Filament\Support\RelatedRecords;
use Filament\Tables\Table;

/** Quizzes this student finished. */
class QuizAttemptsRelationManager extends RelatedRecords
{
    protected static string $relationship = 'quizAttempts';

    protected static ?string $title = 'Quizzes done';

    public function table(Table $table): Table
    {
        return QuizAttemptsTable::forStudent($table);
    }
}
