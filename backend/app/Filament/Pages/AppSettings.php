<?php

namespace App\Filament\Pages;

use App\Support\Settings;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Forms\Components\DatePicker;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Notifications\Notification;
use Filament\Pages\Page;
use Filament\Schemas\Components\Actions;
use Filament\Schemas\Components\EmbeddedSchema;
use Filament\Schemas\Components\Form;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;

/** Prices, maintenance switch, home banner, forced update, exam date, support contacts. */
class AppSettings extends Page
{
    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedCog6Tooth;

    protected static string|\UnitEnum|null $navigationGroup = 'App';

    protected static ?string $title = 'App settings';

    public ?array $data = [];

    public function mount(Settings $settings): void
    {
        $all = $settings->all();
        $all['maintenance'] = (bool) $all['maintenance'];
        $this->form->fill($all);
    }

    public function form(Schema $schema): Schema
    {
        return $schema->statePath('data')->components([
            Section::make('Premium prices (USD)')->columns(2)->schema([
                TextInput::make('price_monthly')->label('Monthly')->numeric()->prefix('$')->minValue(0.01)->maxValue(100)->required(),
                TextInput::make('price_yearly')->label('Yearly')->numeric()->prefix('$')->minValue(0.01)->maxValue(1000)->required(),
            ]),
            Section::make('App')->columns(2)->schema([
                Toggle::make('maintenance')->label('Maintenance mode')
                    ->helperText('Students see a short "back soon" message. Downloads already on the phone still open.')
                    ->columnSpanFull(),
                Textarea::make('announcement')->label('Home banner (optional)')->rows(2)->maxLength(200)->columnSpanFull(),
                TextInput::make('min_app_version')->label('Minimum app version')->required()
                    ->regex('/^\d+\.\d+\.\d+$/')->helperText('Older apps must update. Example: 1.0.0'),
            ]),
            Section::make('National exam')->schema([
                DatePicker::make('exam_date')->label('Exam date (first day)')->native(false)
                    ->displayFormat('d M Y')
                    ->helperText('Students see a countdown. The study plan suggests a daily goal from the days left. Leave empty to hide.'),
            ]),
            Section::make('Support (shown in Profile)')->columns(2)->schema([
                TextInput::make('support_whatsapp')->label('WhatsApp number')->tel()->maxLength(20),
                TextInput::make('support_email')->label('Email')->email()->maxLength(120),
            ]),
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

    public function save(Settings $settings): void
    {
        $data = $this->form->getState();
        $data['maintenance'] = ! empty($data['maintenance']) ? '1' : '0';
        $data['price_monthly'] = number_format((float) $data['price_monthly'], 2, '.', '');
        $data['price_yearly'] = number_format((float) $data['price_yearly'], 2, '.', '');
        $data['exam_date'] = empty($data['exam_date']) ? null : substr((string) $data['exam_date'], 0, 10);
        $settings->set($data);
        Notification::make()->title('Saved')->success()->send();
    }
}
