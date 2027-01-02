<?php

namespace App\Services\Progress;

use App\Models\Grade;
use App\Models\Quiz;
use App\Models\QuizAttempt;
use App\Models\Subject;
use App\Models\User;
use App\Support\Access;
use App\Support\Features;
use Carbon\CarbonImmutable;
use Carbon\CarbonInterface;
use Illuminate\Support\Facades\DB;

/**
 * Scores over time, weak topics, weekly streaks and the study plan.
 * Weeks run Saturday to Friday, Somalia time. A week counts when at least one quiz was finished.
 */
class ProgressService
{
    /** The three badges of app versions from before the 100 badges (see Badges). */
    public const BADGES = [4, 8, 12];

    /** A topic is weak below this percent... */
    public const WEAK_BELOW = 50;

    /** ...once at least this many of its questions were answered. */
    public const WEAK_MIN_ANSWERED = 5;

    /** Daily goal choices (questions a day). */
    public const GOALS = [10, 20, 30, 40, 50];

    public static function tz(): string
    {
        return config('dugsi.timezone', 'Africa/Mogadishu');
    }

    public function now(): CarbonImmutable
    {
        return CarbonImmutable::now(self::tz());
    }

    /**
     * What "reminded_on" must be so a reminder at [time] (HH:MM) never fires late:
     * today if the time has already passed, else null (it can still fire today).
     */
    public static function remindedOnFor(string $time): ?string
    {
        $now = CarbonImmutable::now(self::tz());

        return $time > $now->format('H:i') ? null : $now->toDateString();
    }

    public static function weekStart(CarbonInterface $t): CarbonImmutable
    {
        return CarbonImmutable::instance($t)->setTimezone(self::tz())->startOfWeek(CarbonInterface::SATURDAY);
    }

    /** The grade the student picked, or the one the app shows when they have not picked or cannot see it. */
    public function gradeOf(User $user): ?Grade
    {
        return $user->grade?->isShown() ? $user->grade : Grade::default();
    }

    /** The grade on the phone's screen. It can be newer than the account's, so the app sends it. */
    public function gradeFor(User $user, ?int $gradeId): ?Grade
    {
        return ($gradeId ? Grade::where('is_active', true)->find($gradeId) : null) ?? $this->gradeOf($user);
    }

    /** @return list<int> */
    private function subjectIds(?Grade $grade): array
    {
        return $grade ? $grade->subjects()->pluck('id')->all() : [];
    }

    /** Keeps the rows of subjects() that belong to the grade. */
    private function only(array $subjects, array $inGrade): array
    {
        return array_values(array_filter($subjects, fn ($s) => in_array($s['id'], $inGrade, true)));
    }

    // ---------------------------------------------------------------- streaks

    /** @return array{current:int,best:int,active_this_week:bool,recent_weeks:list<bool>,badges:list<array{weeks:int,earned:bool}>} */
    public function streak(User $user): array
    {
        $weeks = $this->activeWeeks($user);
        $thisWeek = self::weekStart($this->now());
        $active = isset($weeks[$thisWeek->toDateString()]);

        // This week still counts as "in progress": the streak only breaks once a whole week passes with no quiz.
        $current = 0;
        $w = $active ? $thisWeek : $thisWeek->subWeek();
        while (isset($weeks[$w->toDateString()])) {
            $current++;
            $w = $w->subWeek();
        }

        $best = 0;
        $run = 0;
        $prev = null;
        foreach (array_keys($weeks) as $key) { // sorted ascending
            $week = CarbonImmutable::parse($key, self::tz());
            $run = ($prev !== null && $prev->addWeek()->equalTo($week)) ? $run + 1 : 1;
            $best = max($best, $run);
            $prev = $week;
        }

        return [
            'current' => $current,
            'best' => $best,
            'active_this_week' => $active,
            // The last 12 weeks, oldest first, the current week last.
            'recent_weeks' => array_map(fn (int $i) => isset($weeks[$thisWeek->subWeeks($i)->toDateString()]), range(11, 0)),
            'badges' => array_map(fn (int $n) => ['weeks' => $n, 'earned' => $best >= $n], self::BADGES),
        ];
    }

    /** @return array<string,true> week-start dates (Y-m-d) with at least one quiz, ascending. */
    private function activeWeeks(User $user): array
    {
        $weeks = [];
        $user->quizAttempts()->orderBy('completed_at')->pluck('completed_at')
            ->each(function ($at) use (&$weeks) {
                $weeks[self::weekStart(CarbonImmutable::parse($at))->toDateString()] = true;
            });

        return $weeks;
    }

    // --------------------------------------------------------------- progress

    /** Scores of one grade only. The streak counts every quiz: a new school year does not break it. */
    public function summary(User $user, ?Grade $grade = null): array
    {
        $grade ??= $this->gradeOf($user);
        $inGrade = $this->subjectIds($grade);
        $attempts = fn () => $user->quizAttempts()->wholeExams()->when($grade, fn ($q) => $q->whereIn('subject_id', $inGrade));
        $totals = $attempts()->selectRaw('count(*) as n, coalesce(sum(correct),0) as c, coalesce(sum(total),0) as t')->first();

        $history = $attempts()->latest('completed_at')->latest('id')->limit(30)->get()->reverse()->values()
            ->map(fn (QuizAttempt $a) => [
                'id' => $a->id,
                'quiz_id' => $a->quiz_id,
                'subject_id' => $a->subject_id,
                'quiz_title' => $a->quiz_title,
                'correct' => $a->correct,
                'total' => $a->total,
                'percent' => $a->percent(),
                'completed_at' => $a->completed_at->utc()->format('Y-m-d\TH:i:s\Z'),
            ]);

        return [
            'quizzes_done' => (int) $totals->n,
            'average_percent' => $totals->t > 0 ? (int) round($totals->c * 100 / $totals->t) : null,
            'streak' => $this->streak($user),
            'history' => $history,
            'subjects' => $this->only($this->subjects($user), $inGrade),
            'exam' => $this->exam($grade),
        ];
    }

    /** Average and topics per subject the student has tried, weakest first. */
    public function subjects(User $user): array
    {
        $bySubject = QuizAttempt::where('user_id', $user->id)->whereNotNull('subject_id')
            ->groupBy('subject_id')
            ->selectRaw("subject_id, sum(case when mode in ('topic', 'mistakes', 'saved') then 0 else 1 end) as n, sum(correct) as c, sum(total) as t")
            ->get()->keyBy('subject_id');
        if ($bySubject->isEmpty()) {
            return [];
        }

        $topics = DB::table('quiz_attempt_answers as a')
            ->join('quiz_attempts as q', 'q.id', '=', 'a.quiz_attempt_id')
            ->where('q.user_id', $user->id)->whereNotNull('q.subject_id')
            ->groupBy('q.subject_id', 'a.topic')
            ->selectRaw('q.subject_id as subject_id, a.topic as topic, count(*) as answered, sum(case when a.is_correct then 1 else 0 end) as correct')
            ->get()->groupBy('subject_id');

        $names = Subject::whereIn('id', $bySubject->keys())->pluck('name', 'id');

        return $bySubject->map(function ($row, $subjectId) use ($topics, $names) {
            $list = collect($topics->get($subjectId, []))->map(function ($t) {
                $answered = (int) $t->answered;
                $percent = (int) round(((int) $t->correct) * 100 / max(1, $answered));

                return [
                    'topic' => $t->topic,
                    'answered' => $answered,
                    'percent' => $percent,
                    'weak' => $answered >= self::WEAK_MIN_ANSWERED && $percent < self::WEAK_BELOW,
                ];
            })->sortBy([['weak', 'desc'], ['percent', 'asc'], ['topic', 'asc']])->values();

            return [
                'id' => (int) $subjectId,
                'name' => $names[$subjectId] ?? '',
                'quizzes_done' => (int) $row->n,
                'average_percent' => (int) round(((int) $row->c) * 100 / max(1, (int) $row->t)),
                'weak_count' => $list->where('weak', true)->count(),
                'topics' => $list->all(),
            ];
        })->sortBy([['average_percent', 'asc'], ['name', 'asc']])->values()->all();
    }

    // ------------------------------------------------------------ study plan

    /**
     * National exam date of a grade, set by the admin. Free for everyone. Empty once the day has passed:
     * "0 days left" would tell students every day that the exam starts today.
     *
     * @return array{date:?string,days_left:?int}
     */
    public function exam(?Grade $grade): array
    {
        $date = $grade?->exam_date?->toDateString();
        if (! $date) {
            return ['date' => null, 'days_left' => null];
        }
        $exam = CarbonImmutable::parse($date, self::tz())->startOfDay();
        $days = (int) $this->now()->startOfDay()->diffInDays($exam, false);
        if ($days < 0) {
            return ['date' => null, 'days_left' => null];
        }

        return ['date' => $exam->toDateString(), 'days_left' => $days];
    }

    /** The app suggests a daily goal from the days left: closer exam, more questions. */
    public static function suggestedGoal(?int $daysLeft): int
    {
        return match (true) {
            $daysLeft === null => 20,
            $daysLeft <= 30 => 40,
            $daysLeft <= 60 => 30,
            $daysLeft <= 120 => 20,
            default => 10,
        };
    }

    public function plan(User $user, ?Grade $grade = null): array
    {
        $grade ??= $this->gradeOf($user);
        $inGrade = $this->subjectIds($grade);
        $exam = $this->exam($grade);
        $suggested = self::suggestedGoal($exam['days_left']);
        $goal = $user->daily_goal ?? $suggested;
        $now = $this->now();
        $weekStart = self::weekStart($now);

        // Questions answered each day this week (Saturday first).
        $perDay = array_fill(0, 7, 0);
        $user->quizAttempts()->when($grade, fn ($q) => $q->whereIn('subject_id', $inGrade))->where('completed_at', '>=', $weekStart->utc())
            ->get(['completed_at', 'total'])
            ->each(function (QuizAttempt $a) use (&$perDay, $weekStart) {
                $i = (int) $weekStart->diffInDays($a->completed_at->setTimezone(self::tz())->startOfDay());
                if ($i >= 0 && $i < 7) {
                    $perDay[$i] += $a->total;
                }
            });
        $todayIndex = (int) $weekStart->diffInDays($now->startOfDay());

        // A student who moved up a grade practises the new one, not last year's weak topics.
        $subjects = $this->only($this->subjects($user), $inGrade);
        $focus = collect($subjects)->flatMap(fn ($s) => collect($s['topics'])->where('weak', true)
            ->map(fn ($t) => $t + ['subject_id' => $s['id'], 'subject_name' => $s['name']]))
            ->sortBy('percent')->take(3)->values()->all();

        return [
            'exam' => $exam,
            'goal' => $goal,
            'goal_is_custom' => $user->daily_goal !== null,
            'suggested_goal' => $suggested,
            'goal_options' => self::GOALS,
            'answered_today' => $perDay[$todayIndex] ?? 0,
            'week' => array_map(fn (int $i) => [
                'date' => $weekStart->addDays($i)->toDateString(),
                'answered' => $perDay[$i],
                'goal_met' => $perDay[$i] >= $goal,
            ], range(0, 6)),
            'focus' => $focus,
            'next_quiz' => null, // app versions from before exam quizzes would show its formulas as raw text
            'next_exam' => $this->nextExam($user, $inGrade, $focus[0]['subject_id'] ?? ($subjects[0]['id'] ?? null)),
        ];
    }

    /**
     * An exam to practise today: one not tried yet, else the one with the lowest score. Prefers [subjectId].
     *
     * @param  list<int>  $inGrade  the subjects of the student's grade
     */
    private function nextExam(User $user, array $inGrade, ?int $subjectId): ?array
    {
        if (! app(Features::class)->on('quizzes')) {
            return null; // switched off by the admin: its button would only open "turned off for now"
        }
        $quizzes = Quiz::visible()->with('subject:id,name')->whereIn('subject_id', $inGrade)
            ->when($subjectId, fn ($q) => $q->orderByRaw('case when subject_id = ? then 0 else 1 end', [$subjectId]))
            ->orderBy('id')->limit(200)->get(['id', 'exam_id', 'subject_id', 'title', 'is_premium'])
            // Free study plan: not an exam the student has to buy first.
            ->filter(fn (Quiz $q) => app(Access::class)->allows($user, 'quizzes', $q->is_premium))->values();
        if ($quizzes->isEmpty()) {
            return null;
        }
        $scores = $user->quizAttempts()->whereIn('quiz_id', $quizzes->pluck('id'))
            ->groupBy('quiz_id')->selectRaw('quiz_id, max(correct * 100 / total) as best')
            ->where('total', '>', 0)->pluck('best', 'quiz_id');

        $pick = $quizzes->first(fn (Quiz $q) => ! $scores->has($q->id) && (! $subjectId || $q->subject_id === $subjectId))
            ?? $quizzes->first(fn (Quiz $q) => ! $scores->has($q->id))
            ?? $quizzes->sortBy(fn (Quiz $q) => (float) $scores[$q->id])->first();

        return [
            'exam_id' => $pick->exam_id,
            'quiz_id' => $pick->id,
            'title' => $pick->title,
            'subject_id' => $pick->subject_id,
            'subject_name' => $pick->subject?->name,
        ];
    }
}
