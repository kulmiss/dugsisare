<?php

namespace App\Filament\Resources\Quizzes\Schemas;

use App\Filament\Support\PremiumToggle;
use App\Models\Quiz;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\ToggleButtons;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Schema;

class QuizForm
{
    public static function configure(Schema $schema): Schema
    {
        return $schema->components([
            Section::make('Quiz')->columns(2)->columnSpanFull()->schema([
                ToggleButtons::make('status')->label('In the app')->inline()->required()
                    ->options([Quiz::APPROVED => 'Live', Quiz::NEEDS_REVIEW => 'Hidden'])
                    ->colors([Quiz::APPROVED => 'success', Quiz::NEEDS_REVIEW => 'gray']),
                TextInput::make('time_limit_minutes')->label('Time in Exam mode (minutes)')->integer()->minValue(1)->maxValue(600)
                    ->helperText('Empty = no limit.'),
                PremiumToggle::make('is_premium', 'quizzes'),
                Textarea::make('review_note')->label('Note (only for you)')->rows(2),
            ]),
        ]);
    }
}
