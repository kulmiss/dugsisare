<?php

namespace App\Filament\Pages;

use App\Support\Access;
use App\Support\Features;
use App\Support\Settings;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Forms\Components\ToggleButtons;
use Filament\Notifications\Notification;
use Filament\Pages\Page;
use Filament\Schemas\Components\Actions;
use Filament\Schemas\Components\EmbeddedSchema;
use Filament\Schemas\Components\Form;
use Filament\Schemas\Components\Group;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Components\Text;
use Filament\Schemas\Components\Utilities\Get;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;

/** Turn any app feature on or off, and make it Free or Premium. Phones pick up a change when the app opens or comes back. */
class FeatureSwitches extends Page
{
    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedAdjustmentsHorizontal;

    protected static string|\UnitEnum|null $navigationGroup = 'App';

    protected static ?string $title = 'Features';

    protected static ?string $slug = 'features';

    public ?array $data = [];

    /** Sections on the page: title => feature keys. */
    public const GROUPS = [
        'Content' => ['exams', 'quizzes', 'solutions', 'textbooks', 'topics', 'mistakes', 'saved_questions', 'mixed_exam', 'offline_quizzes', 'downloads'],
        'Premium' => ['premium_purchase', 'season_plan'],
        'Progress' => ['progress', 'study_plan', 'streaks', 'exam_countdown'],
        'Notifications' => ['notify_new_content', 'notify_new_quizzes', 'notify_daily_reminder', 'notify_streak'],
        'Other' => ['rating_prompt', 'share_app'],
    ];

    /** What the buttons say. Exams and books can also be set one by one. */
    private const CHOICES = [Access::FREE => 'Free', Access::PREMIUM => 'Premium', Access::CHOOSE => 'Choose per exam'];

    public function mount(Features $features, Access $access, Settings $settings): void
    {
        $this->form->fill($features->all() + ['access' => $access->all(), 'free_questions' => $settings->freeQuestions()]);
    }

    public function form(Schema $schema): Schema
    {
        $sections = [];
        foreach (self::GROUPS as $title => $keys) {
            $fields = [];
            foreach ($keys as $k) {
                $fields[] = Group::make(array_filter([
                    Toggle::make($k)->label(Features::ALL[$k][0])
                        ->helperText(Features::ALL[$k][1] ?: null)
                        ->onColor('success')->offColor('danger')->live(),
                    isset(Access::DEFAULTS[$k]) ? self::choice($k) : null,
                    $k === 'quizzes' ? TextInput::make('free_questions')->label('Free questions in each Premium quiz')->integer()->required()->minValue(0)->maxValue(200)
                        ->helperText('Students without Premium can try this many, in Practice only. 0 = none.')
                        ->visible(fn (Get $get) => $get('quizzes') && $get('access.quizzes') !== Access::FREE) : null,
                ]));
            }
            $sections[] = Section::make($title)->columns(2)->schema($fields);
        }

        return $schema->statePath('data')->components([
            Section::make()->schema([
                Text::make('Students see a change the next time they open the app or come back to it. Off means hidden in the app and refused by the server. Premium means only for students who paid.')
                    ->color('gray'),
            ]),
            ...$sections,
        ]);
    }

    private static function choice(string $section): ToggleButtons
    {
        $choices = array_intersect_key(self::CHOICES, array_flip(Access::choices($section)));
        if ($section === 'textbooks') {
            $choices[Access::CHOOSE] = 'Choose per book';
        }

        return ToggleButtons::make("access.$section")->hiddenLabel()->inline()->grouped()->required()
            ->options($choices)
            ->colors([Access::FREE => 'success', Access::PREMIUM => 'warning', Access::CHOOSE => 'gray'])
            ->visible(fn (Get $get) => (bool) $get($section));
    }

    public function content(Schema $schema): Schema
    {
        return $schema->components([
            Form::make([EmbeddedSchema::make('form')])
                ->id('form')
                ->livewireSubmitHandler('save')
                ->footer([Actions::make([Action::make('save')->label('Save')->submit('save')])]),
        ]);
    }

    public function save(Features $features, Access $access, Settings $settings): void
    {
        $data = $this->form->getState();
        $features->set($data);
        $access->set($data['access'] ?? []); // what is switched off is not in the form and keeps its choice
        if (isset($data['free_questions'])) {
            $settings->set(['free_questions' => $data['free_questions']]);
        }
        Notification::make()->title('Saved')->success()->send();
    }
}
