<?php

namespace App\Models;

use App\Models\Concerns\HasContentFile;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/** One national exam question paper (Paper 1 or Paper 2) for one year. */
#[Fillable(['subject_id', 'year', 'paper', 'file_path', 'is_premium'])]
class Exam extends Model
{
    use HasContentFile, HasFactory;

    protected static function booted(): void
    {
        // A real paper takes the place of the sample one for the same year.
        static::saving(function (Exam $exam) {
            if (! $exam->is_demo) {
                self::where('is_demo', true)->whereKeyNot($exam->id)
                    ->where(['subject_id' => $exam->subject_id, 'year' => $exam->year, 'paper' => $exam->paper])
                    ->get()->each->delete();
            }
        });
    }

    protected function casts(): array
    {
        return ['is_demo' => 'boolean', 'is_premium' => 'boolean', 'year' => 'integer', 'paper' => 'integer', 'file_size' => 'integer', 'download_count' => 'integer'];
    }

    public function subject(): BelongsTo
    {
        return $this->belongsTo(Subject::class);
    }

    public function title(): string
    {
        return "{$this->subject->name} {$this->year} Paper {$this->paper}".($this->is_demo ? ' (sample)' : '');
    }
}
