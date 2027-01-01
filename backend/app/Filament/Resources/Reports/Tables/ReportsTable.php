<?php

namespace App\Filament\Resources\Reports\Tables;

use App\Filament\Resources\Quizzes\Schemas\QuestionForm;
use App\Filament\Support\QuestionColumn;
use App\Models\QuestionReport;
use Filament\Actions\Action;
use Filament\Actions\BulkAction;
use Filament\Actions\BulkActionGroup;
use Filament\Notifications\Notification;
use Filament\Support\Enums\Width;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Collection;

class ReportsTable
{
    public static function configure(Table $table): Table
    {
        return $table
            ->defaultSort('students', 'desc')
            ->striped()
            ->paginated([25, 50, 100])
            ->modifyQueryUsing(fn ($query) => $query->with('question.quiz.subject.grade'))
            ->emptyStateHeading('No reports')->emptyStateDescription('When a student reports a mistake in a question, it is listed here.')
            ->columns([
                TextColumn::make('question.quiz.title')->label('Exam')->searchable()
                    ->description(fn (QuestionReport $record) => $record->question->quiz->subject->grade->name),
                TextColumn::make('question.number')->label('No.')->placeholder('-'),
                QuestionColumn::make('question.prompt'),
                TextColumn::make('reason')->formatStateUsing(fn (string $state) => QuestionReport::REASONS[$state] ?? $state)->badge()->color('warning'),
                TextColumn::make('students')->sortable()->numeric(),
                TextColumn::make('reported_at')->label('Last report')->since()->sortable(),
            ])
            ->filters([SelectFilter::make('reason')->options(QuestionReport::REASONS)])
            ->recordActions([
                Action::make('correct')->label('Correct question')->icon('heroicon-o-pencil-square')->modalWidth(Width::FourExtraLarge)
                    ->schema(fn ($schema, QuestionReport $record) => $schema->columns(1)->record($record->question)->operation('edit')
                        ->components(QuestionForm::fields(fn () => $record->question->quiz_id)))
                    ->fillForm(fn (QuestionReport $record) => $record->question->only(['number', 'topic', 'prompt', 'image_path', 'options', 'correct_index', 'steps']))
                    ->modalSubmitActionLabel('Save and mark as fixed')
                    ->action(function (QuestionReport $record, array $data) {
                        $record->question->update($data);
                        self::fixed($record);
                        Notification::make()->title('Question corrected')->success()->send();
                    }),
                Action::make('fixed')->label('Mark as fixed')->icon('heroicon-o-check')->color('success')
                    ->visible(fn (QuestionReport $record) => $record->fixed_at === null)
                    ->action(fn (QuestionReport $record) => self::fixed($record)),
            ])
            ->toolbarActions([BulkActionGroup::make([
                BulkAction::make('fixedSelected')->label('Mark as fixed')->icon('heroicon-o-check')
                    ->action(fn (Collection $records) => $records->each(fn (QuestionReport $r) => self::fixed($r)))
                    ->deselectRecordsAfterCompletion(),
            ])]);
    }

    private static function fixed(QuestionReport $report): void
    {
        if ($report->fixed_at === null) {
            $report->update(['fixed_at' => now()]);
        }
    }
}
