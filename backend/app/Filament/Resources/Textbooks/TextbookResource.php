<?php

namespace App\Filament\Resources\Textbooks;

use App\Filament\Resources\Textbooks\Pages\CreateTextbook;
use App\Filament\Resources\Textbooks\Pages\EditTextbook;
use App\Filament\Resources\Textbooks\Pages\ListTextbooks;
use App\Filament\Resources\Textbooks\Schemas\TextbookForm;
use App\Filament\Resources\Textbooks\Tables\TextbooksTable;
use App\Models\Textbook;
use BackedEnum;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Table;

class TextbookResource extends Resource
{
    protected static ?string $model = Textbook::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedBookOpen;

    protected static string|\UnitEnum|null $navigationGroup = 'Content';

    protected static ?int $navigationSort = 3;

    public static function form(Schema $schema): Schema
    {
        return TextbookForm::configure($schema);
    }

    public static function table(Table $table): Table
    {
        return TextbooksTable::configure($table);
    }

    public static function getRelations(): array
    {
        return [
            //
        ];
    }

    public static function getPages(): array
    {
        return [
            'index' => ListTextbooks::route('/'),
            'create' => CreateTextbook::route('/create'),
            'edit' => EditTextbook::route('/{record}/edit'),
        ];
    }
}
