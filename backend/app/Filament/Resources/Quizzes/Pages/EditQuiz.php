<?php

namespace App\Filament\Resources\Quizzes\Pages;

use App\Filament\Resources\Exams\ExamResource;
use App\Filament\Resources\Quizzes\QuizResource;
use App\Filament\Support\SubjectFields;
use App\Models\Quiz;
use Filament\Actions\Action;
use Filament\Actions\DeleteAction;
use Filament\Resources\Pages\EditRecord;

class EditQuiz extends EditRecord
{
    protected static string $resource = QuizResource::class;

    public function getTitle(): string
    {
        return $this->getRecord()->title;
    }

    /** Tabs at the top: a quiz has many questions, and the students would be far below them. */
    public function hasCombinedRelationManagerTabsWithContent(): bool
    {
        return true;
    }

    public function getContentTabLabel(): ?string
    {
        return 'Quiz';
    }

    protected function getHeaderActions(): array
    {
        return [
            Action::make('openExam')->label('Open exam')->icon('heroicon-o-document-text')->color('gray')
                ->visible(fn (Quiz $record) => $record->exam_id !== null)
                ->url(fn (Quiz $record) => ExamResource::getUrl('edit', ['record' => $record->exam_id])),
            SubjectFields::openAction(),
            DeleteAction::make(),
        ];
    }
}
