<?php

namespace App\Filament\Resources\Users\Pages;

use App\Filament\Resources\Users\UserResource;
use App\Models\User;
use Filament\Actions\Action;
use Filament\Notifications\Notification;
use Filament\Resources\Pages\EditRecord;

class EditUser extends EditRecord
{
    protected static string $resource = UserResource::class;

    protected function getHeaderActions(): array
    {
        return [
            Action::make('signOutAll')->label('Sign out all phones')->color('gray')
                ->icon('heroicon-o-arrow-right-start-on-rectangle')
                ->requiresConfirmation()
                ->action(function (User $record) {
                    $record->signOutEverywhere();
                    Notification::make()->title('Signed out on all phones')->success()->send();
                }),
            ...UserResource::banActions(),
        ];
    }
}
