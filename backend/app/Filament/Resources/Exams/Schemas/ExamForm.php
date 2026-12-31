<?php

namespace App\Filament\Resources\Exams\Schemas;

use App\Filament\Support\PdfUpload;
use App\Filament\Support\SubjectFields;
use App\Models\Exam;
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
                ->description('One file per paper. Question papers only: the solutions go below.')
                ->columns(3)->columnSpanFull()
                ->schema([
                    SubjectFields::select(),
                    TextInput::make('year')->integer()->required()
                        ->minValue(1990)->maxValue((int) date('Y') + 1)->default((int) date('Y') - 1),
                    Select::make('paper')->options([1 => 'Paper 1', 2 => 'Paper 2'])->required()->default(1)
                        ->unique(ignoreRecord: true, modifyRuleUsing: fn (Unique $rule, Get $get) => $rule
                            ->where('subject_id', $get('subject_id'))
                            ->where('year', $get('year'))
                            ->where('is_demo', 0))
                        ->validationMessages(['unique' => 'This subject already has this year and paper.']),
                    Toggle::make('is_premium')->label('Premium')->helperText('Off = free for everyone.')->columnSpanFull(),
                    PdfUpload::make('exams')->required()->columnSpanFull(),
                ]),
            Section::make('Solutions (optional)')
                ->description('The same paper with the answers worked out. Students see a Solutions button only when there is a file here. Have a teacher check it first.')
                ->columnSpanFull()
                // Removing the sample data removes sample papers, and a real solution would go with them.
                ->visible(fn (?Exam $record) => ! $record?->is_demo)
                ->schema([
                    Toggle::make('solution_is_premium')->label('Premium solutions')->default(true)
                        ->helperText('Separate from the exam: the paper can be free and its solutions Premium.'),
                    PdfUpload::make('solutions', 'solution_path')->label('Solutions PDF')->validationAttribute('solutions PDF')
                        // Dropping a new file on top of the old one can leave the field empty (the picker removes
                        // the old one last). Saving that must not take the solutions away without a word.
                        ->required(fn (?Exam $record) => (bool) $record?->hasSolution())->markAsRequired(false)
                        ->validationMessages(['required' => 'The solutions file is missing. Add it again, or use "Remove solutions" at the top of the page.']),
                ]),
        ]);
    }
}
