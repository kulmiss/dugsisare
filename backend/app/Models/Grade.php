<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

/** A school year, like "Grade 12". Its subjects hold the exams, books and quizzes. */
#[Fillable(['name', 'sort_order', 'is_active', 'exam_date'])]
class Grade extends Model
{
    use HasFactory;

    protected $attributes = ['is_active' => true];

    protected function casts(): array
    {
        return ['is_active' => 'boolean', 'sort_order' => 'integer', 'exam_date' => 'date:Y-m-d'];
    }

    protected static function booted(): void
    {
        // One by one, so each subject also removes its PDF files (the database cascade would not).
        static::deleting(fn (Grade $grade) => $grade->subjects()->get()->each->delete());
    }

    public function subjects(): HasMany
    {
        return $this->hasMany(Subject::class)->orderBy('sort_order');
    }

    /** Students who picked this grade in the app. */
    public function students(): HasMany
    {
        return $this->hasMany(User::class)->where('is_admin', false);
    }

    /** For students who have not picked a grade: the highest one shown in the app (Grade 12). */
    public static function default(): ?self
    {
        return self::where('is_active', true)->orderByDesc('sort_order')->orderBy('id')->first();
    }

    /** True when a subject of this grade holds an exam, a textbook or a quiz. */
    public function hasContent(): bool
    {
        return $this->subjects()->where(fn ($q) => $q->has('exams')->orHas('textbooks')->orHas('quizzes'))->exists();
    }
}
