<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;

#[Fillable(['quiz_attempt_id', 'question_id', 'topic', 'is_correct'])]
class QuizAttemptAnswer extends Model
{
    public $timestamps = false;

    protected function casts(): array
    {
        return ['is_correct' => 'boolean'];
    }
}
