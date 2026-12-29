<?php

namespace App\Filament\Resources\Users\Pages;

use App\Filament\Pages\SendNotification;
use App\Filament\Resources\Users\UserResource;
use App\Models\User;
use App\Services\Premium\PremiumService;
use App\Services\Push\Push;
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
            Action::make('notify')->label('Send notification')->icon('heroicon-o-bell-alert')
                ->disabled(fn (User $record, Push $push) => self::cannotNotify($record, $push) !== null)
                ->tooltip(fn (User $record, Push $push) => self::cannotNotify($record, $push))
                ->modalHeading(fn (User $record) => "Send notification to {$record->name}")
                ->modalSubmitActionLabel('Send')
                ->schema(SendNotification::messageFields())
                ->action(function (User $record, array $data, Push $push) {
                    $sent = $push->toUser($record, trim($data['title']), trim($data['body']), ['type' => Push::TOPIC_ANNOUNCEMENTS]);
                    $sent > 0
                        ? Notification::make()->title("Sent to {$record->name}")->success()->send()
                        : Notification::make()->title('Could not send')->body('The app may be removed from the phone. If not, try again in a minute.')->danger()->send();
                }),
            Action::make('signOutAll')->label('Sign out all phones')->color('gray')
                ->icon('heroicon-o-arrow-right-start-on-rectangle')
                ->requiresConfirmation()
                ->action(function (User $record) {
                    $record->signOutEverywhere();
                    Notification::make()->title('Signed out on all phones')->success()->send();
                }),
            Action::make('grantPremium')->label('Give Premium')->icon('heroicon-o-star')
                ->schema([
                    DatePicker::make('until')->label('Premium until (end of this day)')->required()->minDate(now(config('dugsi.timezone'))->toDateString())->native(false)->closeOnDateSelection()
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

    /** Why this student cannot get a notification. Null when they can. */
    private static function cannotNotify(User $student, Push $push): ?string
    {
        return match (true) {
            ! $push->enabled() => 'Push is not set up on the server yet.',
            $student->pushTokens() === [] => 'This student has no signed-in phone that can get notifications.',
            default => null,
        };
    }
}
