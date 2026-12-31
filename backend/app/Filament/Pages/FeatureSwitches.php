<?php

namespace App\Filament\Pages;

use App\Support\Features;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Forms\Components\Toggle;
use Filament\Notifications\Notification;
use Filament\Pages\Page;
use Filament\Schemas\Components\Actions;
use Filament\Schemas\Components\EmbeddedSchema;
use Filament\Schemas\Components\Form;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Components\Text;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;

/** Turn any app feature on or off. Phones pick up a change when the app opens or comes back. */
class FeatureSwitches extends Page
{
    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedAdjustmentsHorizontal;

    protected static string|\UnitEnum|null $navigationGroup = 'App';

    protected static ?string $title = 'Features';

    protected static ?string $slug = 'features';

    public ?array $data = [];

    /** Sections on the page: title => feature keys. */
    public const GROUPS = [
        'Content' => ['exams', 'solutions', 'textbooks', 'quizzes', 'downloads'],
        'Premium' => ['premium_purchase'],
        'Progress' => ['progress', 'study_plan', 'streaks', 'exam_countdown'],
        'Notifications' => ['notify_new_content', 'notify_new_quizzes', 'notify_daily_reminder', 'notify_streak'],
        'Other' => ['rating_prompt', 'share_app'],
    ];

    public function mount(Features $features): void
    {
        $this->form->fill($features->all());
    }

    public function form(Schema $schema): Schema
    {
        $sections = [];
        foreach (self::GROUPS as $title => $keys) {
            $sections[] = Section::make($title)->columns(2)->schema(array_map(
                fn (string $k) => Toggle::make($k)->label(Features::ALL[$k][0])
                    ->helperText(Features::ALL[$k][1] ?: null)
                    ->onColor('success')->offColor('danger'),
                $keys,
            ));
        }

        return $schema->statePath('data')->components([
            Section::make()->schema([
                Text::make('Students see a change the next time they open the app or come back to it. Off means hidden in the app and refused by the server.')
                    ->color('gray'),
            ]),
            ...$sections,
        ]);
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

    public function save(Features $features): void
    {
        $features->set($this->form->getState());
        Notification::make()->title('Saved')->success()->send();
    }
}
