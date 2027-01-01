<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable(['grade_id', 'name', 'icon', 'sort_order'])]
class Subject extends Model
{
    use HasFactory;

    /** Line-icon keys the app knows. */
    public const ICONS = [
        'math' => 'Mathematics', 'physics' => 'Physics', 'chemistry' => 'Chemistry', 'biology' => 'Biology',
        'language' => 'Language', 'islamic' => 'Islamic studies', 'history' => 'History', 'geography' => 'Geography',
        'business' => 'Business', 'tech' => 'Technology', 'book' => 'Other',
    ];

    protected static function booted(): void
    {
        // The database would remove the rows by itself (cascade), but then their PDF files
        // would stay on the disk forever. Delete them one by one so each file goes too.
        static::deleting(function (Subject $subject) {
            $subject->exams()->get()->each->delete();
            $subject->textbooks()->get()->each->delete();
        });
    }

    public function grade(): BelongsTo
    {
        return $this->belongsTo(Grade::class);
    }

    public function exams(): HasMany
    {
        return $this->hasMany(Exam::class);
    }

    public function textbooks(): HasMany
    {
        return $this->hasMany(Textbook::class);
    }

    public function quizzes(): HasMany
    {
        return $this->hasMany(Quiz::class);
    }

    /**
     * Subjects with no files are hidden from students.
     * $on: feature switches (exams, textbooks, quizzes); a switched-off kind does not count.
     */
    public function scopeWithContent(Builder $q, array $on = []): Builder
    {
        $exams = $on['exams'] ?? true;
        $books = $on['textbooks'] ?? true;
        $quizzes = $on['quizzes'] ?? true;

        return $q->where(function ($w) use ($exams, $books, $quizzes) {
            $w->whereRaw('1 = 0');
            if ($exams) {
                $w->orWhereHas('exams', fn ($e) => $e->withPaper());
            }
            if ($books) {
                $w->orWhereHas('textbooks');
            }
            if ($quizzes) {
                $w->orWhereHas('quizzes', fn ($z) => $z->visible());
            }
        });
    }
}
