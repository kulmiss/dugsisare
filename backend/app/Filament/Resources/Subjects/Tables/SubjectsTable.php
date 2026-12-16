<?php

namespace App\Filament\Resources\Subjects\Tables;

use Filament\Actions\DeleteAction;
use Filament\Actions\EditAction;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Filters\TernaryFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;

class SubjectsTable
{
    public static function configure(Table $table): Table
    {
        return $table
            ->reorderable('sort_order')
            ->defaultSort('sort_order')
            ->striped()
            ->paginated([25, 50, 100])
            ->description('Drag to set the order students see. Subjects with no files are hidden in the app.')
            ->columns([
                TextColumn::make('name')->searchable()->sortable(),
                TextColumn::make('grade.name')->sortable(),
                TextColumn::make('exams_count')->counts('exams')->label('Exams')->sortable(),
                TextColumn::make('textbooks_count')->counts('textbooks')->label('Books')->sortable(),
                TextColumn::make('quizzes_count')->counts('quizzes')->label('Quizzes')->sortable(),
            ])
            ->filters([
                SelectFilter::make('grade')->relationship('grade', 'name'),
                TernaryFilter::make('has_content')->label('Has content')
                    ->trueLabel('Shown in the app')->falseLabel('Empty (hidden in the app)')
                    ->queries(
                        true: fn (Builder $query) => $query->withContent(),
                        false: fn (Builder $query) => $query->whereNot(fn (Builder $w) => $w->withContent()),
                    ),
            ])
            ->recordActions([EditAction::make(), DeleteAction::make()]);
    }
}
