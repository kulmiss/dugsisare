<?php

namespace App\Filament\Support;

use App\Filament\Resources\Quizzes\QuizResource;
use App\Filament\Resources\Users\UserResource;
use App\Models\QuizAttempt;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;

/** Finished quizzes: on a student's page (which quiz) and on a quiz's page (which student). View only. */
class QuizAttemptsTable
{
    public static function forStudent(Table $table): Table
    {
        return self::configure($table, [
            TextColumn::make('quiz_title')->label('Quiz')->searchable()->wrap()
                // The quiz may be deleted since; the attempt keeps its title.
                ->url(fn (QuizAttempt $record) => $record->quiz_id ? QuizResource::getUrl('edit', ['record' => $record->quiz_id]) : null),
            TextColumn::make('subject.name')->placeholder('-'),
        ], ['subject']);
    }

    public static function forQuiz(Table $table): Table
    {
        return self::configure($table, [
            TextColumn::make('user.name')->label('Student')->searchable()
                ->url(fn (QuizAttempt $record) => UserResource::studentUrl($record->user)),
            TextColumn::make('user.email')->label('Email')->searchable(),
        ], ['user']);
    }

    private static function configure(Table $table, array $columns, array $with): Table
    {
        return $table
            ->defaultSort('completed_at', 'desc')
            ->striped()
            ->paginated([10, 25, 50])
            ->modifyQueryUsing(fn ($query) => $query->with($with))
            ->columns([
                ...$columns,
                TextColumn::make('mode')->badge()->color('gray')->formatStateUsing(fn (string $state) => ucfirst($state)),
                TextColumn::make('correct')->label('Score')
                    ->formatStateUsing(fn (QuizAttempt $record) => "{$record->correct}/{$record->total} ({$record->percent()}%)"),
                TextColumn::make('completed_at')->label('Done')->dateTime('d M Y H:i', config('dugsi.timezone'))->sortable(),
            ])
            ->filters([
                SelectFilter::make('mode')->options(['practice' => 'Practice', 'exam' => 'Exam', 'topic' => 'Topic', 'mistakes' => 'My mistakes', 'saved' => 'Saved questions', 'mixed' => 'Mixed exam']),
            ]);
    }
}
