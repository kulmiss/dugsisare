<?php

namespace App\Filament\Resources\Subjects\RelationManagers;

use App\Filament\Resources\Quizzes\QuizResource;
use App\Filament\Resources\Quizzes\Tables\QuizzesTable;
use App\Filament\Support\RelatedRecords;
use Filament\Tables\Table;

/** Exam quizzes of this subject, also the hidden ones. */
class QuizzesRelationManager extends RelatedRecords
{
    protected static string $relationship = 'quizzes';

    protected static ?string $title = 'Exam quizzes';

    protected static ?string $relatedResource = QuizResource::class;

    public function table(Table $table): Table
    {
        return QuizzesTable::configure($table)
            ->persistFiltersInSession(false);
    }
}
