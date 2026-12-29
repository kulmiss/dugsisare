<?php

namespace App\Filament\Support;

use App\Filament\Resources\Subjects\SubjectResource;
use App\Models\Grade;
use App\Models\Subject;
use Filament\Actions\Action;
use Filament\Forms\Components\Select;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;

/** Subject and grade boxes. Every grade has a "Mathematics", so subjects are always listed under their grade. */
class SubjectFields
{
    /** @return array<string,array<int,string>> "Grade 8" => [subject id => "Mathematics (Grade 8)"] */
    public static function options(): array
    {
        return Grade::with('subjects')->orderBy('sort_order')->get()
            ->filter(fn (Grade $g) => $g->subjects->isNotEmpty())
            // The grade stays in the name: a picked "Mathematics" would not say which of the five it is.
            ->mapWithKeys(fn (Grade $g) => [$g->name => $g->subjects->mapWithKeys(fn (Subject $s) => [$s->id => "{$s->name} ({$g->name})"])->all()])->all();
    }

    public static function select(): Select
    {
        return Select::make('subject_id')->label('Subject')->options(fn () => self::options())
            ->getOptionLabelUsing(function ($value) {
                $s = Subject::with('grade')->find($value);

                return $s ? "{$s->name} ({$s->grade->name})" : null;
            })
            ->searchable()->required()
            ->default(fn () => request()->integer('subject_id') ?: null); // "New" on a subject's page
    }

    public static function gradeColumn(): TextColumn
    {
        return TextColumn::make('subject.grade.name')->label('Grade');
    }

    /** On the page of an exam, a textbook or a quiz: go to its subject. */
    public static function openAction(): Action
    {
        return Action::make('openSubject')->label('Open subject')->icon('heroicon-o-squares-2x2')->color('gray')
            ->url(fn (Model $record) => SubjectResource::getUrl('edit', ['record' => $record->subject_id]));
    }

    /**
     * @param  class-string  $hiddenOn  the list on a subject's page, where these filters make no sense
     * @return list<SelectFilter>
     */
    public static function filters(string $hiddenOn): array
    {
        return [
            SelectFilter::make('grade')->options(fn () => Grade::orderBy('sort_order')->pluck('name', 'id')->all())
                ->query(fn (Builder $query, array $data) => filled($data['value'] ?? null)
                    ? $query->whereHas('subject', fn (Builder $q) => $q->where('grade_id', $data['value']))
                    : $query)
                ->hiddenOn($hiddenOn),
            SelectFilter::make('subject')->attribute('subject_id')->options(fn () => self::options())->searchable()->hiddenOn($hiddenOn),
        ];
    }
}
