<?php

namespace App\Filament\Pages;

use App\Services\Push\Push;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\TextInput;
use Filament\Notifications\Notification;
use Filament\Pages\Page;
use Filament\Schemas\Components\Actions;
use Filament\Schemas\Components\EmbeddedSchema;
use Filament\Schemas\Components\Form;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Components\Text;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;

/** A custom push message to every student's phone. */
class SendNotification extends Page
{
    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedBellAlert;

    protected static string|\UnitEnum|null $navigationGroup = 'Students';

    protected static ?int $navigationSort = 3;

    protected static ?string $title = 'Send notification';

    public ?array $data = [];

    public function mount(): void
    {
        $this->form->fill();
    }

    public function form(Schema $schema): Schema
    {
        $enabled = app(Push::class)->enabled();

        return $schema->statePath('data')->components([
            Section::make('Message to all students')->schema([
                Text::make($enabled
                    ? 'Goes to every phone with the app and notifications allowed.'
                    : 'Push is not set up yet. Add the Firebase service-account file on the server (FIREBASE_CREDENTIALS) to send.')
                    ->color($enabled ? 'gray' : 'danger'),
                TextInput::make('title')->required()->maxLength(60),
                Textarea::make('body')->label('Message')->required()->rows(3)->maxLength(200),
            ]),
        ]);
    }

    public function content(Schema $schema): Schema
    {
        return $schema->components([
            Form::make([EmbeddedSchema::make('form')])
                ->id('form')
                ->livewireSubmitHandler('send')
                ->footer([Actions::make([Action::make('send')->label('Send to all students')->icon('heroicon-o-paper-airplane')->submit('send')])]),
        ]);
    }

    public function send(Push $push): void
    {
        $data = $this->form->getState();
        if (! $push->enabled()) {
            Notification::make()->title('Push is not set up yet')->body('Add FIREBASE_CREDENTIALS on the server first.')->danger()->send();

            return;
        }
        if (! $push->toTopic(Push::TOPIC_ANNOUNCEMENTS, trim($data['title']), trim($data['body']))) {
            Notification::make()->title('Could not send. Try again in a minute.')->danger()->send();

            return;
        }
        $this->form->fill();
        Notification::make()->title('Sent to all students')->success()->send();
    }
}
