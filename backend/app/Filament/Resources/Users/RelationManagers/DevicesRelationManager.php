<?php

namespace App\Filament\Resources\Users\RelationManagers;

use App\Models\Device;
use Filament\Actions\Action;
use Filament\Resources\RelationManagers\RelationManager;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;

/** Phones where this student is signed in. */
class DevicesRelationManager extends RelationManager
{
    protected static string $relationship = 'devices';

    protected static ?string $title = 'Signed-in phones';

    public function isReadOnly(): bool
    {
        return false;
    }

    public function table(Table $table): Table
    {
        return $table
            ->defaultSort('last_seen_at', 'desc')
            ->columns([
                TextColumn::make('model')->placeholder('Unknown phone'),
                TextColumn::make('last_seen_at')->label('Last seen')->since()->sortable(),
                TextColumn::make('created_at')->label('Signed in')->dateTime('d M Y'),
            ])
            ->recordActions([
                Action::make('signOut')->label('Sign out')->icon('heroicon-o-arrow-right-start-on-rectangle')
                    ->color('danger')->requiresConfirmation()
                    ->action(fn (Device $record) => $record->signOut()),
            ]);
    }
}
