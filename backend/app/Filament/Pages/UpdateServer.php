<?php

namespace App\Filament\Pages;

use App\Support\ServerUpdate;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Notifications\Notification;
use Filament\Pages\Page;
use Filament\Support\Icons\Heroicon;

/** One button that updates the live server to the newest version. */
class UpdateServer extends Page
{
    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedArrowPath;

    protected static string|\UnitEnum|null $navigationGroup = 'App';

    protected static ?int $navigationSort = 10;

    protected static ?string $title = 'Update';

    protected static ?string $slug = 'update';

    protected string $view = 'filament.pages.update-server';

    protected function getHeaderActions(): array
    {
        return [
            Action::make('update')
                ->label('Update now')
                ->icon(Heroicon::OutlinedArrowPath)
                ->disabled(fn (ServerUpdate $update) => $update->busy())
                ->requiresConfirmation()
                ->modalHeading('Update the server?')
                ->modalDescription('This gets the newest version, backs up the database and goes live. The site and the app pause for about a minute.')
                ->modalSubmitActionLabel('Update now')
                ->action(function (ServerUpdate $update) {
                    $update->queue()
                        ? Notification::make()->title('Update requested')->body('It starts within a minute.')->success()->send()
                        : Notification::make()->title('An update is already running')->warning()->send();
                }),
        ];
    }

    protected function getViewData(): array
    {
        $update = app(ServerUpdate::class);
        $status = $update->status();

        return [
            'version' => $update->version(),
            's' => $status,
            'busy' => in_array($status['state'], [ServerUpdate::QUEUED, ServerUpdate::RUNNING], true),
            // Cron runs every minute. Still waiting after three means it does not run.
            'cronLate' => $status['state'] === ServerUpdate::QUEUED && $status['at']?->lt(now()->subMinutes(3)),
        ];
    }
}
