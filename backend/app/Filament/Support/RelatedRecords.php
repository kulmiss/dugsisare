<?php

namespace App\Filament\Support;

use Filament\Resources\RelationManagers\RelationManager;
use Illuminate\Database\Eloquent\Model;

/** A list of related records below the form of an admin page. Its tab shows how many there are. */
abstract class RelatedRecords extends RelationManager
{
    public static function getBadge(Model $ownerRecord, string $pageClass): ?string
    {
        return (string) $ownerRecord->{static::getRelationshipName()}()->count();
    }
}
