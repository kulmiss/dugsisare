<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['quiz_id', 'prompt', 'topic', 'options', 'correct_index', 'explanation', 'source', 'sort_order'])]
class QuizQuestion extends Model
{
    protected static function booted(): void
    {
        // The admin changed a question of a demo quiz: the quiz is theirs now (see Quiz).
        static::saved(function (QuizQuestion $question) {
            if ($question->wasRecentlyCreated || $question->wasChanged(['prompt', 'topic', 'options', 'correct_index', 'explanation', 'source'])) {
                Quiz::whereKey($question->quiz_id)->where('is_demo', true)->update(['is_demo' => false]);
            }
        });
    }

    protected function casts(): array
    {
        return ['options' => 'array', 'correct_index' => 'integer'];
    }

    /** The topic used for weak-topic tracking: the question's own, or the quiz title. */
    public function topicName(): string
    {
        $t = trim((string) $this->topic);

        return $t !== '' ? $t : (string) $this->quiz?->title;
    }

    public function quiz(): BelongsTo
    {
        return $this->belongsTo(Quiz::class);
    }
}
