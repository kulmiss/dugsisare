<?php

namespace App\Filament\Support;

use App\Filament\Resources\Exams\ExamResource;
use App\Models\Exam;
use App\Services\Exams\ExamImporter;
use App\Services\Exams\InvalidExamFile;
use App\Support\UploadLimit;
use Filament\Actions\Action;
use Filament\Forms\Components\FileUpload;
use Filament\Forms\Components\Toggle;
use Filament\Notifications\Notification;
use Throwable;

/** The button that loads an exam zip: the same as "php artisan dugsi:seed-exams", for one file. */
class LoadExamFile
{
    public const MAX_KB = 120 * 1024;

    /** @param bool $intoThis on the page of an exam: the file must be for that exam */
    public static function action(bool $intoThis = false): Action
    {
        return Action::make('loadExamFile')->label('Load exam file')->icon('heroicon-o-arrow-up-tray')->color('gray')
            ->visible(fn (?Exam $record) => ! $intoThis || ! $record?->is_demo)
            ->modalDescription('One zip with the questions, their pictures, the exam PDF and the solutions PDF. It is live at once. Load it again after a correction: it makes no copies, and students keep their scores.')
            ->modalSubmitActionLabel('Load')
            ->schema([
                FileUpload::make('file')->label('Exam zip')->required()
                    ->acceptedFileTypes(['application/zip', 'application/x-zip-compressed', 'application/x-zip', 'application/octet-stream', 'application/json', 'text/plain'])
                    ->mimeTypeMap(['zip' => 'application/zip', 'json' => 'application/json'])
                    ->maxSize(fn () => UploadLimit::kb(self::MAX_KB))
                    ->helperText(fn () => 'Up to '.UploadLimit::mb(self::MAX_KB).' on this server. For a bigger one use the command: php artisan dugsi:seed-exams')
                    ->storeFiles(false),
                Toggle::make('premium')->label('Premium quiz')
                    ->helperText('Only for a quiz that is new. One that is already there keeps what you chose.')
                    ->hidden(fn (?Exam $record) => $intoThis && $record?->quiz !== null),
            ])
            ->action(function (array $data, ?Exam $record, Action $action) use ($intoThis) {
                $file = $data['file'];
                try {
                    $r = app(ExamImporter::class)->import($file->getRealPath(), $intoThis ? $record : null, (bool) ($data['premium'] ?? false));
                } catch (InvalidExamFile $e) {
                    $more = count($e->problems) - 8;
                    Notification::make()->danger()->persistent()->title('The file was not loaded. Nothing has changed.')
                        ->body(implode('<br>', array_map(e(...), array_slice($e->problems, 0, 8))).($more > 0 ? "<br>and $more more." : ''))->send();
                    $action->halt();
                } catch (Throwable $e) {
                    report($e);
                    Notification::make()->danger()->persistent()->title('The file was not loaded. Nothing has changed.')->body('The server could not save it. Try again.')->send();
                    $action->halt();
                }
                // Only now: after an error the form still has the file, and Load can be pressed again. Livewire removes old uploads.
                $file->delete();
                $changes = $r->status() === 'updated' ? $r->changes() : '';
                Notification::make()->success()->title(e("{$r->exam->title()}: {$r->status()}".($changes ? " ($changes)" : '')))->body(e($r->has()).'.')->send();
                $action->redirect(ExamResource::getUrl('edit', ['record' => $r->exam]));
            });
    }
}
