<?php

namespace App\Filament\Resources\Subjects\Tables;

use App\Filament\Resources\Grades\RelationManagers\SubjectsRelationManager;
use App\Models\Grade;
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
            // Grade by grade, then the order inside the grade.
            ->defaultSort(fn (Builder $query) => $query
                ->orderBy(Grade::select('sort_order')->whereColumn('grades.id', 'subjects.grade_id'))
                ->orderBy('subjects.sort_order'))
            ->striped()
            ->paginated([25, 50, 100])
            ->description('To set the order students see, filter by one grade, then drag. Subjects with no files are hidden in the app.')
            ->columns([
                TextColumn::make('grade.name')->hiddenOn(SubjectsRelationManager::class),
                TextColumn::make('name')->searchable()->sortable(),
                TextColumn::make('exams_count')->counts('exams')->label('Exams')->sortable(),
                TextColumn::make('textbooks_count')->counts('textbooks')->label('Books')->sortable(),
                TextColumn::make('quizzes_count')->counts('quizzes')->label('Quizzes')->sortable(),
            ])
            ->filters([
                SelectFilter::make('grade')->attribute('grade_id')->options(fn () => Grade::orderBy('sort_order')->pluck('name', 'id')->all())
                    ->hiddenOn(SubjectsRelationManager::class),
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
