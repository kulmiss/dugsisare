<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/** The questions of one exam. Every quiz is a real exam; one without an exam is from before that and stays hidden. */
#[Fillable(['exam_id', 'subject_id', 'title', 'status', 'time_limit_minutes', 'is_premium', 'review_note', 'approved_at'])]
class Quiz extends Model
{
    use HasFactory;

    public const NEEDS_REVIEW = 'needs_review';

    public const APPROVED = 'approved';

    protected $attributes = ['status' => self::NEEDS_REVIEW];

    protected function casts(): array
    {
        return ['is_demo' => 'boolean', 'is_premium' => 'boolean', 'time_limit_minutes' => 'integer', 'approved_at' => 'datetime'];
    }

    protected static function booted(): void
    {
        // Remember when a quiz first goes live, for the "new quiz" notification.
        static::saving(function (Quiz $quiz) {
            if ($quiz->status === self::APPROVED && $quiz->approved_at === null) {
                $quiz->approved_at = now();
            }
        });
        // One by one, so the pictures go too (the database cascade would leave them on the disk).
        static::deleting(fn (Quiz $quiz) => $quiz->questions()->whereNotNull('image_path')->get()->each->delete());
    }

    public function subject(): BelongsTo
    {
        return $this->belongsTo(Subject::class);
    }

    public function exam(): BelongsTo
    {
        return $this->belongsTo(Exam::class);
    }

    public function questions(): HasMany
    {
        return $this->hasMany(QuizQuestion::class)->orderBy('sort_order');
    }

    /** Times a student finished this quiz. */
    public function attempts(): HasMany
    {
        return $this->hasMany(QuizAttempt::class);
    }

    public function isLive(): bool
    {
        return $this->status === self::APPROVED && $this->exam_id !== null;
    }

    public function scopeVisible(Builder $q): Builder
    {
        return $q->where('status', self::APPROVED)->whereNotNull('exam_id');
    }
}
