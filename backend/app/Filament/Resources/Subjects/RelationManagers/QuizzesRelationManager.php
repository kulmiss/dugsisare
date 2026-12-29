<?php

namespace App\Filament\Resources\Subjects\RelationManagers;

use App\Filament\Resources\Quizzes\QuizResource;
use App\Filament\Resources\Quizzes\Tables\QuizzesTable;
use App\Filament\Support\RelatedRecords;
use Filament\Actions\CreateAction;
use Filament\Tables\Table;

/** Quizzes of this subject, also the ones that still need a review. */
class QuizzesRelationManager extends RelatedRecords
{
    protected static string $relationship = 'quizzes';

    protected static ?string $title = 'Quizzes';

    protected static ?string $relatedResource = QuizResource::class;

    public function table(Table $table): Table
    {
        return QuizzesTable::configure($table)
            ->persistFiltersInSession(false)
            ->headerActions([
                CreateAction::make()->url(fn () => QuizResource::getUrl('create', ['subject_id' => $this->getOwnerRecord()->getKey()])),
            ]);
    }
}
