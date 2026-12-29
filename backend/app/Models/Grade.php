<?php

namespace App\Models;

use App\Support\Features;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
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

    /** Grades students can see: switched on, with at least one thing in them to open. */
    public function scopeShown(Builder $q): Builder
    {
        return $q->where('is_active', true)
            ->whereHas('subjects', fn ($s) => $s->withContent(app(Features::class)->all()));
    }

    public function isShown(): bool
    {
        return self::shown()->whereKey($this->id)->exists();
    }

    /** For students who have not picked a grade: the highest one they can see, or the highest one while all are empty. */
    public static function default(): ?self
    {
        $highest = fn (Builder $q) => $q->orderByDesc('sort_order')->orderBy('id')->first();

        return $highest(self::shown()) ?? $highest(self::where('is_active', true));
    }

    /** True when a subject of this grade holds an exam, a textbook or a quiz. */
    public function hasContent(): bool
    {
        return $this->subjects()->where(fn ($q) => $q->has('exams')->orHas('textbooks')->orHas('quizzes'))->exists();
    }
}
