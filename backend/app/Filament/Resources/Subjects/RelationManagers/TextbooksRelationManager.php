<?php

namespace App\Filament\Resources\Subjects\RelationManagers;

use App\Filament\Resources\Textbooks\Tables\TextbooksTable;
use App\Filament\Resources\Textbooks\TextbookResource;
use App\Filament\Support\RelatedRecords;
use Filament\Actions\CreateAction;
use Filament\Tables\Table;

/** Textbooks of this subject. */
class TextbooksRelationManager extends RelatedRecords
{
    protected static string $relationship = 'textbooks';

    protected static ?string $title = 'Textbooks';

    protected static ?string $relatedResource = TextbookResource::class;

    public function table(Table $table): Table
    {
        return TextbooksTable::configure($table)
            ->persistFiltersInSession(false)
            ->headerActions([
                CreateAction::make()->url(fn () => TextbookResource::getUrl('create', ['subject_id' => $this->getOwnerRecord()->getKey()])),
            ]);
    }
}
