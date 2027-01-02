<?php

namespace App\Services\Exams;

use App\Models\Exam;
use App\Models\Grade;
use App\Models\Quiz;
use App\Models\QuizQuestion;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Throwable;

/**
 * Loads one exam from its file: the questions, the exam PDF and the solutions PDF. Live at once.
 * Loading it again corrects what changed and makes no copies: the exam is found by subject and year, and a
 * question by its number. Students' scores, and the Free or Premium the admin chose, stay as they are.
 */
class ExamImporter
{
    private const IMAGES = [IMAGETYPE_PNG => 'png', IMAGETYPE_JPEG => 'jpg', IMAGETYPE_WEBP => 'webp'];

    /**
     * @param  ?Exam  $into  only load it if it is this exam (the import button on an exam's page)
     * @param  bool  $premium  for a quiz that is new; one that is there keeps its own
     * @param  list<int>  $loaded  exams that came from the same big zip: a second file for one must not replace the first
     *
     * @throws InvalidExamFile when something is wrong; then nothing has changed
     */
    public function import(string|ExamSource $source, ?Exam $into = null, bool $premium = false, array $loaded = []): ImportResult
    {
        $source = is_string($source) ? ExamSource::open($source) : $source;
        $data = json_decode(preg_replace('/^\xEF\xBB\xBF/', '', $source->json()), true);
        if (! is_array($data)) {
            throw new InvalidExamFile(['quiz.json is not valid JSON ('.json_last_error_msg().').']);
        }

        [$questions, $problems] = $this->questions($source, $data['questions'] ?? []);
        $minutes = $data['time_limit_minutes'] ?? null;
        if ($minutes !== null && (! is_int($minutes) || $minutes < 1 || $minutes > 600)) {
            $problems[] = '"time_limit_minutes" must be a number of minutes, like 120.';
        }
        $pdfs = [];
        foreach (['exam.pdf' => 'file_path', 'solutions.pdf' => 'solution_path'] as $name => $column) {
            $pdf = $source->stream($name, ExamSource::MAX_PDF);
            if ($pdf !== null && ! str_contains((string) fread($pdf, 1024), '%PDF-')) {
                $problems[] = "$name is not a PDF.";
            } elseif ($pdf !== null) {
                $pdfs[$column] = $pdf;
            }
        }
        if ($questions === [] && $pdfs === [] && $problems === []) {
            $problems[] = 'There are no questions and no PDFs in this file.';
        }
        if ($problems) {
            throw new InvalidExamFile($problems);
        }

        $exam = $this->exam($data, $into);
        if (in_array($exam->id, $loaded, true)) {
            throw new InvalidExamFile(["{$exam->title()} is in this zip twice. Only the first one was loaded."]);
        }
        $written = [];
        try {
            return DB::transaction(function () use ($source, $exam, $questions, $minutes, $pdfs, $premium, &$written) {
                $result = new ImportResult($exam);
                $result->newExam = ! $exam->exists;
                if (! $exam->exists) {
                    $exam->save();
                }
                if ($questions !== []) {
                    $this->saveQuestions($source, $exam, $questions, $minutes, $premium, $result, $written);
                }
                $this->savePdfs($exam, $pdfs, $result, $written);

                $exam->refresh();
                $result->questions = $exam->quiz?->questions()->count() ?? 0;
                $result->pdfs = array_values(array_filter([$exam->file_path ? 'exam PDF' : null, $exam->solution_path ? 'solutions PDF' : null]));

                return $result;
            });
        } catch (Throwable $e) {
            Storage::disk('content')->delete($written);
            throw $e;
        }
    }

    private function exam(array $data, ?Exam $into): Exam
    {
        foreach (['grade', 'subject'] as $key) {
            if (! is_string($data[$key] ?? null) || trim($data[$key]) === '') {
                throw new InvalidExamFile(["\"$key\" is missing in quiz.json."]);
            }
        }
        $year = $data['year'] ?? null;
        if (! is_int($year) || $year < 1990 || $year > (int) date('Y') + 1) {
            throw new InvalidExamFile(['"year" in quiz.json must be the year of the exam, like 2025.']);
        }
        $same = fn (string $a, string $b) => mb_strtolower(Str::squish($a)) === mb_strtolower(Str::squish($b));
        $grade = Grade::with('subjects')->get()->first(fn (Grade $g) => $same($g->name, $data['grade']))
            ?? throw new InvalidExamFile(["There is no grade named \"{$data['grade']}\". The grades are: ".Grade::orderBy('sort_order')->pluck('name')->implode(', ').'.']);
        $subject = $grade->subjects->first(fn ($s) => $same($s->name, $data['subject']))
            ?? throw new InvalidExamFile(["{$grade->name} has no subject named \"{$data['subject']}\". Its subjects are: ".$grade->subjects->pluck('name')->implode(', ').'.']);

        if ($into) {
            if ($into->subject_id !== $subject->id || $into->year !== $year) {
                throw new InvalidExamFile(["This file is for {$subject->name} $year ({$grade->name}), not for {$into->title()} ({$into->subject->grade->name})."]);
            }
            if ($into->is_demo) {
                // Removing the sample data removes this exam, and the real questions would go with it.
                throw new InvalidExamFile(['This is a sample exam. Load the file from the list of exams, and the real exam takes its place.']);
            }

            return $into;
        }
        $there = Exam::where(['subject_id' => $subject->id, 'year' => $year, 'is_demo' => false])->limit(2)->get();
        if ($there->count() > 1) {
            throw new InvalidExamFile(["There are two exams for {$subject->name} $year. Open the right one in the admin and load the file there."]);
        }

        return $there->first() ?? new Exam(['subject_id' => $subject->id, 'year' => $year]);
    }

    /** @return array{list<array<string,mixed>>, list<string>} questions ready to save, and what is wrong */
    private function questions(ExamSource $source, mixed $list): array
    {
        if (! is_array($list) || ! array_is_list($list)) {
            return [[], ['"questions" in quiz.json must be a list.']];
        }
        $out = $problems = $seen = [];
        foreach ($list as $i => $q) {
            $n = is_array($q) ? ($q['number'] ?? null) : null;
            if (! is_int($n) || $n < 1 || $n > 999) {
                $problems[] = 'Question '.($i + 1).' in the list has no number.';

                continue;
            }
            $wrong = function (string $what) use (&$problems, $n) {
                $problems[] = "Question $n: $what";
            };
            if (isset($seen[$n])) {
                $wrong('this number is there twice.');

                continue;
            }
            $seen[$n] = true;
            $text = fn (mixed $v) => is_string($v) || is_int($v) || is_float($v) ? trim((string) $v) : '';
            $options = is_array($q['options'] ?? null) ? array_map($text, array_values($q['options'])) : [];
            $steps = is_array($q['steps'] ?? null) ? array_map($text, array_values($q['steps'])) : [];
            $prompt = $text($q['prompt'] ?? null);
            $correct = $q['correct'] ?? null;
            if ($prompt === '') {
                $wrong('the question text is missing.');
            }
            if (count($options) < 2 || count($options) > 6 || in_array('', $options, true)) {
                $wrong('it needs 2 to 6 options, and none can be empty.');
            } elseif (count(array_unique($options)) < count($options)) {
                $wrong('two options are the same.');
            }
            if (! is_int($correct) || ! isset($options[$correct])) {
                $wrong('"correct" must be the place of the right option, counted from 0.');
            }
            if (mb_strlen($text($q['topic'] ?? null)) > 120) {
                $wrong('the topic is too long.');
            }
            foreach ([$prompt, ...$options, ...$steps] as $t) {
                if (preg_match_all('/(?<!\\\\)\$/', $t) % 2) {
                    $wrong('a formula has only one $ sign. It needs one before and one after.');
                    break;
                }
            }
            $image = null;
            if (filled($q['image'] ?? null)) {
                $image = is_string($q['image']) ? $source->read($q['image'], ExamSource::MAX_IMAGE) : null;
                $type = $image === null ? null : (@getimagesizefromstring($image)[2] ?? null);
                if ($image === null) {
                    $wrong('its picture '.$text($q['image']).' is not in the file.');
                } elseif (! isset(self::IMAGES[$type])) {
                    $wrong('its picture must be a PNG, JPG or WebP.');
                } else {
                    // Not the picture itself: all of them together can be too much for the memory.
                    $image = ['name' => $q['image'], 'ext' => self::IMAGES[$type], 'sha256' => hash('sha256', $image)];
                }
            }
            $out[] = ['number' => $n, 'topic' => $text($q['topic'] ?? null) ?: null, 'prompt' => $prompt, 'options' => $options, 'correct_index' => $correct,
                'steps' => array_values(array_filter($steps, fn ($s) => $s !== '')), 'image' => $image];
        }

        return [$out, $problems];
    }

    /** @param list<string> $written files to delete again if this fails */
    private function saveQuestions(ExamSource $source, Exam $exam, array $questions, ?int $minutes, bool $premium, ImportResult $result, array &$written): void
    {
        $quiz = $exam->quiz()->first() ?? new Quiz(['exam_id' => $exam->id, 'is_premium' => $premium]);
        $quiz->fill(['subject_id' => $exam->subject_id, 'title' => $exam->title()]);
        if (! $quiz->exists) {
            $quiz->status = Quiz::APPROVED; // one the admin has hidden stays hidden
        }
        if ($minutes !== null) {
            $quiz->time_limit_minutes = $minutes;
        }
        $result->detailsChanged = $quiz->isDirty();
        $quiz->save();

        $old = $quiz->questions()->get()->keyBy('number');
        foreach ($questions as $q) {
            $row = $old->pull($q['number']) ?? new QuizQuestion(['quiz_id' => $quiz->id]);
            $row->fill(['explanation' => null] + array_diff_key($q, ['image' => 1]));
            $image = $q['image'];
            if (($image['sha256'] ?? null) !== $row->image_sha256) {
                $row->image_path = $image
                    ? $this->write("questions/{$quiz->id}", $image['ext'], $source->read($image['name'], ExamSource::MAX_IMAGE), $written)
                    : null;
            }
            if (! $row->exists) {
                $result->added++;
            } elseif ($row->isDirty()) {
                $result->corrected++;
            }
            $row->save();
        }
        $result->removed = $old->count();
        $old->each->delete();
    }

    /** @param array<string,resource> $pdfs */
    private function savePdfs(Exam $exam, array $pdfs, ImportResult $result, array &$written): void
    {
        foreach ($pdfs as $column => $pdf) {
            [$sha, $folder, $label] = $column === 'file_path' ? ['file_sha256', 'exams', 'exam PDF'] : ['solution_sha256', 'solutions', 'solutions PDF'];
            rewind($pdf);
            $hash = hash_init('sha256');
            hash_update_stream($hash, $pdf);
            if (hash_final($hash) === $exam->{$sha}) {
                continue;
            }
            rewind($pdf);
            $exam->{$column} = $this->write($folder, 'pdf', $pdf, $written);
            $result->newPdfs[] = $label;
        }
        $exam->save();
    }

    /** @param string|resource $data */
    private function write(string $folder, string $ext, $data, array &$written): string
    {
        $path = "$folder/".Str::random(40).".$ext";
        $written[] = $path;
        Storage::disk('content')->put($path, $data);

        return $path;
    }
}
