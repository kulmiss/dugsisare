<?php

namespace App\Filament\Resources\Users\Pages;

use App\Filament\Resources\Users\UserResource;
use App\Models\User;
use App\Services\Premium\PremiumService;
use Carbon\CarbonImmutable;
use Filament\Actions\Action;
use Filament\Forms\Components\DatePicker;
use Filament\Forms\Components\TextInput;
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
            Action::make('grantPremium')->label('Give Premium')->icon('heroicon-o-star')
                ->schema([
                    DatePicker::make('until')->label('Premium until (end of this day)')->required()->minDate(now(config('dugsi.timezone'))->toDateString())->native(false)
                        ->maxDate(PremiumService::LAST_DATE),
                    TextInput::make('note')->maxLength(200),
                ])
                ->action(function (User $record, array $data) {
                    $p = app(PremiumService::class)->grant($record, CarbonImmutable::parse($data['until']), $data['note'] ?? null);
                    $record->refresh();
                    Notification::make()->title('Premium until '.$p->period_end->setTimezone(config('dugsi.timezone'))->format('d M Y'))->success()->send();
                }),
            ...UserResource::banActions(),
        ];
    }
}
