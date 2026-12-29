<?php

namespace App\Filament\Resources\Textbooks\Pages;

use App\Filament\Resources\Textbooks\TextbookResource;
use App\Filament\Support\SubjectFields;
use Filament\Actions\DeleteAction;
use Filament\Resources\Pages\EditRecord;

class EditTextbook extends EditRecord
{
    protected static string $resource = TextbookResource::class;

    protected function getHeaderActions(): array
    {
        return [
            SubjectFields::openAction(),
            DeleteAction::make(),
        ];
    }
}
