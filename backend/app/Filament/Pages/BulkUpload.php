<?php

namespace App\Filament\Pages;

use App\Filament\Support\PdfUpload;
use App\Models\Exam;
use App\Models\Subject;
use App\Models\Textbook;
use App\Support\FileNameParser;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Forms\Components\Radio;
use Filament\Forms\Components\Select;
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
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Illuminate\Support\Facades\Storage;

/**
 * Upload many PDFs at once.
 * Exams: year and paper come from the file name, e.g. "Mathematics 2023 Paper 1.pdf".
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
                    ->options(['exam' => 'Exam papers', 'textbook' => 'Textbooks']),
                Select::make('subject_id')->label('Subject')->options(fn () => Subject::orderBy('sort_order')->pluck('name', 'id'))->required(),
                Toggle::make('is_premium')->label('Premium')->helperText('Applies to every file in this upload.'),
                TextInput::make('source_url')->label('Source link (optional)')->url()->maxLength(1024)
                    ->visible(fn (Get $get) => $get('kind') === 'textbook'),
                PdfUpload::make('uploads', 'files')
                    ->multiple()->maxParallelUploads(3)->required()->storeFileNamesIn('file_names')
                    ->helperText('PDF only, up to 50 MB each. Exam file names must include the year and paper, like "Biology 2022 Paper 2.pdf".')
                    ->columnSpanFull(),
            ]),
        ]);
    }

    public function content(Schema $schema): Schema
    {
        return $schema->components([
            Form::make([EmbeddedSchema::make('form')])
                ->id('form')
                ->livewireSubmitHandler('upload')
                ->footer([Actions::make([Action::make('upload')->label('Upload all')->submit('upload')])]),
            Text::make(fn () => $this->skipped ? 'Not added: '.implode(' · ', $this->skipped) : '')
                ->color('danger'),
        ]);
    }

    public function upload(): void
    {
        $state = $this->form->getState();
        $names = $state['file_names'] ?? [];
        $disk = Storage::disk('content');
        $added = 0;
        $this->skipped = [];

        foreach ((array) $state['files'] as $path) {
            $original = $names[$path] ?? basename($path);

            if ($state['kind'] === 'exam') {
                $parsed = FileNameParser::examYearAndPaper($original);
                if (! $parsed) {
                    $disk->delete($path);
                    $this->skipped[] = "$original: year or paper number not found in the file name";

                    continue;
                }
                $exists = Exam::where(['subject_id' => $state['subject_id'], 'year' => $parsed['year'], 'paper' => $parsed['paper']])->exists();
                if ($exists) {
                    $disk->delete($path);
                    $this->skipped[] = "$original: this year and paper already exist";

                    continue;
                }
                $final = 'exams/'.basename($path);
                $disk->move($path, $final);
                Exam::create([
                    'subject_id' => $state['subject_id'], 'year' => $parsed['year'], 'paper' => $parsed['paper'],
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
