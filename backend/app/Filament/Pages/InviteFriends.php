<?php

namespace App\Filament\Pages;

use App\Filament\Resources\Users\UserResource;
use App\Filament\Support\CsvExport;
use App\Filament\Widgets\InviteStats;
use App\Models\Invite;
use App\Services\Invites\Invites;
use App\Support\Settings;
use App\Support\UploadLimit;
use BackedEnum;
use Closure;
use Filament\Actions\Action;
use Filament\Forms\Components\FileUpload;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Notifications\Notification;
use Filament\Pages\Page;
use Filament\Schemas\Components\Actions;
use Filament\Schemas\Components\EmbeddedSchema;
use Filament\Schemas\Components\EmbeddedTable;
use Filament\Schemas\Components\Form;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Components\Utilities\Get;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Concerns\InteractsWithTable;
use Filament\Tables\Contracts\HasTable;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;

/** The switch, the free days, where the link goes, and who invited whom. */
class InviteFriends extends Page implements HasTable
{
    use InteractsWithTable;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedGift;

    protected static string|\UnitEnum|null $navigationGroup = 'Students';

    protected static ?int $navigationSort = 4;

    protected static ?string $title = 'Invite friends';

    protected static ?string $slug = 'invite-friends';

    public ?array $data = [];

    public const STATUSES = [
        Invite::REWARDED => 'Reward given',
        Invite::WAITING => 'In progress',
        Invite::SAME_PHONE => 'Not counted: same phone',
        Invite::OLD_STUDENT => 'Not counted: old student',
    ];

    public function mount(Settings $settings, Invites $invites): void
    {
        $all = array_filter($settings->all(), fn (string $k) => str_starts_with($k, 'invite_') || in_array($k, ['play_url', 'app_store_url', 'apk_url', 'android_sha256'], true), ARRAY_FILTER_USE_KEY);
        $this->form->fill([
            ...$all,
            'invite_on' => (bool) $all['invite_on'],
            'invite_limit_on' => (bool) $all['invite_limit_on'],
            'invite_pictures' => $invites->uploads(),
        ]);
    }

    public function form(Schema $schema): Schema
    {
        $days = fn (string $name, string $label, string $help, int $least = 1, int $most = 30) => TextInput::make($name)->label($label)->helperText($help)
            ->integer()->required()->minValue($least)->maxValue($most);
        $address = fn (string $name, string $label, string $help) => TextInput::make($name)->label($label)->helperText($help)->url()->startsWith(['https://'])->maxLength(250)
            ->validationMessages(['starts_with' => 'The address must start with https://']);
        $picture = fn (string $name) => FileUpload::make($name)->disk('content')->directory('invite')->visibility('private')->previewable(false)
            ->acceptedFileTypes(['image/png', 'image/jpeg', 'image/webp'])->maxSize(fn () => UploadLimit::kb(2 * 1024));

        return $schema->statePath('data')->components([
            Section::make('Reward')->columns(2)->schema([
                Toggle::make('invite_on')->label('Invite friends')->onColor('success')->offColor('danger')->columnSpanFull()
                    ->helperText('Off: hidden in the app, and new invites are not counted. Days already given stay. Switch it on when the app is on Google Play.'),
                $days('invite_days_inviter', 'Free days for the student who invites', 'Given for each friend.'),
                $days('invite_days_friend', 'Free days for the friend', 'Given once.'),
                $days('invite_questions', 'Questions the friend must answer', '0: signing in with the link is enough.', 0, 50),
                Toggle::make('invite_limit_on')->label('Limit for one student')->live()
                    ->helperText('Stops fake accounts from earning endless Premium. Off: no limit.'),
                $days('invite_max_days', 'Most days one student can earn', 'After this, only the friend gets days.', 1, 365)
                    ->visible(fn (Get $get) => (bool) $get('invite_limit_on')),
            ]),
            Section::make('Where the link goes')->columns(2)->schema([
                $address('play_url', 'Google Play address', 'Empty: Android students get the APK.')
                    ->rule(fn () => function (string $attribute, $value, Closure $fail) {
                        if (! str_starts_with((string) $value, 'https://play.google.com/store/apps/details?id=')) {
                            $fail('Copy the address of the app page on Google Play. It starts with https://play.google.com/store/apps/details?id=');
                        }
                    }),
                $address('app_store_url', 'App Store address', 'Empty: iPhone students see "Coming soon".'),
                $address('apk_url', 'APK address', 'Used until the Google Play address is filled in.'),
                Textarea::make('android_sha256')->label('SHA-256 of the app signing key')->rows(2)->maxLength(500)
                    ->helperText('Lets Android open the links in the app at once. Play Console > your app > App integrity > App signing. More than one: each on its own line.')
                    ->dehydrateStateUsing(fn ($state) => filled($state) ? strtoupper(implode("\n", self::keys($state))) : null)
                    ->rule(fn () => function (string $attribute, $value, Closure $fail) {
                        foreach (self::keys((string) $value) as $key) {
                            if (! preg_match('/^([0-9a-f]{2}:){31}[0-9a-f]{2}$/i', $key)) {
                                $fail('A SHA-256 has 32 pairs with colons between them, like 1A:2B:3C. The SHA-1 is shorter and does not work here.');

                                return;
                            }
                        }
                    }),
            ]),
            Section::make('Message and pictures')->columns(2)->schema([
                Textarea::make('invite_message')->label('Message')->rows(3)->maxLength(300)->columnSpanFull()
                    ->placeholder(fn (Invites $invites) => $invites->defaultMessage())
                    ->helperText('The link is added at the end. It can be in Somali. Empty: our own words, always with the right number of days.'),
                $picture('invite_link_picture')->label('Your own picture for the link')->helperText('1200 x 630 pixels. Empty: ours.'),
                $picture('invite_pictures')->label('Your own pictures for a Status')->multiple()->maxFiles(6)->reorderable()
                    ->helperText('1080 x 1920 pixels, up to 6. Students can pick these beside ours.'),
            ]),
        ]);
    }

    /** @return list<string> */
    private static function keys(string $typed): array
    {
        return array_values(array_filter(preg_split('/[\s,]+/', $typed)));
    }

    public function table(Table $table): Table
    {
        return $table
            ->query(Invite::query()->with(['inviter', 'friend']))
            ->heading('Who invited whom')
            ->defaultSort('id', 'desc')
            ->paginated([10, 25, 50, 100])
            ->emptyStateHeading('No invites yet')->emptyStateDescription('A student who comes with the link of another one is listed here.')
            ->columns([
                self::student('inviter', 'Student')->weight('medium'),
                self::student('friend', 'Invited'),
                TextColumn::make('created_at')->label('Joined')->dateTime('d M Y')->sortable(),
                TextColumn::make('source')->label('Came from')->formatStateUsing(fn (string $state) => Invite::SOURCES[$state] ?? $state),
                TextColumn::make('answered')->label('Questions')->numeric()
                    ->visible(fn () => app(Invites::class)->terms()['questions'] > 0),
                TextColumn::make('status')->badge()
                    ->formatStateUsing(fn (Invite $record) => $record->status === Invite::REWARDED && ! $record->inviter_days ? 'Friend only' : self::STATUSES[$record->status])
                    ->color(fn (string $state) => match ($state) {
                        Invite::REWARDED => 'success',
                        Invite::WAITING => 'warning',
                        default => 'danger',
                    }),
                TextColumn::make('days')->state(fn (Invite $record) => $record->status === Invite::REWARDED ? "{$record->inviter_days} + {$record->friend_days}" : '-'),
            ])
            ->filters([SelectFilter::make('status')->options(self::STATUSES)])
            ->headerActions([CsvExport::action('invites', [
                'Student' => fn (Invite $i) => $i->inviter?->name,
                'Invited' => fn (Invite $i) => $i->friend?->name,
                'Joined' => fn (Invite $i) => $i->created_at,
                'Came from' => fn (Invite $i) => Invite::SOURCES[$i->source] ?? $i->source,
                'Status' => fn (Invite $i) => self::STATUSES[$i->status],
                'Days for the student' => fn (Invite $i) => $i->inviter_days,
                'Days for the friend' => fn (Invite $i) => $i->friend_days,
            ])]);
    }

    private static function student(string $who, string $label): TextColumn
    {
        return TextColumn::make("$who.name")->label($label)->searchable()->placeholder('Deleted account')
            ->url(fn (Invite $record) => $record->$who ? UserResource::getUrl('edit', ['record' => $record->$who]) : null);
    }

    protected function getHeaderWidgets(): array
    {
        return [InviteStats::class];
    }

    public function content(Schema $schema): Schema
    {
        return $schema->components([
            Form::make([EmbeddedSchema::make('form')])
                ->id('form')
                ->livewireSubmitHandler('save')
                ->footer([Actions::make([Action::make('save')->label('Save')->submit('save')])]),
            EmbeddedTable::make(),
        ]);
    }

    public function save(Settings $settings): void
    {
        $data = $this->form->getState();
        $data['invite_on'] = $data['invite_on'] ? '1' : '0';
        $data['invite_limit_on'] = $data['invite_limit_on'] ? '1' : '0';
        $data['invite_pictures'] = $data['invite_pictures'] ? json_encode(array_values($data['invite_pictures'])) : null;
        $settings->set($data);
        Notification::make()->title('Saved')->success()->send();
    }
}
