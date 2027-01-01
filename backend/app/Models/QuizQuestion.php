<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

/** One question of an exam. Text between $ signs is a formula (LaTeX), in the prompt, the options and the steps. */
#[Fillable(['quiz_id', 'number', 'prompt', 'topic', 'options', 'correct_index', 'explanation', 'steps', 'source', 'image_path', 'sort_order'])]
class QuizQuestion extends Model
{
    protected static function booted(): void
    {
        static::saving(function (QuizQuestion $question) {
            if ($question->isDirty('number') && $question->number !== null) {
                $question->sort_order = $question->number;
            }
            if ($question->isDirty('image_path')) {
                $question->readImage();
            }
        });
        static::saved(function (QuizQuestion $question) {
            if ($question->replacedImage) {
                // Only when the change is final: if saving fails, the old picture is still needed.
                $old = $question->replacedImage;
                DB::afterCommit(fn () => Storage::disk('content')->delete($old));
                $question->replacedImage = null;
            }
        });
        static::deleted(function (QuizQuestion $question) {
            if ($old = $question->image_path) {
                DB::afterCommit(fn () => Storage::disk('content')->delete($old));
            }
        });
    }

    private ?string $replacedImage = null;

    /** The app keeps room for the picture before it has loaded, and asks for it again only when it changed. */
    private function readImage(): void
    {
        $this->replacedImage = $this->getOriginal('image_path');
        $disk = Storage::disk('content');
        $there = $this->image_path && $disk->exists($this->image_path);
        $size = $there ? (@getimagesize($disk->path($this->image_path)) ?: null) : null;
        $this->forceFill([
            'image_size' => $there ? $disk->size($this->image_path) : 0,
            'image_sha256' => $there ? hash_file('sha256', $disk->path($this->image_path)) : null,
            'image_width' => $size[0] ?? null,
            'image_height' => $size[1] ?? null,
        ]);
    }

    protected function casts(): array
    {
        return ['options' => 'array', 'steps' => 'array', 'correct_index' => 'integer', 'number' => 'integer',
            'image_size' => 'integer', 'image_width' => 'integer', 'image_height' => 'integer'];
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

    public function reports(): HasMany
    {
        return $this->hasMany(QuestionReport::class, 'question_id');
    }
}
