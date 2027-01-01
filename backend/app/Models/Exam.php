<?php

namespace App\Models;

use App\Models\Concerns\HasContentFile;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasOne;

/** One national exam: one subject, one year. Its question paper, its solutions and its quiz, as far as they are there. */
#[Fillable(['subject_id', 'year', 'file_path', 'is_premium', 'solution_path', 'solution_is_premium'])]
class Exam extends Model
{
    use HasContentFile, HasFactory;

    protected static function booted(): void
    {
        static::saving(function (Exam $exam) {
            if ($exam->isDirty('solution_path')) {
                // A corrected file is not a new one: the date stays, so nobody is told twice.
                $exam->solution_added_at = $exam->solution_path ? ($exam->solution_added_at ?? now()) : null;
            }
        });

        // The quiz is this exam, so it moves and is named with it.
        static::saved(function (Exam $exam) {
            if ($exam->wasChanged('is_demo') && ! $exam->is_demo) {
                // A real paper in a sample exam: the made-up questions do not belong to it.
                $exam->quiz()->where('is_demo', true)->first()?->delete();
                $exam->unsetRelation('quiz');
            }
            if ($exam->wasChanged(['subject_id', 'year', 'is_demo'])) {
                $exam->unsetRelation('subject');
                $exam->quiz?->update(['subject_id' => $exam->subject_id, 'title' => $exam->title()]);
            }
        });

        // Not left to the database: the pictures of the questions must go too.
        static::deleting(fn (Exam $exam) => $exam->quiz()->first()?->delete());

        // A sample paper makes way for whatever the admin puts in its subject and year.
        static::saving(function (Exam $exam) {
            self::where('is_demo', true)->whereKeyNot($exam->id)
                ->where(['subject_id' => $exam->subject_id, 'year' => $exam->year])
                ->get()->each->delete();
        });
    }

    protected function casts(): array
    {
        return ['is_demo' => 'boolean', 'is_premium' => 'boolean', 'year' => 'integer', 'file_size' => 'integer', 'download_count' => 'integer',
            'solution_is_premium' => 'boolean', 'solution_size' => 'integer', 'solution_download_count' => 'integer', 'solution_added_at' => 'datetime'];
    }

    protected function contentFiles(): array
    {
        return ['file_path' => ['file_size', 'file_sha256'], 'solution_path' => ['solution_size', 'solution_sha256']];
    }

    public function scopeWithPaper(Builder $query): void
    {
        $query->whereNotNull('file_path');
    }

    public function scopeWithSolution(Builder $query): void
    {
        $query->whereNotNull('solution_path');
    }

    public function hasSolution(): bool
    {
        return $this->solution_path !== null;
    }

    public function isSolutionNew(): bool
    {
        return $this->solution_added_at !== null && $this->solution_added_at->gt(now()->subDays(7));
    }

    public function solutionTitle(): string
    {
        return $this->title().' solutions';
    }

    public function quiz(): HasOne
    {
        return $this->hasOne(Quiz::class);
    }

    public function subject(): BelongsTo
    {
        return $this->belongsTo(Subject::class);
    }

    public function title(): string
    {
        return "{$this->subject->name} {$this->year}".($this->is_demo ? ' (sample)' : '');
    }
}
