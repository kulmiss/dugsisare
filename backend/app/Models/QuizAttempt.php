<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/** One finished quiz, or a set of questions practised by topic, from My mistakes or from Saved questions. The server marks the answers, never the phone. */
#[Fillable(['user_id', 'quiz_id', 'subject_id', 'client_id', 'quiz_title', 'mode', 'correct', 'total', 'answered', 'duration_seconds', 'completed_at'])]
class QuizAttempt extends Model
{
    /** Practised questions of more than one exam. They count for topics, the daily goal and the streak, not as an exam done. */
    public const MIXED = ['topic', 'mistakes', 'saved'];

    public function scopeWholeExams(Builder $q): void
    {
        $q->whereNotIn('mode', self::MIXED);
    }

    protected function casts(): array
    {
        return ['completed_at' => 'datetime', 'correct' => 'integer', 'total' => 'integer', 'answered' => 'integer', 'duration_seconds' => 'integer'];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function subject(): BelongsTo
    {
        return $this->belongsTo(Subject::class);
    }

    public function answers(): HasMany
    {
        return $this->hasMany(QuizAttemptAnswer::class);
    }

    public function percent(): int
    {
        return $this->total === 0 ? 0 : (int) round($this->correct * 100 / $this->total);
    }
}
