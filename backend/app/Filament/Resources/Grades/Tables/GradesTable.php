<?php

namespace App\Filament\Resources\Grades\Tables;

use App\Models\Grade;
use App\Support\Features;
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
            ->description('Students see a grade once it has an exam, a textbook or an approved quiz. They pick their grade and see only its subjects.')
            ->modifyQueryUsing(fn ($query) => $query->withExists([
                'subjects as has_visible_content' => fn ($q) => $q->withContent(app(Features::class)->all()),
            ]))
            ->columns([
                TextColumn::make('name')->searchable(),
                TextColumn::make('subjects_count')->counts('subjects')->label('Subjects'),
                TextColumn::make('exam_date')->label('National exam')->date('d M Y')->placeholder('-'),
                ToggleColumn::make('is_active')->label('Show in the app'),
                TextColumn::make('students')->label('Students see it')->badge()
                    ->state(fn (Grade $record) => match (true) {
                        ! $record->is_active => 'No, switched off',
                        ! $record->has_visible_content => 'No, it is empty',
                        default => 'Yes',
                    })
                    ->color(fn (string $state) => $state === 'Yes' ? 'success' : 'gray'),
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
