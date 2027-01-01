<?php

namespace App\Filament\Resources\Quizzes\RelationManagers;

use App\Filament\Resources\Quizzes\Schemas\QuestionForm;
use App\Filament\Support\QuestionColumn;
use App\Filament\Support\RelatedRecords;
use App\Models\QuizQuestion;
use Filament\Actions\CreateAction;
use Filament\Actions\DeleteAction;
use Filament\Actions\EditAction;
use Filament\Schemas\Schema;
use Filament\Support\Enums\Width;
use Filament\Tables\Columns\IconColumn;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;

/** The questions of one exam. */
class QuestionsRelationManager extends RelatedRecords
{
    protected static string $relationship = 'questions';

    protected static ?string $title = 'Questions';

    public function form(Schema $schema): Schema
    {
        return $schema->columns(1)->components(QuestionForm::fields(fn () => $this->getOwnerRecord()->getKey()));
    }

    public function table(Table $table): Table
    {
        return $table
            ->recordTitle(fn (QuizQuestion $record) => "question $record->number")
            ->modelLabel('question')
            ->striped()
            ->paginated([25, 50, 100])
            ->modifyQueryUsing(fn ($query) => $query->withSum(['reports as reports_open' => fn ($q) => $q->open()], 'students'))
            ->columns([
                TextColumn::make('number')->label('No.')->sortable()->placeholder('-'),
                QuestionColumn::make('prompt'),
                TextColumn::make('topic')->searchable()->placeholder('-')->badge()->color('gray'),
                TextColumn::make('correct_index')->label('Answer')->formatStateUsing(fn (QuizQuestion $record) => QuestionColumn::answer($record)),
                IconColumn::make('image_path')->label('Picture')->icon(fn ($state) => $state ? 'heroicon-o-photo' : null)->color('gray'),
                TextColumn::make('reports_open')->label('Reports')->badge()->color('danger')->placeholder('-'),
            ])
            ->filters([
                SelectFilter::make('topic')->options(fn () => $this->getOwnerRecord()->questions()->reorder()->whereNotNull('topic')
                    ->distinct()->orderBy('topic')->pluck('topic', 'topic')->all()),
            ])
            ->headerActions([CreateAction::make()->label('Add question')->modalWidth(Width::FourExtraLarge)])
            ->recordActions([
                EditAction::make()->modalWidth(Width::FourExtraLarge),
                DeleteAction::make()->modalDescription('It leaves the quiz. Scores of students who answered it stay as they are.'),
            ]);
    }
}
