<?php

namespace App\Filament\Resources\Users\Tables;

use App\Filament\Resources\Users\UserResource;
use Filament\Actions\EditAction;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\TernaryFilter;
use Filament\Tables\Table;

class UsersTable
{
    public static function configure(Table $table): Table
    {
        return $table
            ->defaultSort('created_at', 'desc')
            ->columns([
                TextColumn::make('name')->searchable()->sortable(),
                TextColumn::make('email')->searchable(),
                TextColumn::make('devices_count')->counts('devices')->label('Phones'),
                TextColumn::make('premium_until')->label('Premium until')->date('d M Y')->placeholder('Free')->sortable(),
                TextColumn::make('last_seen_at')->label('Last seen')->since()->sortable(),
                TextColumn::make('status')->badge()
                    ->getStateUsing(fn ($record) => $record->isBanned() ? 'Banned' : 'Active')
                    ->color(fn (string $state) => $state === 'Banned' ? 'danger' : 'success'),
                TextColumn::make('created_at')->label('Joined')->date('d M Y')->sortable(),
            ])
            ->filters([
                TernaryFilter::make('banned_at')->label('Banned')->nullable(),
            ])
            ->recordActions([EditAction::make()->label('Open'), ...UserResource::banActions()]);
    }
}
