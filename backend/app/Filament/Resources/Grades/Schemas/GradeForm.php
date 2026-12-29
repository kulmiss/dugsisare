<?php

namespace App\Filament\Resources\Grades\Schemas;

use Filament\Forms\Components\DatePicker;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Schema;

class GradeForm
{
    public static function configure(Schema $schema): Schema
    {
        return $schema->components([
            Section::make()->columns(2)->schema([
                TextInput::make('name')->required()->maxLength(40)->unique(ignoreRecord: true)->placeholder('Grade 12'),
                TextInput::make('sort_order')->integer()->minValue(0)->maxValue(65535)->default(0)
                    ->dehydrateStateUsing(fn ($state) => (int) $state) // left empty = 0
                    ->label('Order')->helperText('Low numbers come first. Use 8 for Grade 8.'),
                DatePicker::make('exam_date')->label('National exam date (first day)')->native(false)->closeOnDateSelection()
                    ->displayFormat('d M Y')
                    ->helperText('Students of this grade see a countdown, and the study plan suggests a daily goal from the days left. Leave empty for a grade with no national exam.'),
                Toggle::make('is_active')->label('Show in the app')->default(true)
                    ->helperText('On: students see this grade once it has an exam, a textbook or an approved quiz. Off: they never see it. Nothing is deleted.'),
            ]),
        ]);
    }
}
