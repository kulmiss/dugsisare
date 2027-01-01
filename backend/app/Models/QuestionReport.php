<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Support\Facades\DB;

/** "This question has a mistake", said by one or more students for the same reason. */
#[Fillable(['question_id', 'reason', 'students', 'reported_at', 'fixed_at'])]
class QuestionReport extends Model
{
    /** key the app sends => words in the admin */
    public const REASONS = [
        'answer' => 'The answer is wrong',
        'unclear' => 'The question is not clear',
        'picture' => 'The picture or formula is wrong',
        'other' => 'Something else',
    ];

    protected function casts(): array
    {
        return ['students' => 'integer', 'reported_at' => 'datetime', 'fixed_at' => 'datetime'];
    }

    public function question(): BelongsTo
    {
        return $this->belongsTo(QuizQuestion::class, 'question_id');
    }

    public function users(): BelongsToMany
    {
        return $this->belongsToMany(User::class);
    }

    public function scopeOpen(Builder $q): void
    {
        $q->whereNull('fixed_at');
    }

    /** Each student counts once, until a teacher marks it as fixed. Reported again after that, it opens again. */
    public static function add(QuizQuestion $question, string $reason, User $user): void
    {
        $report = self::createOrFirst(['question_id' => $question->id, 'reason' => $reason]);
        DB::transaction(function () use ($report, $user) {
            $report = self::whereKey($report->id)->lockForUpdate()->firstOrFail();
            if ($report->fixed_at) {
                $report->users()->detach();
                $report->fill(['fixed_at' => null, 'students' => 0]);
            }
            if ($report->users()->syncWithoutDetaching([$user->id])['attached']) {
                $report->fill(['students' => $report->students + 1, 'reported_at' => now()]);
            }
            $report->save();
        });
    }
}
