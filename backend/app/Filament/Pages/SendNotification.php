<?php

namespace App\Filament\Pages;

use App\Models\Grade;
use App\Models\GroupMessage;
use App\Services\Push\Push;
use App\Support\Regions;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Forms\Components\Select;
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

/** A custom push message to all students, or to a group. One student: the button on the student's page. */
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

    /** @return list<TextInput|Textarea> */
    public static function messageFields(): array
    {
        return [
            TextInput::make('title')->required()->maxLength(60),
            Textarea::make('body')->label('Message')->required()->rows(3)->maxLength(200),
        ];
    }

    public function form(Schema $schema): Schema
    {
        $enabled = app(Push::class)->enabled();

        return $schema->statePath('data')->components([
            Section::make('Who gets it')
                ->description('Leave all three empty to send to all students. For one student, open the student under Students and press Send notification.')
                ->columns(3)
                ->schema([
                    Select::make('grade_ids')->label('Grade')->multiple()->live()->placeholder('All grades')
                        ->options(fn () => Grade::orderBy('sort_order')->pluck('name', 'id')->all()),
                    Select::make('regions')->label('Region')->multiple()->live()->placeholder('All regions')
                        ->options(Regions::ALL),
                    Select::make('premium')->label('Premium')->live()->placeholder('Premium and free')
                        ->options(['1' => 'Premium only', '0' => 'Free only']),
                    Text::make(fn () => $this->reachText())->columnSpanFull(),
                ]),
            Section::make('Message')->schema([
                ...($enabled ? [] : [
                    Text::make('Push is not set up yet. Add the Firebase service-account file on the server (FIREBASE_CREDENTIALS) to send.')->color('danger'),
                ]),
                ...self::messageFields(),
            ]),
        ]);
    }

    public function content(Schema $schema): Schema
    {
        return $schema->components([
            Form::make([EmbeddedSchema::make('form')])
                ->id('form')
                ->livewireSubmitHandler('review')
                ->footer([Actions::make([Action::make('review')->label('Send')->icon('heroicon-o-paper-airplane')->submit('review')])]),
            Section::make('Sent to groups')
                ->visible(fn () => GroupMessage::exists())
                ->poll(fn () => GroupMessage::whereNull('finished_at')->exists() ? '10s' : null)
                ->schema(fn () => GroupMessage::latest('id')->limit(10)->get()->map(fn (GroupMessage $m) => Text::make(self::statusText($m)))->all()),
        ]);
    }

    /** Checks the form, then asks before sending: a sent notification cannot be taken back. */
    public function review(): void
    {
        $this->form->validate();
        $this->mountAction('send');
    }

    public function sendAction(): Action
    {
        return Action::make('send')
            ->requiresConfirmation()
            ->modalHeading('Send this notification?')
            ->modalDescription(fn () => $this->reachText().' You cannot take it back.')
            ->modalSubmitActionLabel('Send')
            ->action(fn (Push $push) => $this->send($push));
    }

    private function send(Push $push): void
    {
        $data = $this->form->getState();
        if (! $push->enabled()) {
            Notification::make()->title('Push is not set up yet')->body('Add FIREBASE_CREDENTIALS on the server first.')->danger()->send();

            return;
        }
        $title = trim($data['title']);
        $body = trim($data['body']);

        if ($group = GroupMessage::forGroup($data)) {
            $total = $group->recipients()->count();
            if ($total === 0) {
                Notification::make()->title('No student in this group can get notifications')->warning()->send();

                return;
            }
            $group->fill(['title' => $title, 'body' => $body, 'total' => $total])->save();
            $done = 'Sending to '.self::students($total);
        } elseif ($push->toTopic(Push::TOPIC_ANNOUNCEMENTS, $title, $body)) {
            $done = 'Sent to all students';
        } else {
            Notification::make()->title('Could not send. Try again in a minute.')->danger()->send();

            return;
        }
        $this->form->fill();
        Notification::make()->title($done)->body($group ? 'It starts within a minute.' : null)->success()->send();
    }

    private function reachText(): string
    {
        $group = GroupMessage::forGroup($this->data ?? []);

        return $group
            ? "Goes to {$group->audience}: ".self::students($group->recipients()->count()).' with the app and notifications.'
            : 'Goes to all students: every phone with the app and notifications allowed.';
    }

    private static function statusText(GroupMessage $m): string
    {
        $status = match (true) {
            $m->finished_at !== null => "reached {$m->reached} of ".self::students($m->total),
            $m->last_user_id > 0 => "sending, {$m->reached} of ".self::students($m->total).' so far',
            default => 'waiting to start',
        };
        $at = $m->created_at->setTimezone(config('dugsi.timezone'))->format('d M Y, g:i A');

        return "{$at} · {$m->title} · {$m->audience} · {$status}";
    }

    private static function students(int $n): string
    {
        return $n.($n === 1 ? ' student' : ' students');
    }
}
