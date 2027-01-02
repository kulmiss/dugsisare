<?php

namespace App\Filament\Resources\Exams\Tables;

use App\Filament\Resources\Subjects\RelationManagers\ExamsRelationManager;
use App\Filament\Support\BulkExamAccess;
use App\Filament\Support\DateRangeFilter;
use App\Filament\Support\PremiumColumn;
use App\Filament\Support\SubjectFields;
use App\Models\Exam;
use Filament\Actions\BulkActionGroup;
use Filament\Actions\DeleteAction;
use Filament\Actions\DeleteBulkAction;
use Filament\Actions\EditAction;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Filters\TernaryFilter;
use Filament\Tables\Table;
use Illuminate\Support\Number;

class ExamsTable
{
    public static function configure(Table $table): Table
    {
        return $table
            ->defaultSort('year', 'desc')
            ->striped()
            ->stackedOnMobile()
            ->paginated([25, 50, 100])
            ->persistFiltersInSession()
            ->modifyQueryUsing(fn ($query) => $query->with(['subject.grade', 'quiz' => fn ($q) => $q->withCount('questions')]))
            ->columns([
                SubjectFields::gradeColumn()->hiddenOn(ExamsRelationManager::class),
                TextColumn::make('subject.name')->sortable()->searchable()->hiddenOn(ExamsRelationManager::class),
                TextColumn::make('year')->sortable()
                    ->description(fn (Exam $record) => $record->is_demo ? 'Sample' : null),
                PremiumColumn::for('exam_access', 'exams')->label('Exam PDF')
                    ->target(fn (Exam $record) => $record->file_path ? $record : null),
                PremiumColumn::for('quiz_access', 'quizzes')->label('Quiz')
                    ->target(fn (Exam $record) => $record->quiz)
                    ->note(fn (Exam $record) => $record->quiz->questions_count.' questions'.($record->quiz->isLive() ? '' : ', hidden')),
                PremiumColumn::for('solution_access', 'solutions', 'solution_is_premium')->label('Solutions')
                    ->target(fn (Exam $record) => $record->hasSolution() ? $record : null),
                TextColumn::make('file_size')->label('Size')->sortable()->visibleFrom('md')->formatStateUsing(fn (Exam $record, $state) => $record->file_path ? Number::fileSize((int) $state, 1) : 'No PDF'),
                TextColumn::make('download_count')->label('Downloads')->sortable()->numeric()->visibleFrom('md'),
                TextColumn::make('created_at')->label('Uploaded')->since()->sortable()->visibleFrom('md'),
            ])
            ->filters([
                ...SubjectFields::filters(hiddenOn: ExamsRelationManager::class),
                SelectFilter::make('year')->options(fn () => Exam::query()->distinct()->orderByDesc('year')->pluck('year', 'year')->all()),
                TernaryFilter::make('is_premium')->label('Exam PDF')->trueLabel('Premium')->falseLabel('Free')
                    ->queries(true: fn ($query) => $query->withPaper()->where('is_premium', true), false: fn ($query) => $query->withPaper()->where('is_premium', false)),
                TernaryFilter::make('solution_path')->label('Solutions')->nullable()
                    ->trueLabel('With solutions')->falseLabel('Without solutions'),
                TernaryFilter::make('quiz')->label('Quiz')->trueLabel('With a quiz')->falseLabel('Without a quiz')
                    ->queries(true: fn ($query) => $query->has('quiz'), false: fn ($query) => $query->doesntHave('quiz')),
                DateRangeFilter::make('created_at', 'Uploaded'),
            ])
            ->recordActions([EditAction::make(), DeleteAction::make()])
            ->toolbarActions([BulkExamAccess::action(), BulkActionGroup::make([DeleteBulkAction::make()])]);
    }
}
