<?php

namespace App\Filament\Resources\Quizzes\Schemas;

use App\Models\QuizQuestion;
use App\Support\UploadLimit;
use Closure;
use Filament\Actions\Action;
use Filament\Forms\Components\FileUpload;
use Filament\Forms\Components\Repeater;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\TextInput;
use Filament\Schemas\Components\Component;
use Filament\Schemas\Components\Grid;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Components\Utilities\Get;
use Filament\Schemas\Components\Utilities\Set;
use Filament\Schemas\Components\View;

/** One exam question: on the page of its quiz and on the Reports page. */
class QuestionForm
{
    /**
     * @param  Closure(?QuizQuestion): int  $quizId
     * @return list<Component>
     */
    public static function fields(Closure $quizId): array
    {
        $formula = 'Write formulas between $ signs, like $x^2$.';

        return [
            Section::make('As students see it now')->collapsible()->hiddenOn('create')
                ->schema([View::make('filament.question')->viewData(fn (?QuizQuestion $record) => ['question' => $record])]),
            Grid::make(2)->schema([
                TextInput::make('number')->label('Number on the paper')->integer()->required()->minValue(1)->maxValue(999)
                    ->rule(fn (?QuizQuestion $record) => function (string $attribute, $value, Closure $fail) use ($quizId, $record) {
                        if (QuizQuestion::where('quiz_id', $quizId($record))->where('number', $value)->whereKeyNot($record?->id)->exists()) {
                            $fail('This exam already has a question with this number.');
                        }
                    }),
                TextInput::make('topic')->maxLength(120)
                    ->helperText('Write a topic the same way each time: students practise by topic.'),
            ]),
            // dir=auto: Arabic is typed from right to left, everything else as before.
            Textarea::make('prompt')->label('Question')->required()->rows(3)->extraInputAttributes(['dir' => 'auto'])->helperText($formula)->rule(self::pairs()),
            FileUpload::make('image_path')->label('Picture (optional)')->disk('content')->directory('questions')->visibility('private')
                ->acceptedFileTypes(['image/png', 'image/jpeg', 'image/webp'])->maxSize(fn () => UploadLimit::kb(5 * 1024))->previewable(false)
                ->helperText('PNG, JPG or WebP, up to 5 MB.'),
            Repeater::make('options')
                ->simple(TextInput::make('text')->required()->maxLength(300)->extraInputAttributes(['dir' => 'auto'])->rule(self::pairs()))
                ->minItems(2)->maxItems(6)->required()->defaultItems(4)
                ->reorderAction(fn (Action $action) => self::keepCorrectAnswer($action))
                ->deleteAction(fn (Action $action) => self::keepCorrectAnswer($action)),
            Select::make('correct_index')->label('Correct answer')
                ->options(['0' => 'A (1st)', '1' => 'B (2nd)', '2' => 'C (3rd)', '3' => 'D (4th)', '4' => 'E (5th)', '5' => 'F (6th)'])
                ->required()
                ->rule(fn (Get $get) => function (string $attribute, $value, Closure $fail) use ($get) {
                    if ((int) $value >= count((array) $get('options'))) {
                        $fail('Pick one of the options above.');
                    }
                }),
            Repeater::make('steps')->label('Steps to the answer')
                ->simple(Textarea::make('text')->required()->rows(1)->autosize()->extraInputAttributes(['dir' => 'auto'])->rule(self::pairs()))
                ->defaultItems(0)->addActionLabel('Add a step')->helperText('Shown after answering, numbered.'),
        ];
    }

    /** One $ alone would show the rest of the text as a formula. */
    private static function pairs(): Closure
    {
        return fn () => function (string $attribute, $value, Closure $fail) {
            if (preg_match_all('/(?<!\\\\)\$/', (string) $value) % 2) {
                $fail('A formula needs a $ sign before and after it. For a dollar sign write \$.');
            }
        };
    }

    /**
     * The correct answer is saved as a position (2nd option). When the admin drags or deletes an
     * option, move that position along with the option: otherwise a wrong option becomes "correct".
     * If the correct option itself is deleted, the admin must pick again.
     */
    private static function keepCorrectAnswer(Action $action): Action
    {
        return $action->before(function (array $arguments, Repeater $component, Get $get, Set $set) {
            $keys = array_keys($component->getRawState() ?? []);
            $correct = $get('correct_index');
            if (blank($correct) || ! isset($keys[(int) $correct])) {
                return;
            }
            $next = isset($arguments['items'])
                ? array_values($arguments['items'])
                : array_values(array_diff($keys, [$arguments['item'] ?? null]));
            $at = array_search($keys[(int) $correct], $next, true);
            $set('correct_index', $at === false ? null : (string) $at);
        });
    }
}
