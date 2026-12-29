<?php

namespace App\Filament\Resources\Textbooks\Schemas;

use App\Filament\Support\PdfUpload;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Schema;

class TextbookForm
{
    public static function configure(Schema $schema): Schema
    {
        return $schema->components([
            Section::make('Textbook')->columns(2)->schema([
                Select::make('subject_id')->label('Subject')
                    ->relationship('subject', 'name')->preload()->searchable()->required(),
                TextInput::make('title')->required()->maxLength(200),
                TextInput::make('source_url')->label('Source link (optional)')->url()->maxLength(1024)
                    ->helperText('Where this book came from, for your records. Students do not see it.')
                    ->columnSpanFull(),
                Toggle::make('is_premium')->label('Premium')->helperText('Off = free for everyone.'),
                TextInput::make('sort_order')->integer()->minValue(0)->maxValue(65535)->default(0)
                    ->dehydrateStateUsing(fn ($state) => (int) $state) // left empty = 0
                    ->label('Order in list'),
                PdfUpload::make('textbooks')->required()->columnSpanFull(),
            ]),
        ]);
    }
}
