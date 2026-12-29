<?php

namespace App\Filament\Resources\Quizzes\Pages;

use App\Filament\Resources\Quizzes\QuizResource;
use App\Filament\Support\SubjectFields;
use Filament\Actions\DeleteAction;
use Filament\Resources\Pages\EditRecord;

class EditQuiz extends EditRecord
{
    protected static string $resource = QuizResource::class;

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
            SubjectFields::openAction(),
            DeleteAction::make(),
        ];
    }
}
