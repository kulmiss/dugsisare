<?php

namespace App\Filament\Resources\Exams\Tables;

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
            ->columns([
                TextColumn::make('subject.name')->sortable()->searchable(),
                TextColumn::make('year')->sortable(),
                TextColumn::make('paper')->formatStateUsing(fn ($state) => "Paper $state"),
                IconColumn::make('is_premium')->label('Premium')->boolean()
                    ->trueIcon('heroicon-o-lock-closed')->falseIcon('heroicon-o-lock-open'),
                TextColumn::make('file_size')->label('Size')->formatStateUsing(fn ($state) => Number::fileSize((int) $state, 1)),
                TextColumn::make('download_count')->label('Downloads')->sortable()->numeric(),
                TextColumn::make('created_at')->label('Uploaded')->since()->sortable(),
            ])
            ->filters([
                SelectFilter::make('subject')->relationship('subject', 'name'),
                TernaryFilter::make('is_premium')->label('Premium'),
            ])
            ->recordActions([EditAction::make(), DeleteAction::make()])
            ->toolbarActions([BulkActionGroup::make([DeleteBulkAction::make()])]);
    }
}
