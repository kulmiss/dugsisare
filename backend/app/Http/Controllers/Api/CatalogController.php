<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Exam;
use App\Models\Grade;
use App\Models\Quiz;
use App\Models\Subject;
use App\Models\Textbook;
use App\Services\Progress\ProgressService;
use App\Support\Settings;
use Illuminate\Http\JsonResponse;

/** Public lists. The app caches them so it works offline. */
class CatalogController extends Controller
{
    public function config(Settings $s, ProgressService $progress): JsonResponse
    {
        return response()->json([
            'maintenance' => $s->maintenance(),
            'announcement' => $s->announcement(),
            'min_app_version' => $s->minAppVersion(),
            'prices' => ['monthly' => $s->priceMonthly(), 'yearly' => $s->priceYearly(), 'currency' => 'USD'],
            'exam' => $progress->exam(),
            'support' => ['whatsapp' => $s->get('support_whatsapp'), 'email' => $s->get('support_email')],
        ]);
    }

    public function catalog(): JsonResponse
    {
        $grades = Grade::where('is_active', true)->orderBy('sort_order')->get()->map(fn (Grade $g) => [
            'id' => $g->id,
            'name' => $g->name,
            'subjects' => Subject::where('grade_id', $g->id)->withContent()
                ->withCount(['exams', 'textbooks', 'quizzes' => fn ($q) => $q->visible()])
                ->orderBy('sort_order')->orderBy('name')->get()
                ->map(fn (Subject $s) => [
                    'id' => $s->id,
                    'name' => $s->name,
                    'icon' => $s->icon,
                    'exam_count' => $s->exams_count,
                    'book_count' => $s->textbooks_count,
                    'quiz_count' => $s->quizzes_count,
                ])->values(),
        ]);

        return response()->json(['grades' => $grades]);
    }

    public function subject(Subject $subject): JsonResponse
    {
        $exams = $subject->exams()->orderByDesc('year')->orderBy('paper')->get()->map(fn (Exam $e) => [
            'id' => $e->id,
            'title' => "{$subject->name} {$e->year} Paper {$e->paper}",
            'year' => $e->year,
            'paper' => $e->paper,
            'is_premium' => $e->is_premium,
            'is_new' => $e->isNew(),
            'size' => $e->file_size,
            'sha256' => $e->file_sha256,
            'updated_at' => $e->updated_at?->toIso8601String(),
        ]);
        $books = $subject->textbooks()->orderBy('sort_order')->orderBy('title')->get()->map(fn (Textbook $b) => [
            'id' => $b->id,
            'title' => $b->title,
            'is_premium' => $b->is_premium,
            'is_new' => $b->isNew(),
            'size' => $b->file_size,
            'sha256' => $b->file_sha256,
            'updated_at' => $b->updated_at?->toIso8601String(),
        ]);
        $quizzes = $subject->quizzes()->visible()->withCount('questions')->orderBy('title')->get()->map(fn (Quiz $q) => [
            'id' => $q->id,
            'title' => $q->title,
            'is_premium' => $q->is_premium,
            'question_count' => $q->questions_count,
            'time_limit_minutes' => $q->time_limit_minutes,
        ]);

        return response()->json([
            'id' => $subject->id,
            'name' => $subject->name,
            'icon' => $subject->icon,
            'exams' => $exams,
            'textbooks' => $books,
            'quizzes' => $quizzes,
        ]);
    }
}
