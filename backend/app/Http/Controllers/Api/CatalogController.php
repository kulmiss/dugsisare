<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Concerns\AnswersWithEtag;
use App\Http\Controllers\Controller;
use App\Models\Exam;
use App\Models\Grade;
use App\Models\QuizQuestion;
use App\Models\Subject;
use App\Models\Textbook;
use App\Services\Invites\Invites;
use App\Services\Progress\ProgressService;
use App\Support\Access;
use App\Support\Features;
use App\Support\Settings;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** Public lists. The app caches them so it works offline. */
class CatalogController extends Controller
{
    use AnswersWithEtag;

    public function config(Request $request, Settings $s, Invites $invites, ProgressService $progress, Features $features, Access $access): Response
    {
        return $this->etagged($request, [
            'maintenance' => $s->maintenance(),
            'announcement' => $s->announcement(),
            'min_app_version' => $s->minAppVersion(),
            'prices' => ['monthly' => $s->priceMonthly(), 'season' => $s->priceSeason(), 'yearly' => $s->priceYearly(), 'currency' => 'USD'],
            'exam' => $features->on('exam_countdown') ? $progress->exam(Grade::default()) : ['date' => null, 'days_left' => null],
            'features' => $features->all(),
            // free, premium, or choose: then each exam and book in the lists says it for itself.
            'access' => $access->all(),
            'free_questions' => $s->freeQuestions(),
            // Null while it is off. App versions from before invites do not read it.
            'invite' => $invites->on() ? $invites->terms() : null,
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
                ->withCount(['exams' => fn ($q) => $q->withPaper(), 'textbooks', 'quizzes' => fn ($q) => $q->visible(),
                    // Every exam with something to open: its paper, its quiz or both.
                    'exams as all_exams_count' => fn ($q) => $q->where(fn ($w) => $w->whereRaw('1 = 0')
                        ->when($on['exams'], fn ($x) => $x->orWhereNotNull('file_path'))
                        ->when($on['quizzes'], fn ($x) => $x->orWhereHas('quiz', fn ($z) => $z->visible())))])
                ->orderBy('sort_order')->orderBy('name')->get()
                ->map(fn (Subject $s) => [
                    'id' => $s->id,
                    'name' => $s->name,
                    'icon' => $s->icon,
                    'exam_count' => $on['exams'] ? $s->exams_count : 0,
                    'all_exam_count' => $s->all_exams_count,
                    'book_count' => $on['textbooks'] ? $s->textbooks_count : 0,
                    'quiz_count' => $on['quizzes'] ? $s->quizzes_count : 0,
                ])->values(),
        ]);

        return $this->etagged($request, ['grades' => $grades]);
    }

    public function subject(Request $request, Subject $subject, Features $features, Access $access): Response
    {
        $on = $features->all();
        $all = $subject->exams()->with(['quiz' => fn ($q) => $q->visible()->withCount('questions')->withSum('questions', 'image_size')])
            ->orderByDesc('year')->orderBy('id')->get()->each->setRelation('subject', $subject);
        $paper = fn (Exam $e) => $on['exams'] && $e->file_path !== null;
        $exam = fn (Exam $e) => [
            'id' => $e->id,
            'title' => $e->title(),
            'year' => $e->year,
            'paper' => 1, // gone, but app versions from before that print this number
            'is_premium' => $access->isPremium('exams', $e->is_premium),
            'is_new' => $e->isNew(),
            'size' => $e->file_size,
            'sha256' => $e->file_sha256,
            'updated_at' => $e->updated_at?->toIso8601String(),
            // Its own key, not a new list: app versions from before solutions skip it.
            'solution' => $on['solutions'] && ($on['exams'] || $e->quiz) && $e->hasSolution() ? [
                'title' => $e->solutionTitle(),
                'is_premium' => $access->isPremium('solutions', $e->solution_is_premium),
                'is_new' => $e->isSolutionNew(),
                'size' => $e->solution_size,
                'sha256' => $e->solution_sha256,
            ] : null,
            'quiz' => $on['quizzes'] && $e->quiz ? [
                'id' => $e->quiz->id,
                'is_premium' => $access->isPremium('quizzes', $e->quiz->is_premium),
                'question_count' => $e->quiz->questions_count,
                'time_limit_minutes' => $e->quiz->time_limit_minutes,
                // About 1 KB of text for each question, and its pictures.
                'size' => $e->quiz->questions_count * 1024 + (int) $e->quiz->questions_sum_image_size,
            ] : null,
        ];
        $exams = $all->filter($paper)->map($exam)->values();
        // Kept apart from "exams": app versions from before quizzes would show a paper that cannot be opened.
        $quizOnly = ! $on['quizzes'] ? collect() : $all->reject($paper)->filter(fn (Exam $e) => $e->quiz !== null)->map($exam)->values();
        $books = ! $on['textbooks'] ? collect() : $subject->textbooks()->orderBy('sort_order')->orderBy('title')->get()->map(fn (Textbook $b) => [
            'id' => $b->id,
            'title' => $b->title,
            'is_premium' => $access->isPremium('textbooks', $b->is_premium),
            'is_new' => $b->isNew(),
            'size' => $b->file_size,
            'sha256' => $b->file_sha256,
            'updated_at' => $b->updated_at?->toIso8601String(),
        ]);

        return $this->etagged($request, [
            'id' => $subject->id,
            'name' => $subject->name,
            'icon' => $subject->icon,
            'exams' => $exams,
            'textbooks' => $books,
            'quizzes' => [], // the quizzes that were not exams: gone, but app versions from before that read this list
            'quiz_only_exams' => $quizOnly,
            'topics' => $on['quizzes'] && $on['topics'] ? $this->topics($subject) : [],
        ]);
    }

    /** @return list<array{name:string,question_count:int}> the topics of all exam questions of the subject, most questions first */
    private function topics(Subject $subject): array
    {
        return QuizQuestion::whereIn('quiz_id', $subject->quizzes()->visible()->select('id'))
            ->whereNotNull('topic')->where('topic', '!=', '')
            ->groupBy('topic')->selectRaw('topic, count(*) as n')->orderByDesc('n')->orderBy('topic')->get()
            ->map(fn ($t) => ['name' => $t->topic, 'question_count' => (int) $t->n])->all();
    }
}
