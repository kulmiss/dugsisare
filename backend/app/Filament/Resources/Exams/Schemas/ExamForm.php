<?php

namespace App\Filament\Resources\Exams\Schemas;

use App\Filament\Support\PdfUpload;
use App\Filament\Support\SubjectFields;
use App\Models\Exam;
use Closure;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Components\Utilities\Get;
use Filament\Schemas\Schema;

class ExamForm
{
    public static function configure(Schema $schema): Schema
    {
        return $schema->components([
            Section::make('Exam paper')
                ->description('One file for each subject and year. Questions only: the solutions go below.')
                ->columns(2)->columnSpanFull()
                ->schema([
                    SubjectFields::select(),
                    TextInput::make('year')->integer()->required()
                        ->minValue(1990)->maxValue((int) date('Y') + 1)->default((int) date('Y') - 1)
                        ->rule(fn (Get $get, ?Exam $record) => function (string $attribute, $value, Closure $fail) use ($get, $record) {
                            $place = ['subject_id' => (int) $get('subject_id'), 'year' => (int) $value];
                            // Two old exams can share a year, from when there was a Paper 1 and a Paper 2. Both can still be edited.
                            if ($record && $record->only(['subject_id', 'year']) === $place) {
                                return;
                            }
                            if (Exam::where($place)->where('is_demo', false)->whereKeyNot($record?->id)->exists()) {
                                $fail('This subject already has an exam for this year.');
                            }
                        }),
                    Toggle::make('is_premium')->label('Premium')->helperText('Off = free for everyone.')->columnSpanFull(),
                    PdfUpload::make('exams')->required()->columnSpanFull(),
                ]),
            Section::make('Solutions (optional)')
                ->description('The same exam with the answers worked out. Students see a Solutions button only when there is a file here. Have a teacher check it first.')
                ->columnSpanFull()
                // Removing the sample data removes sample exams, and a real solution would go with them.
                ->visible(fn (?Exam $record) => ! $record?->is_demo)
                ->schema([
                    Toggle::make('solution_is_premium')->label('Premium solutions')->default(true)
                        ->helperText('Separate from the exam: the exam can be free and its solutions Premium.'),
                    PdfUpload::make('solutions', 'solution_path')->label('Solutions PDF')->validationAttribute('solutions PDF')
                        // Dropping a new file on top of the old one can leave the field empty (the picker removes
                        // the old one last). Saving that must not take the solutions away without a word.
                        ->required(fn (?Exam $record) => (bool) $record?->hasSolution())->markAsRequired(false)
                        ->validationMessages(['required' => 'The solutions file is missing. Add it again, or use "Remove solutions" at the top of the page.']),
                ]),
        ]);
    }
}
