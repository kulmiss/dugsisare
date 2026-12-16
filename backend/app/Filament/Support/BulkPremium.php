<?php

namespace App\Filament\Support;

use Filament\Actions\BulkAction;
use Filament\Notifications\Notification;
use Illuminate\Database\Eloquent\Collection;

/** "Make Premium" and "Make free" for the rows the admin ticked. */
class BulkPremium
{
    /** @return list<BulkAction> */
    public static function actions(): array
    {
        return [self::make(true), self::make(false)];
    }

    private static function make(bool $premium): BulkAction
    {
        return BulkAction::make($premium ? 'makePremium' : 'makeFree')
            ->label($premium ? 'Make Premium' : 'Make free')
            ->icon($premium ? 'heroicon-o-lock-closed' : 'heroicon-o-lock-open')
            ->requiresConfirmation()
            ->modalDescription($premium
                ? 'Students without Premium can no longer download these.'
                : 'Every signed-in student can open these.')
            ->action(function (Collection $records) use ($premium) {
                $n = 0;
                foreach ($records as $r) {
                    if ($r->is_premium !== $premium) {
                        $r->update(['is_premium' => $premium]);
                        $n++;
                    }
                }
                Notification::make()->title($n.' changed')->success()->send();
            })
            ->deselectRecordsAfterCompletion();
    }
}
