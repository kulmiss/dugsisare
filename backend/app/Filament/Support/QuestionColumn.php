<?php

namespace App\Filament\Support;

use App\Models\QuizQuestion;
use Filament\Tables\Columns\TextColumn;
use Illuminate\Support\HtmlString;

/** The text of an exam question in a table, with its formulas drawn. */
class QuestionColumn
{
    public static function make(string $name): TextColumn
    {
        return TextColumn::make($name)->label('Question')->searchable()->wrap()
            ->formatStateUsing(fn (string $state) => new HtmlString(
                '<span dir="auto" wire:ignore wire:key="p'.crc32($state).'" x-data x-init="dugsiMath($el)">'.e($state).'</span>'
            ));
    }

    public static function answer(QuizQuestion $q): string
    {
        return 'ABCDEF'[$q->correct_index] ?? '?';
    }
}
