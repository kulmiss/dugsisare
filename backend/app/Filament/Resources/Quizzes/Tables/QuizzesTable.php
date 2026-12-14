<?php

namespace App\Filament\Resources\Quizzes\Tables;

use App\Models\Quiz;
use Filament\Actions\Action;
use Filament\Actions\DeleteAction;
use Filament\Actions\EditAction;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;

class QuizzesTable
{
    public static function configure(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('title')->searchable(),
                TextColumn::make('subject.name'),
                TextColumn::make('questions_count')->counts('questions')->label('Questions'),
                TextColumn::make('status')->badge()
                    ->formatStateUsing(fn ($state) => $state === Quiz::APPROVED ? 'Approved' : 'Needs my review')
                    ->color(fn ($state) => $state === Quiz::APPROVED ? 'success' : 'warning'),
            ])
            ->filters([SelectFilter::make('status')->options([Quiz::NEEDS_REVIEW => 'Needs my review', Quiz::APPROVED => 'Approved'])])
            ->recordActions([
                Action::make('approve')->label('Approve')->icon('heroicon-o-check')
                    ->visible(fn (Quiz $r) => $r->status !== Quiz::APPROVED)
                    ->requiresConfirmation()
                    ->modalDescription('Students will see this quiz. Check every answer and source first.')
                    ->action(fn (Quiz $r) => $r->update(['status' => Quiz::APPROVED])),
                Action::make('unapprove')->label('Hide')->icon('heroicon-o-eye-slash')->color('gray')
                    ->visible(fn (Quiz $r) => $r->status === Quiz::APPROVED)
                    ->action(fn (Quiz $r) => $r->update(['status' => Quiz::NEEDS_REVIEW])),
                EditAction::make(),
                DeleteAction::make(),
            ]);
    }
}
