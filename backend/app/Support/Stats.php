<?php

namespace App\Support;

use App\Models\Exam;
use App\Models\Payment;
use App\Models\QuestionReport;
use App\Models\Quiz;
use App\Models\QuizAttempt;
use App\Models\Textbook;
use App\Models\User;
use App\Services\Progress\ProgressService;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\Cache;

/** Numbers for the admin dashboard. Weeks start on Saturday and months follow Mogadishu time. */
class Stats
{
    /** The dashboard asks for this from two widgets each minute: keep it for 30 seconds. */
    public function cachedSummary(): array
    {
        return Cache::remember('admin:stats-summary', 30, fn () => $this->summary());
    }

    public function summary(): array
    {
        $now = CarbonImmutable::now(ProgressService::tz());
        $students = User::where('is_admin', false);
        $weekStart = ProgressService::weekStart($now);
        $monthStart = $now->startOfMonth();
        $recent = QuizAttempt::where('completed_at', '>=', $now->subDays(30)->utc());
        $correct = (int) (clone $recent)->sum('correct');
        $total = (int) (clone $recent)->sum('total');
        $approved = Payment::where('status', Payment::APPROVED)->where('paid_at', '>=', $monthStart->utc());

        return [
            'students' => (clone $students)->count(),
            'new_this_week' => (clone $students)->where('created_at', '>=', $weekStart->utc())->count(),
            'active_7d' => (clone $students)->where('last_seen_at', '>=', now()->subDays(7))->count(),
            'premium' => (clone $students)->where('premium_until', '>', now())->count(),
            'revenue_month' => (float) (clone $approved)->sum('amount'),
            'payments_month' => (clone $approved)->count(),
            'quizzes_done' => QuizAttempt::count(),
            'quizzes_this_week' => QuizAttempt::where('completed_at', '>=', $weekStart->utc())->count(),
            'avg_score_30d' => $total > 0 ? (int) round($correct * 100 / $total) : null,
            // A streak is alive while there was a quiz this week or last week.
            'streak_students' => QuizAttempt::where('completed_at', '>=', $weekStart->subWeek()->utc())
                ->distinct()->count('user_id'),
            'exams' => Exam::count(),
            'textbooks' => Textbook::count(),
            'quizzes' => Quiz::visible()->count(),
            'open_reports' => QuestionReport::open()->count(),
        ];
    }

    /** @return list<int> quizzes finished on each of the last $days days, oldest first. */
    public function quizzesPerDay(int $days = 14): array
    {
        $tz = ProgressService::tz();
        $today = CarbonImmutable::now($tz)->startOfDay();
        $from = $today->subDays($days - 1);
        $counts = array_fill(0, $days, 0);
        QuizAttempt::where('completed_at', '>=', $from->utc())->pluck('completed_at')
            ->each(function ($at) use (&$counts, $from, $tz, $days) {
                $i = (int) $from->diffInDays(CarbonImmutable::parse($at)->setTimezone($tz)->startOfDay());
                if ($i >= 0 && $i < $days) {
                    $counts[$i]++;
                }
            });

        return $counts;
    }

    /** @return list<array{title:string,type:string,downloads:int}> */
    public function topDownloads(int $limit = 10): array
    {
        $exams = Exam::with('subject.grade')->where('download_count', '>', 0)->orderByDesc('download_count')->limit($limit)->get()
            ->map(fn (Exam $e) => ['title' => $e->title().' · '.$e->subject->grade->name, 'type' => 'Exam', 'downloads' => $e->download_count]);
        $solutions = Exam::with('subject.grade')->withSolution()->where('solution_download_count', '>', 0)->orderByDesc('solution_download_count')->limit($limit)->get()
            ->map(fn (Exam $e) => ['title' => $e->solutionTitle().' · '.$e->subject->grade->name, 'type' => 'Solutions', 'downloads' => $e->solution_download_count]);
        $books = Textbook::with('subject.grade')->where('download_count', '>', 0)->orderByDesc('download_count')->limit($limit)->get()
            ->map(fn (Textbook $b) => ['title' => $b->title.' · '.$b->subject->grade->name, 'type' => 'Textbook', 'downloads' => $b->download_count]);

        return $exams->concat($solutions)->concat($books)->sortByDesc('downloads')->take($limit)->values()->all();
    }
}
