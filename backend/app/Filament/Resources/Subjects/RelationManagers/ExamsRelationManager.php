<?php

namespace App\Filament\Resources\Subjects\RelationManagers;

use App\Filament\Resources\Exams\ExamResource;
use App\Filament\Resources\Exams\Tables\ExamsTable;
use App\Filament\Support\RelatedRecords;
use Filament\Actions\CreateAction;
use Filament\Tables\Table;

/** Exam papers of this subject. */
class ExamsRelationManager extends RelatedRecords
{
    protected static string $relationship = 'exams';

    protected static ?string $title = 'Exam papers';

    protected static ?string $relatedResource = ExamResource::class;

    public function table(Table $table): Table
    {
        return ExamsTable::configure($table)
            ->persistFiltersInSession(false)
            ->headerActions([
                CreateAction::make()->url(fn () => ExamResource::getUrl('create', ['subject_id' => $this->getOwnerRecord()->getKey()])),
            ]);
    }
}
