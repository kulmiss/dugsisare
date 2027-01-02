<?php

namespace App\Services\Exams;

use App\Models\Exam;

/** What loading one exam file did. */
class ImportResult
{
    public int $added = 0;

    public int $corrected = 0;

    public int $removed = 0;

    public int $questions = 0;

    /** @var list<string> "exam PDF" and "solutions PDF", when this file brought a new one */
    public array $newPdfs = [];

    /** @var list<string> the PDFs the exam has now */
    public array $pdfs = [];

    public bool $newExam = false;

    public bool $detailsChanged = false;

    public function __construct(public Exam $exam) {}

    public function status(): string
    {
        return match (true) {
            $this->newExam => 'created',
            $this->added + $this->corrected + $this->removed > 0, $this->newPdfs !== [], $this->detailsChanged => 'updated',
            default => 'unchanged',
        };
    }

    /** "updated (1 corrected). 55 questions, exam PDF." */
    public function summary(): string
    {
        $changes = $this->status() === 'updated' ? $this->changes() : '';

        return $this->status().($changes ? " ($changes)" : '').". {$this->has()}.";
    }

    /** "55 questions, exam PDF, solutions PDF" */
    public function has(): string
    {
        return implode(', ', [$this->questions.' '.($this->questions === 1 ? 'question' : 'questions'), ...($this->pdfs ?: ['no PDF'])]);
    }

    /** "3 corrected, new solutions PDF", or nothing when all is as it was. */
    public function changes(): string
    {
        return implode(', ', array_filter([
            $this->added ? "$this->added added" : null,
            $this->corrected ? "$this->corrected corrected" : null,
            $this->removed ? "$this->removed removed" : null,
            ...array_map(fn ($p) => "new $p", $this->newPdfs),
        ]));
    }
}
