<?php

namespace App\Filament\Resources\Grades\RelationManagers;

use App\Filament\Resources\Subjects\SubjectResource;
use App\Filament\Resources\Subjects\Tables\SubjectsTable;
use App\Filament\Support\RelatedRecords;
use Filament\Actions\CreateAction;
use Filament\Tables\Table;

/** The subjects of this grade, in the order students see. Click one to see its files and quizzes. */
class SubjectsRelationManager extends RelatedRecords
{
    protected static string $relationship = 'subjects';

    protected static ?string $title = 'Subjects';

    protected static ?string $relatedResource = SubjectResource::class;

    public function table(Table $table): Table
    {
        return SubjectsTable::configure($table)
            ->description('Click a subject to see its exam papers, textbooks and quizzes. Drag to set the order students see.')
            ->persistFiltersInSession(false)
            ->headerActions([
                CreateAction::make()->url(fn () => SubjectResource::getUrl('create', ['grade_id' => $this->getOwnerRecord()->getKey()])),
            ]);
    }
}
