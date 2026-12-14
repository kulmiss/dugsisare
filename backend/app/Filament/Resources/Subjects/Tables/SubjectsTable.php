<?php

namespace App\Filament\Resources\Subjects\Tables;

use Filament\Actions\DeleteAction;
use Filament\Actions\EditAction;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;

class SubjectsTable
{
    public static function configure(Table $table): Table
    {
        return $table
            ->reorderable('sort_order')
            ->defaultSort('sort_order')
            ->description('Drag to set the order students see. Subjects with no files are hidden in the app.')
            ->columns([
                TextColumn::make('name')->searchable(),
                TextColumn::make('grade.name'),
                TextColumn::make('exams_count')->counts('exams')->label('Exams'),
                TextColumn::make('textbooks_count')->counts('textbooks')->label('Books'),
                TextColumn::make('quizzes_count')->counts('quizzes')->label('Quizzes'),
            ])
            ->recordActions([EditAction::make(), DeleteAction::make()]);
    }
}
