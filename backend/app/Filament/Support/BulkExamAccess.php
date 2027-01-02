<?php

namespace App\Filament\Support;

use App\Models\Exam;
use App\Support\Access;
use Filament\Actions\BulkAction;
use Filament\Forms\Components\ToggleButtons;
use Filament\Notifications\Notification;
use Illuminate\Database\Eloquent\Collection;

/** Free or Premium of the exam PDF, the quiz and the solutions, for all the exams the admin ticked. */
class BulkExamAccess
{
    private const PARTS = ['exams' => 'Exam PDF', 'quizzes' => 'Quiz', 'solutions' => 'Solutions'];

    public static function action(): BulkAction
    {
        return BulkAction::make('changeAccess')->label('Free or Premium')->icon('heroicon-o-pencil-square')
            ->modalHeading('Free or Premium')
            ->modalDescription('For all the exams you ticked. An exam that does not have one of these is skipped for it.')
            ->modalSubmitActionLabel('Save')
            ->schema(array_map(fn (string $section) => ToggleButtons::make($section)->label(self::PARTS[$section])
                ->options(['keep' => 'No change'] + PremiumColumn::OPTIONS)
                ->colors(['keep' => 'gray', 'free' => 'success', 'premium' => 'warning'])
                ->default('keep')->required()->inline()
                ->disabled(fn () => self::forAll($section) !== null)
                ->helperText(fn () => ($all = self::forAll($section)) ? 'The Features page makes all of these '.PremiumColumn::OPTIONS[$all].'.' : null),
                array_keys(self::PARTS)))
            ->action(function (Collection $records, array $data) {
                $done = [];
                foreach (self::PARTS as $section => $label) {
                    $to = $data[$section] ?? 'keep';
                    if (! isset(PremiumColumn::OPTIONS[$to])) {
                        continue;
                    }
                    $has = 0;
                    foreach ($records as $exam) {
                        /** @var Exam $exam */
                        [$target, $attribute] = match ($section) {
                            'exams' => [$exam->file_path ? $exam : null, 'is_premium'],
                            'quizzes' => [$exam->quiz, 'is_premium'],
                            'solutions' => [$exam->hasSolution() ? $exam : null, 'solution_is_premium'],
                        };
                        $target?->update([$attribute => $to === 'premium']);
                        $has += $target ? 1 : 0;
                    }
                    $none = $records->count() - $has;
                    $done[] = "$label: $has now ".PremiumColumn::OPTIONS[$to].($none ? ", $none without one skipped" : '');
                }
                $done
                    ? Notification::make()->success()->title('Saved')->body(implode('<br>', $done))->send()
                    : Notification::make()->info()->title('Nothing was changed')->send();
            })
            ->deselectRecordsAfterCompletion();
    }

    private static function forAll(string $section): ?string
    {
        $all = app(Access::class)->all()[$section];

        return $all === Access::CHOOSE ? null : $all;
    }
}
