<?php

namespace App\Filament\Resources\Exams\Schemas;

use App\Filament\Support\PdfUpload;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Components\Utilities\Get;
use Filament\Schemas\Schema;
use Illuminate\Validation\Rules\Unique;

class ExamForm
{
    public static function configure(Schema $schema): Schema
    {
        return $schema->components([
            Section::make('Exam paper')
                ->description('One file per paper. Question papers only.')
                ->columns(3)
                ->schema([
                    Select::make('subject_id')->label('Subject')
                        ->relationship('subject', 'name')->preload()->searchable()->required(),
                    TextInput::make('year')->integer()->required()
                        ->minValue(1990)->maxValue((int) date('Y') + 1)->default((int) date('Y') - 1),
                    Select::make('paper')->options([1 => 'Paper 1', 2 => 'Paper 2'])->required()->default(1)
                        ->unique(ignoreRecord: true, modifyRuleUsing: fn (Unique $rule, Get $get) => $rule
                            ->where('subject_id', $get('subject_id'))
                            ->where('year', $get('year')))
                        ->validationMessages(['unique' => 'This subject already has this year and paper.']),
                    Toggle::make('is_premium')->label('Premium')->helperText('Off = free for everyone.')->columnSpanFull(),
                    PdfUpload::make('exams')->required()->columnSpanFull(),
                ]),
        ]);
    }
}
