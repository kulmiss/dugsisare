<?php

namespace App\Filament\Resources\Quizzes\Schemas;

use App\Models\Quiz;
use Closure;
use Filament\Forms\Components\Repeater;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Components\Utilities\Get;
use Filament\Schemas\Schema;

class QuizForm
{
    public static function configure(Schema $schema): Schema
    {
        return $schema->components([
            Section::make('Quiz')->columns(2)->schema([
                Select::make('subject_id')->label('Subject')->relationship('subject', 'name')->preload()->required(),
                TextInput::make('title')->required()->maxLength(120),
                TextInput::make('time_limit_minutes')->label('Timer (minutes, optional)')->numeric()->minValue(1)->maxValue(180),
                Toggle::make('is_premium')->label('Premium'),
                Select::make('status')->options([Quiz::NEEDS_REVIEW => 'Needs my review (hidden)', Quiz::APPROVED => 'Approved (visible)'])
                    ->default(Quiz::NEEDS_REVIEW)->required(),
                Textarea::make('review_note')->label('Review note')->rows(2),
            ]),
            Section::make('Questions')->schema([
                Repeater::make('questions')
                    ->relationship()
                    ->orderColumn('sort_order')
                    ->minItems(1)
                    ->collapsible()
                    ->itemLabel(fn (array $state) => str($state['prompt'] ?? 'Question')->limit(60))
                    ->schema([
                        Textarea::make('prompt')->required()->rows(2),
                        TextInput::make('topic')->maxLength(120)->placeholder('Uses the quiz title')
                            ->helperText('Short topic, like "Quadratic equations". Students see their weak topics by this name.'),
                        Repeater::make('options')
                            ->simple(TextInput::make('text')->required()->maxLength(300))
                            ->minItems(2)->maxItems(6)->required()
                            ->defaultItems(4),
                        Select::make('correct_index')->label('Correct answer')
                            ->options(['0' => 'A (1st)', '1' => 'B (2nd)', '2' => 'C (3rd)', '3' => 'D (4th)', '4' => 'E (5th)', '5' => 'F (6th)'])
                            ->required()
                            ->rule(fn (Get $get) => function (string $attribute, $value, Closure $fail) use ($get) {
                                if ((int) $value >= count((array) $get('options'))) {
                                    $fail('Pick one of the options above.');
                                }
                            }),
                        Textarea::make('explanation')->rows(2)->helperText('Shown after answering in Practice mode.'),
                        TextInput::make('source')->maxLength(500)
                            ->helperText('Where the fact comes from. Required for Arabic, Islamic or Somali text: name the source you approved.'),
                    ]),
            ]),
        ]);
    }
}
