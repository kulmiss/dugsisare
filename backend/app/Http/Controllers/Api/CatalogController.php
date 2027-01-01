<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Exam;
use App\Models\Grade;
use App\Models\Quiz;
use App\Models\Subject;
use App\Models\Textbook;
use App\Services\Progress\ProgressService;
use App\Support\Features;
use App\Support\Settings;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** Public lists. The app caches them so it works offline. */
class CatalogController extends Controller
{
    public function config(Request $request, Settings $s, ProgressService $progress, Features $features): Response
    {
        return $this->etagged($request, [
            'maintenance' => $s->maintenance(),
            'announcement' => $s->announcement(),
            'min_app_version' => $s->minAppVersion(),
            'prices' => ['monthly' => $s->priceMonthly(), 'yearly' => $s->priceYearly(), 'currency' => 'USD'],
            'exam' => $features->on('exam_countdown') ? $progress->exam(Grade::default()) : ['date' => null, 'days_left' => null],
            'features' => $features->all(),
            'support' => ['whatsapp' => $s->get('support_whatsapp'), 'email' => $s->get('support_email')],
        ]);
    }

    public function catalog(Request $request, ProgressService $progress, Features $features): Response
    {
        $on = $features->all();
        // Empty grades are hidden, like empty subjects.
        // Highest grade first: app versions from before the grade picker show only the first one.
        $grades = Grade::shown()->orderByDesc('sort_order')->orderBy('id')->get()->map(fn (Grade $g) => [
            'id' => $g->id,
            'name' => $g->name,
            'order' => $g->sort_order,
            // The date only: the phone counts the days, so this list stays the same (304) from day to day.
            'exam_date' => $features->on('exam_countdown') ? $progress->exam($g)['date'] : null,
            'subjects' => Subject::where('grade_id', $g->id)->withContent($on)
                ->withCount(['exams', 'textbooks', 'quizzes' => fn ($q) => $q->visible()])
                ->orderBy('sort_order')->orderBy('name')->get()
                ->map(fn (Subject $s) => [
                    'id' => $s->id,
                    'name' => $s->name,
                    'icon' => $s->icon,
                    'exam_count' => $on['exams'] ? $s->exams_count : 0,
                    'book_count' => $on['textbooks'] ? $s->textbooks_count : 0,
                    'quiz_count' => $on['quizzes'] ? $s->quizzes_count : 0,
                ])->values(),
        ]);

        return $this->etagged($request, ['grades' => $grades]);
    }

    public function subject(Request $request, Subject $subject, Features $features): Response
    {
        $on = $features->all();
        $exams = ! $on['exams'] ? collect() : $subject->exams()->orderByDesc('year')->orderBy('id')->get()->map(fn (Exam $e) => [
            'id' => $e->id,
            'title' => $e->setRelation('subject', $subject)->title(),
            'year' => $e->year,
            'paper' => 1, // gone, but app versions from before that print this number
            'is_premium' => $e->is_premium,
            'is_new' => $e->isNew(),
            'size' => $e->file_size,
            'sha256' => $e->file_sha256,
            'updated_at' => $e->updated_at?->toIso8601String(),
            // Its own key, not a new list: app versions from before solutions skip it.
            'solution' => $on['solutions'] && $e->hasSolution() ? [
                'title' => $e->solutionTitle(),
                'is_premium' => $e->solution_is_premium,
                'is_new' => $e->isSolutionNew(),
                'size' => $e->solution_size,
                'sha256' => $e->solution_sha256,
            ] : null,
        ]);
        $books = ! $on['textbooks'] ? collect() : $subject->textbooks()->orderBy('sort_order')->orderBy('title')->get()->map(fn (Textbook $b) => [
            'id' => $b->id,
            'title' => $b->title,
            'is_premium' => $b->is_premium,
            'is_new' => $b->isNew(),
            'size' => $b->file_size,
            'sha256' => $b->file_sha256,
            'updated_at' => $b->updated_at?->toIso8601String(),
        ]);
        $quizzes = ! $on['quizzes'] ? collect() : $subject->quizzes()->visible()->withCount('questions')->orderBy('title')->get()->map(fn (Quiz $q) => [
            'id' => $q->id,
            'title' => $q->title,
            'is_premium' => $q->is_premium,
            'question_count' => $q->questions_count,
            'time_limit_minutes' => $q->time_limit_minutes,
        ]);

        return $this->etagged($request, [
            'id' => $subject->id,
            'name' => $subject->name,
            'icon' => $subject->icon,
            'exams' => $exams,
            'textbooks' => $books,
            'quizzes' => $quizzes,
        ]);
    }

    /**
     * JSON with an ETag. The app sends back the ETag it has; when nothing changed the answer
     * is an empty 304, so a background check costs almost no mobile data.
     */
    private function etagged(Request $request, array $data): Response
    {
        $response = response()->json($data);
        $response->setEtag(sha1($response->getContent()));
        $response->headers->set('Cache-Control', 'no-cache, private');
        // Apache's mod_deflate (public/.htaccess) renames "abc" to "abc-gzip" when it compresses.
        // Read both names as the same, or a phone would never get its 304.
        if ($sent = $request->headers->get('If-None-Match')) {
            $request->headers->set('If-None-Match', str_replace('-gzip"', '"', $sent));
        }
        $response->isNotModified($request);

        return $response;
    }
}
