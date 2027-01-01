<?php

namespace App\Filament\Resources\Exams\Pages;

use App\Filament\Resources\Exams\ExamResource;
use App\Filament\Resources\Quizzes\QuizResource;
use App\Filament\Support\LoadExamFile;
use App\Filament\Support\SubjectFields;
use App\Models\Exam;
use Filament\Actions\Action;
use Filament\Actions\DeleteAction;
use Filament\Notifications\Notification;
use Filament\Resources\Pages\EditRecord;

class EditExam extends EditRecord
{
    protected static string $resource = ExamResource::class;

    protected function getHeaderActions(): array
    {
        return [
            LoadExamFile::action(intoThis: true),
            Action::make('openQuiz')->label('Open quiz')->icon('heroicon-o-check-circle')->color('gray')
                ->visible(fn (Exam $record) => $record->quiz !== null)
                ->url(fn (Exam $record) => QuizResource::getUrl('edit', ['record' => $record->quiz])),
            SubjectFields::openAction(),
            Action::make('removeSolutions')->label('Remove solutions')->color('gray')
                ->visible(fn (Exam $record) => $record->hasSolution())
                ->requiresConfirmation()
                ->modalDescription('The solutions PDF is deleted and the Solutions button leaves the app. The exam paper stays.')
                ->action(function (Exam $record) {
                    $record->update(['solution_path' => null]);
                    $this->refreshFormData(['solution_path']);
                    Notification::make()->title('Solutions removed')->success()->send();
                }),
            DeleteAction::make(),
        ];
    }
}
