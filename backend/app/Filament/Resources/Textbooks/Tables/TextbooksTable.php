<?php

namespace App\Filament\Resources\Textbooks\Tables;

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

class TextbooksTable
{
    public static function configure(Table $table): Table
    {
        return $table
            ->defaultSort('sort_order')
            ->columns([
                TextColumn::make('title')->searchable()->sortable()->wrap(),
                TextColumn::make('subject.name')->sortable(),
                IconColumn::make('is_premium')->label('Premium')->boolean()
                    ->trueIcon('heroicon-o-lock-closed')->falseIcon('heroicon-o-lock-open'),
                TextColumn::make('file_size')->label('Size')->formatStateUsing(fn ($state) => Number::fileSize((int) $state, 1)),
                TextColumn::make('source_url')->label('Source')->limit(30)->url(fn ($record) => $record->source_url, true)->toggleable(),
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
