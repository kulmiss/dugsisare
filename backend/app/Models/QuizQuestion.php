<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['quiz_id', 'prompt', 'options', 'correct_index', 'explanation', 'source', 'sort_order'])]
class QuizQuestion extends Model
{
    protected function casts(): array
    {
        return ['options' => 'array', 'correct_index' => 'integer'];
    }

    public function quiz(): BelongsTo
    {
        return $this->belongsTo(Quiz::class);
    }
}
