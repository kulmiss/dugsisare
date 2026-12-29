<?php

namespace App\Filament\Resources\Grades\RelationManagers;

use App\Filament\Resources\Users\Tables\UsersTable;
use App\Filament\Resources\Users\UserResource;
use App\Filament\Support\RelatedRecords;
use Filament\Tables\Table;

/** Students who picked this grade in the app. */
class StudentsRelationManager extends RelatedRecords
{
    protected static string $relationship = 'students';

    protected static ?string $title = 'Students';

    protected static ?string $relatedResource = UserResource::class;

    public function table(Table $table): Table
    {
        return UsersTable::configure($table)
            ->persistFiltersInSession(false);
    }
}
