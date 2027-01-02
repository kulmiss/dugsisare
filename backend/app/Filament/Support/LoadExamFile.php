<?php

namespace App\Filament\Support;

use App\Filament\Resources\Exams\ExamResource;
use App\Models\Exam;
use App\Services\Exams\ExamBundle;
use App\Services\Exams\ExamImporter;
use App\Services\Exams\ExamSource;
use App\Services\Exams\InvalidExamFile;
use App\Support\UploadLimit;
use Filament\Actions\Action;
use Filament\Forms\Components\FileUpload;
use Filament\Forms\Components\Toggle;
use Filament\Notifications\Notification;
use Filament\Support\Exceptions\Halt;
use Livewire\Features\SupportFileUploads\TemporaryUploadedFile;
use Throwable;

/** The button that loads an exam zip: the same as "php artisan dugsi:seed-exams", for one file. That can be one exam, or a big zip with many. */
class LoadExamFile
{
    public const MAX_KB = 120 * 1024;

    /** @param bool $intoThis on the page of an exam: the file must be for that exam */
    public static function action(bool $intoThis = false): Action
    {
        return Action::make('loadExamFile')->label('Load exam file')->icon('heroicon-o-arrow-up-tray')->color('gray')
            ->visible(fn (?Exam $record) => ! $intoThis || ! $record?->is_demo)
            ->modalDescription($intoThis
                ? 'The zip of this exam. It is live at once. Load it again after a correction: it makes no copies, and students keep their scores.'
                : 'The zip of one exam, or one big zip with many exam zips in it. It is live at once. Load it again after a correction: it makes no copies, and students keep their scores.')
            ->modalSubmitActionLabel('Load')
            ->schema([
                FileUpload::make('file')->label('Exam zip')->required()
                    ->acceptedFileTypes(['application/zip', 'application/x-zip-compressed', 'application/x-zip', 'application/octet-stream', 'application/json', 'text/plain'])
                    ->mimeTypeMap(['zip' => 'application/zip', 'json' => 'application/json'])
                    ->maxSize(fn () => UploadLimit::kb(self::MAX_KB))
                    ->helperText(fn () => 'Up to '.UploadLimit::mb(self::MAX_KB).' on this server. For a bigger one use the command: php artisan dugsi:seed-exams')
                    ->storeFiles(false),
                Toggle::make('premium')->label($intoThis ? 'Premium quiz' : 'Premium quizzes')
                    ->helperText('Only for a quiz that is new. One that is already there keeps what you chose.')
                    ->hidden(fn (?Exam $record) => $intoThis && $record?->quiz !== null),
            ])
            ->action(function (array $data, ?Exam $record, Action $action) use ($intoThis) {
                $file = $data['file'];
                try {
                    if (! $intoThis && $several = ExamSource::several($file->getRealPath())) {
                        self::several($several, (bool) ($data['premium'] ?? false), $file, $action);

                        return;
                    }
                    $r = app(ExamImporter::class)->import($file->getRealPath(), $intoThis ? $record : null, (bool) ($data['premium'] ?? false));
                } catch (InvalidExamFile $e) {
                    $more = count($e->problems) - 8;
                    Notification::make()->danger()->persistent()->title('The file was not loaded. Nothing has changed.')
                        ->body(implode('<br>', array_map(e(...), array_slice($e->problems, 0, 8))).($more > 0 ? "<br>and $more more." : ''))->send();
                    $action->halt();
                } catch (Halt $e) {
                    throw $e;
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

    /** @param array<string, \Closure(): ExamSource> $exams */
    private static function several(array $exams, bool $premium, TemporaryUploadedFile $file, Action $action): void
    {
        ['rows' => $rows, 'left' => $left] = app(ExamBundle::class)->import($exams, $premium, ExamBundle::SECONDS);
        if ($left) {
            // The form keeps the file. What is loaded already goes fast the next time.
            Notification::make()->warning()->persistent()->title(count($rows).' of '.count($exams).' exams are done')
                ->body('The server needs more time. Press Load again to go on with the other '.$left.'.')->send();
            $action->halt();
        }
        $file->delete();
        $action->getLivewire()->replaceMountedAction('examFileResult', ['rows' => $rows]);
    }

    /** After a big zip: each exam and what happened with it. On the pages through ShowsExamFileResult. */
    public static function result(): Action
    {
        return Action::make('examFileResult')
            ->modalHeading(function (array $arguments) {
                $ok = count(array_filter($arguments['rows'] ?? [], fn ($r) => $r['ok']));
                $bad = count($arguments['rows'] ?? []) - $ok;

                return $ok.($ok === 1 ? ' exam' : ' exams').' loaded'.($bad ? ", $bad not loaded" : '');
            })
            ->modalContent(fn (array $arguments) => view('filament.exam-file-result', ['rows' => $arguments['rows'] ?? []]))
            ->modalSubmitAction(false)->modalCancelActionLabel('Close');
    }
}
