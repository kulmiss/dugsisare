<?php

namespace App\Filament\Resources\Users\RelationManagers;

use App\Filament\Support\RelatedRecords;
use App\Models\SentNotification;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;

/** Notifications sent to this student, also those to the student's grade or to everyone. */
class SentNotificationsRelationManager extends RelatedRecords
{
    protected static string $relationship = 'sentNotifications';

    protected static ?string $title = 'Notifications';

    public function table(Table $table): Table
    {
        return $table
            ->description('From the last '.SentNotification::KEEP_DAYS.' days. A phone that has notifications turned off does not show them.')
            ->defaultSort('id', 'desc')
            ->modifyQueryUsing(fn ($query) => $query->with('grade'))
            ->columns([
                TextColumn::make('title')->description(fn (SentNotification $record) => $record->body)->wrap(),
                TextColumn::make('type')->formatStateUsing(fn (string $state) => match ($state) {
                    'announcements' => 'Your message',
                    'new_content' => 'New papers and books',
                    'new_quizzes' => 'New quizzes',
                    'daily_reminder' => 'Study reminder',
                    'streak' => 'Streak warning',
                    'badge' => 'New badge (in the app only)',
                    default => $state,
                }),
                TextColumn::make('sent_to')->label('Sent to')->getStateUsing(fn (SentNotification $record) => match (true) {
                    $record->user_id !== null => 'This student',
                    $record->grade_id !== null => $record->grade?->name,
                    default => 'All students',
                }),
                TextColumn::make('created_at')->label('Sent')->dateTime('d M Y, g:i A', config('dugsi.timezone')),
            ]);
    }
}
