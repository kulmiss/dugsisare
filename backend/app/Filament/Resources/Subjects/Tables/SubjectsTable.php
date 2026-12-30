<?php

namespace App\Filament\Resources\Subjects\Tables;

use App\Filament\Resources\Grades\RelationManagers\SubjectsRelationManager;
use App\Models\Grade;
use App\Models\Subject;
use Filament\Actions\DeleteAction;
use Filament\Actions\EditAction;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Filters\TernaryFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Arr;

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
            ->recordActions([EditAction::make(), self::deleteAction(DeleteAction::make())]);
    }

    /** Deleting a subject takes its files and quizzes with it, so say how many before it happens. */
    public static function deleteAction(DeleteAction $action): DeleteAction
    {
        return $action->modalDescription(function (Subject $record): string {
            $parts = array_filter([
                self::count($record->exams()->count(), 'exam', 'exams'),
                self::count($record->textbooks()->count(), 'book', 'books'),
                self::count($record->quizzes()->count(), 'quiz', 'quizzes'),
            ]);

            return $parts === []
                ? 'This subject is empty.'
                : 'This also deletes '.Arr::join($parts, ', ', ' and ').' of this subject, for good.';
        });
    }

    private static function count(int $n, string $one, string $many): ?string
    {
        return $n === 0 ? null : $n.' '.($n === 1 ? $one : $many);
    }
}
