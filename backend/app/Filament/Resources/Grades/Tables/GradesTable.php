<?php

namespace App\Filament\Resources\Grades\Tables;

use App\Models\Grade;
use Filament\Actions\DeleteAction;
use Filament\Actions\EditAction;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Columns\ToggleColumn;
use Filament\Tables\Table;

class GradesTable
{
    public static function configure(Table $table): Table
    {
        return $table
            ->defaultSort('sort_order')
            ->striped()
            ->paginated(false)
            ->description('Students pick their grade in the app and see only its subjects.')
            ->columns([
                TextColumn::make('name')->searchable(),
                TextColumn::make('subjects_count')->counts('subjects')->label('Subjects'),
                TextColumn::make('exam_date')->label('National exam')->date('d M Y')->placeholder('-'),
                ToggleColumn::make('is_active')->label('Show in the app'),
            ])
            ->recordActions([EditAction::make(), self::deleteAction(DeleteAction::make())]);
    }

    /** Deleting a grade would take its files with it, so only a grade with no files can be deleted. */
    public static function deleteAction(DeleteAction $action): DeleteAction
    {
        return $action
            ->visible(fn (Grade $record) => ! $record->hasContent())
            ->modalDescription('This grade has no files. Its empty subjects are deleted too.');
    }
}
