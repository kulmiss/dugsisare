<?php

namespace App\Filament\Resources\Users\Schemas;

use Filament\Forms\Components\TextInput;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Schema;

class UserForm
{
    public static function configure(Schema $schema): Schema
    {
        return $schema->components([
            Section::make('Student')->columns(2)->schema([
                TextInput::make('name')->disabled()->dehydrated(false),
                TextInput::make('email')->disabled()->dehydrated(false),
                TextInput::make('last_seen_at')->label('Last seen')->disabled()->dehydrated(false),
                TextInput::make('premium_until')->label('Premium until')->disabled()->dehydrated(false)->placeholder('Free'),
                TextInput::make('banned_at')->label('Banned')->disabled()->dehydrated(false)->placeholder('No'),
            ]),
        ]);
    }
}
