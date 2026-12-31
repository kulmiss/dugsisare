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
            ->modifyQueryUsing(fn ($query) => $query->with('subject.grade'))
            ->columns([
                SubjectFields::gradeColumn()->hiddenOn(ExamsRelationManager::class),
                TextColumn::make('subject.name')->sortable()->searchable()->hiddenOn(ExamsRelationManager::class),
                TextColumn::make('year')->sortable(),
                TextColumn::make('paper')->sortable()->formatStateUsing(fn ($state) => "Paper $state")
                    ->description(fn (Exam $record) => $record->is_demo ? 'Sample' : null),
                IconColumn::make('is_premium')->label('Premium')->boolean()
                    ->trueIcon('heroicon-o-lock-closed')->falseIcon('heroicon-o-lock-open'),
                TextColumn::make('solution_path')->label('Solutions')->badge()->placeholder('None')
                    ->formatStateUsing(fn (Exam $record) => $record->solution_is_premium ? 'Premium' : 'Free')
                    ->color(fn (Exam $record) => $record->solution_is_premium ? 'warning' : 'success'),
                TextColumn::make('file_size')->label('Size')->sortable()->formatStateUsing(fn ($state) => Number::fileSize((int) $state, 1)),
                TextColumn::make('download_count')->label('Downloads')->sortable()->numeric(),
                TextColumn::make('created_at')->label('Uploaded')->since()->sortable(),
            ])
            ->filters([
                ...SubjectFields::filters(hiddenOn: ExamsRelationManager::class),
                SelectFilter::make('year')->options(fn () => Exam::query()->distinct()->orderByDesc('year')->pluck('year', 'year')->all()),
                SelectFilter::make('paper')->options([1 => 'Paper 1', 2 => 'Paper 2']),
                TernaryFilter::make('is_premium')->label('Premium'),
                TernaryFilter::make('solution_path')->label('Solutions')->nullable()
                    ->trueLabel('With solutions')->falseLabel('Without solutions'),
                DateRangeFilter::make('created_at', 'Uploaded'),
            ])
            ->recordActions([EditAction::make(), DeleteAction::make()])
            ->toolbarActions([BulkActionGroup::make([...BulkPremium::actions(), DeleteBulkAction::make()])]);
    }
}
