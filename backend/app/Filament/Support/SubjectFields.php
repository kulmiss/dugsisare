<?php

namespace App\Filament\Support;

use App\Models\Grade;
use App\Models\Subject;
use Filament\Forms\Components\Select;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Illuminate\Database\Eloquent\Builder;

/** Subject and grade boxes. Every grade has a "Mathematics", so subjects are always listed under their grade. */
class SubjectFields
{
    /** @return array<string,array<int,string>> "Grade 8" => [subject id => name] */
    public static function options(): array
    {
        return Grade::with('subjects')->orderBy('sort_order')->get()
            ->filter(fn (Grade $g) => $g->subjects->isNotEmpty())
            ->mapWithKeys(fn (Grade $g) => [$g->name => $g->subjects->pluck('name', 'id')->all()])->all();
    }

    public static function select(): Select
    {
        return Select::make('subject_id')->label('Subject')->options(fn () => self::options())
            ->getOptionLabelUsing(function ($value) {
                $s = Subject::with('grade')->find($value);

                return $s ? "{$s->name} ({$s->grade->name})" : null;
            })
            ->searchable()->required();
    }

    public static function gradeColumn(): TextColumn
    {
        return TextColumn::make('subject.grade.name')->label('Grade');
    }

    /** @return list<SelectFilter> */
    public static function filters(): array
    {
        return [
            SelectFilter::make('grade')->options(fn () => Grade::orderBy('sort_order')->pluck('name', 'id')->all())
                ->query(fn (Builder $query, array $data) => filled($data['value'] ?? null)
                    ? $query->whereHas('subject', fn (Builder $q) => $q->where('grade_id', $data['value']))
                    : $query),
            SelectFilter::make('subject')->attribute('subject_id')->options(fn () => self::options())->searchable(),
        ];
    }
}
