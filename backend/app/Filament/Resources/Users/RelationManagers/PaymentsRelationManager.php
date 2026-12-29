<?php

namespace App\Filament\Resources\Users\RelationManagers;

use App\Filament\Resources\Payments\PaymentResource;
use App\Filament\Resources\Payments\Tables\PaymentsTable;
use App\Filament\Support\RelatedRecords;
use Filament\Tables\Table;

/** Everything this student paid or tried to pay. */
class PaymentsRelationManager extends RelatedRecords
{
    protected static string $relationship = 'payments';

    protected static ?string $title = 'Payments';

    protected static ?string $relatedResource = PaymentResource::class;

    public function table(Table $table): Table
    {
        return PaymentsTable::configure($table)
            ->persistFiltersInSession(false);
    }
}
