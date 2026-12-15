<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['quiz_id', 'prompt', 'topic', 'options', 'correct_index', 'explanation', 'source', 'sort_order'])]
class QuizQuestion extends Model
{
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
