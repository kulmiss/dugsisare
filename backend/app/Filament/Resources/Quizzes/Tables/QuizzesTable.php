<?php

namespace App\Filament\Resources\Quizzes\Tables;

use App\Filament\Resources\Subjects\RelationManagers\QuizzesRelationManager;
use App\Filament\Support\BulkPremium;
use App\Filament\Support\DateRangeFilter;
use App\Filament\Support\SubjectFields;
use App\Models\Quiz;
use Filament\Actions\Action;
use Filament\Actions\BulkAction;
use Filament\Actions\BulkActionGroup;
use Filament\Actions\DeleteAction;
use Filament\Actions\DeleteBulkAction;
use Filament\Actions\EditAction;
use Filament\Notifications\Notification;
use Filament\Tables\Columns\IconColumn;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Filters\TernaryFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Collection;

class QuizzesTable
{
    public static function configure(Table $table): Table
    {
        return $table
            ->defaultSort('created_at', 'desc')
            ->striped()
            ->paginated([25, 50, 100])
            ->persistFiltersInSession()
            ->modifyQueryUsing(fn ($query) => $query->with('subject.grade'))
            ->columns([
                TextColumn::make('title')->searchable()->sortable()->wrap(),
                SubjectFields::gradeColumn()->hiddenOn(QuizzesRelationManager::class),
                TextColumn::make('subject.name')->sortable()->searchable()->hiddenOn(QuizzesRelationManager::class),
                TextColumn::make('questions_count')->counts('questions')->label('Questions')->sortable(),
                IconColumn::make('is_premium')->label('Premium')->boolean()
                    ->trueIcon('heroicon-o-lock-closed')->falseIcon('heroicon-o-lock-open'),
                TextColumn::make('time_limit_minutes')->label('Time')->suffix(' min')->placeholder('No limit')->sortable()->toggleable(),
                TextColumn::make('status')->label('In the app')->badge()
                    ->formatStateUsing(fn (Quiz $record) => $record->isLive() ? 'Live' : 'Hidden')
                    ->color(fn (Quiz $record) => $record->isLive() ? 'success' : 'gray')
                    // From before every quiz was an exam. Kept for the scores of the students who did it.
                    ->description(fn (Quiz $record) => $record->exam_id === null ? 'Old quiz, not an exam' : null),
                TextColumn::make('approved_at')->label('Live since')->dateTime('d M Y')->placeholder('-')->sortable()->toggleable(),
                TextColumn::make('created_at')->label('Added')->since()->sortable()->toggleable(isToggledHiddenByDefault: true),
            ])
            ->filters([
                SelectFilter::make('status')->label('In the app')->options([Quiz::APPROVED => 'Live', Quiz::NEEDS_REVIEW => 'Hidden']),
                ...SubjectFields::filters(hiddenOn: QuizzesRelationManager::class),
                TernaryFilter::make('is_premium')->label('Premium'),
                DateRangeFilter::make('created_at', 'Added'),
            ])
            ->recordActions([
                Action::make('approve')->label('Show')->icon('heroicon-o-eye')->color('gray')
                    ->visible(fn (Quiz $r) => $r->exam_id !== null && ! $r->isLive())
                    ->action(fn (Quiz $r) => $r->update(['status' => Quiz::APPROVED])),
                Action::make('unapprove')->label('Hide')->icon('heroicon-o-eye-slash')->color('gray')
                    ->visible(fn (Quiz $r) => $r->isLive())
                    ->action(fn (Quiz $r) => $r->update(['status' => Quiz::NEEDS_REVIEW])),
                EditAction::make(),
                DeleteAction::make(),
            ])
            ->toolbarActions([
                BulkActionGroup::make([
                    BulkAction::make('approveSelected')->label('Show')->icon('heroicon-o-eye')
                        ->requiresConfirmation()
                        ->modalDescription('Students will see these quizzes. Those with no questions or no exam are skipped.')
                        ->action(function (Collection $records) {
                            $done = 0;
                            $skipped = 0;
                            foreach ($records as $quiz) {
                                if ($quiz->status === Quiz::APPROVED) {
                                    continue;
                                }
                                if ($quiz->exam_id === null || ! $quiz->questions()->exists()) {
                                    $skipped++;

                                    continue;
                                }
                                $quiz->update(['status' => Quiz::APPROVED]);
                                $done++;
                            }
                            Notification::make()->success()
                                ->title($done.' shown'.($skipped ? ", $skipped skipped" : ''))->send();
                        })
                        ->deselectRecordsAfterCompletion(),
                    BulkAction::make('hideSelected')->label('Hide')->icon('heroicon-o-eye-slash')->color('gray')
                        ->requiresConfirmation()
                        ->modalDescription('Students will no longer see these quizzes.')
                        ->action(function (Collection $records) {
                            $n = 0;
                            foreach ($records as $quiz) {
                                if ($quiz->status === Quiz::APPROVED) {
                                    $quiz->update(['status' => Quiz::NEEDS_REVIEW]);
                                    $n++;
                                }
                            }
                            Notification::make()->success()->title($n.' hidden')->send();
                        })
                        ->deselectRecordsAfterCompletion(),
                    ...BulkPremium::actions(),
                    DeleteBulkAction::make(),
                ]),
            ]);
    }
}
