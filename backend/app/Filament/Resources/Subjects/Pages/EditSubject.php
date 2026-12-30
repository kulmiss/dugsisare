<?php

namespace App\Filament\Resources\Subjects\Pages;

use App\Filament\Resources\Grades\GradeResource;
use App\Filament\Resources\Subjects\SubjectResource;
use App\Filament\Resources\Subjects\Tables\SubjectsTable;
use App\Models\Subject;
use Filament\Actions\Action;
use Filament\Actions\DeleteAction;
use Filament\Resources\Pages\EditRecord;

class EditSubject extends EditRecord
{
    protected static string $resource = SubjectResource::class;

    protected function getHeaderActions(): array
    {
        return [
            Action::make('openGrade')->label('Open grade')->icon('heroicon-o-academic-cap')->color('gray')
                ->url(fn (Subject $record) => GradeResource::getUrl('edit', ['record' => $record->grade_id])),
            SubjectsTable::deleteAction(DeleteAction::make()),
        ];
    }
}
