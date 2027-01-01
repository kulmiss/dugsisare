<?php

namespace App\Filament\Resources\Exams\Tables;

use App\Filament\Resources\Subjects\RelationManagers\ExamsRelationManager;
use App\Filament\Support\BulkPremium;
use App\Filament\Support\DateRangeFilter;
use App\Filament\Support\SubjectFields;
use App\Models\Exam;
use Filament\Actions\BulkActionGroup;
use Filament\Actions\DeleteAction;
use Filament\Actions\DeleteBulkAction;
use Filament\Actions\EditAction;
use Filament\Tables\Columns\IconColumn;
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
            ->paginated([25, 50, 100])
            ->persistFiltersInSession()
            ->modifyQueryUsing(fn ($query) => $query->with(['subject.grade', 'quiz' => fn ($q) => $q->withCount('questions')]))
            ->columns([
                SubjectFields::gradeColumn()->hiddenOn(ExamsRelationManager::class),
                TextColumn::make('subject.name')->sortable()->searchable()->hiddenOn(ExamsRelationManager::class),
                TextColumn::make('year')->sortable()
                    ->description(fn (Exam $record) => $record->is_demo ? 'Sample' : null),
                IconColumn::make('is_premium')->label('Premium')->boolean()
                    ->trueIcon('heroicon-o-lock-closed')->falseIcon('heroicon-o-lock-open'),
                TextColumn::make('quiz.questions_count')->label('Quiz')->badge()->placeholder('None')
                    ->formatStateUsing(fn (Exam $record, $state) => "$state questions, ".($record->quiz->isLive() ? ($record->quiz->is_premium ? 'Premium' : 'free') : 'hidden'))
                    ->color(fn (Exam $record) => ! $record->quiz->isLive() ? 'gray' : ($record->quiz->is_premium ? 'warning' : 'success')),
                TextColumn::make('solution_path')->label('Solutions')->badge()->placeholder('None')
                    ->formatStateUsing(fn (Exam $record) => $record->solution_is_premium ? 'Premium' : 'Free')
                    ->color(fn (Exam $record) => $record->solution_is_premium ? 'warning' : 'success'),
                TextColumn::make('file_size')->label('Size')->sortable()->formatStateUsing(fn (Exam $record, $state) => $record->file_path ? Number::fileSize((int) $state, 1) : 'No PDF'),
                TextColumn::make('download_count')->label('Downloads')->sortable()->numeric(),
                TextColumn::make('created_at')->label('Uploaded')->since()->sortable(),
            ])
            ->filters([
                ...SubjectFields::filters(hiddenOn: ExamsRelationManager::class),
                SelectFilter::make('year')->options(fn () => Exam::query()->distinct()->orderByDesc('year')->pluck('year', 'year')->all()),
                TernaryFilter::make('is_premium')->label('Premium'),
                TernaryFilter::make('solution_path')->label('Solutions')->nullable()
                    ->trueLabel('With solutions')->falseLabel('Without solutions'),
                TernaryFilter::make('quiz')->label('Quiz')->trueLabel('With a quiz')->falseLabel('Without a quiz')
                    ->queries(true: fn ($query) => $query->has('quiz'), false: fn ($query) => $query->doesntHave('quiz')),
                DateRangeFilter::make('created_at', 'Uploaded'),
            ])
            ->recordActions([EditAction::make(), DeleteAction::make()])
            ->toolbarActions([BulkActionGroup::make([...BulkPremium::actions(), DeleteBulkAction::make()])]);
    }
}
