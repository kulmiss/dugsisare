<?php

namespace App\Filament\Pages;

use App\Filament\Support\PdfUpload;
use App\Filament\Support\SubjectFields;
use App\Models\Exam;
use App\Models\Textbook;
use App\Support\FileNameParser;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Forms\Components\Radio;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Notifications\Notification;
use Filament\Pages\Page;
use Filament\Schemas\Components\Actions;
use Filament\Schemas\Components\EmbeddedSchema;
use Filament\Schemas\Components\Form;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Components\Text;
use Filament\Schemas\Components\Utilities\Get;
use Filament\Schemas\Components\Utilities\Set;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Illuminate\Support\Facades\Storage;

/**
 * Upload many PDFs at once.
 * Exams: the year comes from the file name, e.g. "Mathematics 2025.pdf".
 * Solutions: named the same way, e.g. "Mathematics 2025 - Solutions.pdf", and added to the exam of that year.
 * Textbooks: the title comes from the file name.
 */
class BulkUpload extends Page
{
    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedArrowUpTray;

    protected static string|\UnitEnum|null $navigationGroup = 'Content';

    protected static ?int $navigationSort = 5;

    protected static ?string $title = 'Bulk upload';

    public ?array $data = [];

    /** @var list<string> Files that were not added, with the reason. */
    public array $skipped = [];

    public function mount(): void
    {
        $this->form->fill(['kind' => 'exam', 'is_premium' => false]);
    }

    public function form(Schema $schema): Schema
    {
        return $schema->statePath('data')->components([
            Section::make()->columns(2)->schema([
                Radio::make('kind')->label('What are you uploading?')->inline()->required()->live()
                    ->options(['exam' => 'Exam papers', 'solution' => 'Solutions', 'textbook' => 'Textbooks'])
                    // Solutions are usually Premium, also when the paper is free. The admin can still switch it.
                    ->afterStateUpdated(fn (Set $set, ?string $state) => $set('is_premium', $state === 'solution')),
                SubjectFields::select(),
                Toggle::make('is_premium')->label('Premium')->helperText('Applies to every file in this upload.'),
                TextInput::make('source_url')->label('Source link (optional)')->url()->maxLength(1024)
                    ->visible(fn (Get $get) => $get('kind') === 'textbook'),
                PdfUpload::make('uploads', 'files')
                    ->multiple()->maxParallelUploads(3)->required()->storeFileNamesIn('file_names')
                    ->helperText('PDF only, up to 50 MB each. Exam and solution file names must include the year, like "Biology 2022.pdf" and "Biology 2022 - Solutions.pdf". Upload an exam before its solutions.')
                    ->columnSpanFull(),
            ]),
        ]);
    }

    public function content(Schema $schema): Schema
    {
        return $schema->components([
            Form::make([EmbeddedSchema::make('form')])
                ->id('form')
                ->livewireSubmitHandler('addFiles')
                ->footer([Actions::make([Action::make('upload')->label('Upload all')->submit('addFiles')])]),
            Text::make(fn () => $this->skipped ? 'Not added: '.implode(' · ', $this->skipped) : '')
                ->color('danger'),
        ]);
    }

    /** Not named "upload": in the browser Livewire keeps that name for its own file picker. */
    public function addFiles(): void
    {
        $state = $this->form->getState();
        $names = $state['file_names'] ?? [];
        $disk = Storage::disk('content');
        $added = 0;
        $this->skipped = [];

        foreach ((array) $state['files'] as $path) {
            $original = $names[$path] ?? basename($path);

            if (in_array($state['kind'], ['exam', 'solution'], true)) {
                $year = FileNameParser::examYear($original);
                if (! $year) {
                    $disk->delete($path);
                    $this->skipped[] = "$original: no year in the file name";

                    continue;
                }
                $exams = Exam::where(['subject_id' => $state['subject_id'], 'year' => $year, 'is_demo' => false])->get();
                $exam = $exams->first();
                if ($state['kind'] === 'solution') {
                    $problem = match (true) {
                        ! $exam => 'no exam for this year, upload the exam first',
                        // Old exams, from when a year could have Paper 1 and Paper 2.
                        $exams->count() > 1 => 'there are two exams for this year, add the solutions on the page of the right one',
                        $exam->hasSolution() => 'this exam already has solutions',
                        default => null,
                    };
                    if ($problem) {
                        $disk->delete($path);
                        $this->skipped[] = "$original: $problem";

                        continue;
                    }
                    $final = 'solutions/'.basename($path);
                    $disk->move($path, $final);
                    $exam->update(['solution_path' => $final, 'solution_is_premium' => (bool) ($state['is_premium'] ?? false)]);
                    $added++;

                    continue;
                }
                if ($exam && $exam->file_path === null && $exams->count() === 1) { // its questions came first
                    $final = 'exams/'.basename($path);
                    $disk->move($path, $final);
                    $exam->update(['file_path' => $final, 'is_premium' => (bool) ($state['is_premium'] ?? false)]);
                    $added++;

                    continue;
                }
                if ($exam) {
                    $disk->delete($path);
                    $this->skipped[] = "$original: this subject already has an exam for this year";

                    continue;
                }
                $final = 'exams/'.basename($path);
                $disk->move($path, $final);
                Exam::create([
                    'subject_id' => $state['subject_id'], 'year' => $year,
                    'is_premium' => (bool) ($state['is_premium'] ?? false), 'file_path' => $final,
                ]);
            } else {
                $final = 'textbooks/'.basename($path);
                $disk->move($path, $final);
                Textbook::create([
                    'subject_id' => $state['subject_id'], 'title' => FileNameParser::title($original),
                    'source_url' => $state['source_url'] ?? null,
                    'is_premium' => (bool) ($state['is_premium'] ?? false), 'file_path' => $final,
                ]);
            }
            $added++;
        }

        Notification::make()->title("$added file(s) added")->success()->send();
        $this->form->fill(['kind' => $state['kind'], 'subject_id' => $state['subject_id'], 'is_premium' => $state['is_premium'] ?? false]);
    }
}
