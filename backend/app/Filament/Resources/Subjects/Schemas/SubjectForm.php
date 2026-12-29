<?php

namespace App\Filament\Resources\Subjects\Schemas;

use App\Models\Grade;
use App\Models\Subject;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Schema;

class SubjectForm
{
    public static function configure(Schema $schema): Schema
    {
        return $schema->components([
            Section::make()->columns(2)->schema([
                Select::make('grade_id')->label('Grade')->options(fn () => Grade::orderBy('sort_order')->pluck('name', 'id'))->required()
                    ->default(fn () => request()->integer('grade_id') ?: Grade::orderByDesc('sort_order')->value('id')),
                TextInput::make('name')->required()->maxLength(80),
                Select::make('icon')->options(Subject::ICONS)->default('book')->required()
                    ->helperText('Line icon shown in the app.'),
                TextInput::make('sort_order')->integer()->minValue(0)->maxValue(65535)->default(0)
                    ->dehydrateStateUsing(fn ($state) => (int) $state) // left empty = 0
                    ->label('Order'),
            ]),
        ]);
    }
}
