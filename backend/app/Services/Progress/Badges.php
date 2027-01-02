<?php

namespace App\Services\Progress;

use App\Models\Invite;
use App\Models\Payment;
use App\Models\QuizAttempt;
use App\Models\SentNotification;
use App\Models\Subject;
use App\Models\User;
use Carbon\CarbonImmutable;
use Illuminate\Support\Arr;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

/**
 * The 100 badges: 10 groups of 9 for studying, and 10 for Premium students.
 * Everything is counted from the quizzes the server marked and the payments it has, never from the phone.
 * Every grade counts together, so a new school year starts nothing again.
 * The app has the names and the words, by key, so they can be translated.
 */
class Badges
{
    /**
     * group => [key => [what is counted, how many are needed]], in the order students see them.
     * A key is saved with the student: never change or reuse one.
     */
    public const GROUPS = [
        'streak' => [
            'streak_2' => ['streak_weeks', 2],
            'streak_4' => ['streak_weeks', 4],
            'streak_8' => ['streak_weeks', 8],
            'streak_12' => ['streak_weeks', 12],
            'streak_16' => ['streak_weeks', 16],
            'streak_20' => ['streak_weeks', 20],
            'streak_26' => ['streak_weeks', 26],
            'streak_39' => ['streak_weeks', 39],
            'streak_52' => ['streak_weeks', 52],
        ],
        'days' => [
            'days_3' => ['study_days', 3],
            'days_7' => ['study_days', 7],
            'days_14' => ['study_days', 14],
            'days_30' => ['study_days', 30],
            'days_50' => ['study_days', 50],
            'days_75' => ['study_days', 75],
            'days_100' => ['study_days', 100],
            'days_150' => ['study_days', 150],
            'days_200' => ['study_days', 200],
        ],
        'questions' => [
            'questions_50' => ['questions', 50],
            'questions_100' => ['questions', 100],
            'questions_250' => ['questions', 250],
            'questions_500' => ['questions', 500],
            'questions_1000' => ['questions', 1000],
            'questions_2000' => ['questions', 2000],
            'questions_3000' => ['questions', 3000],
            'questions_5000' => ['questions', 5000],
            'questions_10000' => ['questions', 10000],
        ],
        'correct' => [
            'correct_25' => ['correct', 25],
            'correct_100' => ['correct', 100],
            'correct_250' => ['correct', 250],
            'correct_500' => ['correct', 500],
            'correct_1000' => ['correct', 1000],
            'correct_2500' => ['correct', 2500],
            'correct_4000' => ['correct', 4000],
            'correct_6000' => ['correct', 6000],
            'correct_8000' => ['correct', 8000],
        ],
        'exams' => [
            'exams_1' => ['exams', 1],
            'exams_3' => ['exams', 3],
            'exams_5' => ['exams', 5],
            'exams_10' => ['exams', 10],
            'exams_20' => ['exams', 20],
            'exams_30' => ['exams', 30],
            'exams_40' => ['exams', 40],
            'exams_50' => ['exams', 50],
            'exams_75' => ['exams', 75],
        ],
        'score' => [
            'score_50' => ['best_score', 50],
            'score_60' => ['best_score', 60],
            'score_70' => ['best_score', 70],
            'score_80' => ['best_score', 80],
            'score_85' => ['best_score', 85],
            'score_90' => ['best_score', 90],
            'score_95' => ['best_score', 95],
            'score_100' => ['best_score', 100],
            'perfect_3' => ['perfect_exams', 3],
        ],
        'exam_mode' => [
            'timed_1' => ['exam_mode', 1],
            'timed_5' => ['exam_mode', 5],
            'timed_10' => ['exam_mode', 10],
            'timed_20' => ['exam_mode', 20],
            'pass_1' => ['exam_mode_50', 1],
            'pass_5' => ['exam_mode_50', 5],
            'pass_10' => ['exam_mode_50', 10],
            'top_3' => ['exam_mode_80', 3],
            'top_10' => ['exam_mode_80', 10],
        ],
        'subjects' => [
            'subjects_2' => ['subjects', 2],
            'subjects_4' => ['subjects', 4],
            'subjects_8' => ['subjects', 8],
            'good_subjects_2' => ['subjects_70', 2],
            'good_subjects_4' => ['subjects_70', 4],
            'good_subjects_6' => ['subjects_70', 6],
            'one_subject_100' => ['one_subject', 100],
            'one_subject_500' => ['one_subject', 500],
            'one_subject_1000' => ['one_subject', 1000],
        ],
        'practice' => [
            'topics_1' => ['topic_sets', 1],
            'topics_10' => ['topic_sets', 10],
            'topics_50' => ['topic_sets', 50],
            'strong_topics_1' => ['strong_topics', 1],
            'strong_topics_5' => ['strong_topics', 5],
            'mistakes_1' => ['mistake_sets', 1],
            'mistakes_10' => ['mistake_sets', 10],
            'mistakes_25' => ['mistake_sets', 25],
            'mistakes_50' => ['mistake_sets', 50],
        ],
        'special' => [
            'early' => ['early', 1],
            'evening' => ['evening', 1],
            'friday' => ['friday', 1],
            'day_50' => ['day_questions', 50],
            'day_100' => ['day_questions', 100],
            'full_week' => ['week_days', 7],
            'better_10' => ['better_by', 10],
            'better_25' => ['better_by', 25],
            'welcome_back' => ['came_back', 1],
        ],
        'premium' => [
            'premium_start' => ['premium', 1],
            'premium_3' => ['premium_months', 3],
            'premium_6' => ['premium_months', 6],
            'premium_12' => ['premium_months', 12],
            'premium_again' => ['premium_payments', 2],
            'premium_quizzes_10' => ['premium_quizzes', 10],
            'premium_quizzes_50' => ['premium_quizzes', 50],
            'premium_days_20' => ['premium_days', 20],
            'premium_questions_500' => ['premium_questions', 500],
            'premium_exams_5' => ['premium_exams_80', 5],
        ],
    ];

    /** The names for notifications, the same as in the app (app_en.arb, badgeName). A test compares them. */
    public const NAMES = [
        'streak_2' => 'First Flame',
        'streak_4' => 'Steady Month',
        'streak_8' => 'Strong Habit',
        'streak_12' => 'Full Term',
        'streak_16' => 'On Fire',
        'streak_20' => 'No Breaks',
        'streak_26' => 'Half Year',
        'streak_39' => 'School Year',
        'streak_52' => 'Whole Year',
        'days_3' => 'Good Start',
        'days_7' => 'One Week In',
        'days_14' => 'Two Weeks In',
        'days_30' => 'Thirty Days',
        'days_50' => 'Fifty Days',
        'days_75' => 'Serious Student',
        'days_100' => 'Hundred Days',
        'days_150' => 'Never Tired',
        'days_200' => 'Study Legend',
        'questions_50' => 'First Fifty',
        'questions_100' => 'First Hundred',
        'questions_250' => 'Curious',
        'questions_500' => 'Busy Mind',
        'questions_1000' => 'Thousand Club',
        'questions_2000' => 'Hard Worker',
        'questions_3000' => 'Question Hunter',
        'questions_5000' => 'Unstoppable',
        'questions_10000' => 'Ten Thousand',
        'correct_25' => 'Getting It',
        'correct_100' => 'Right Track',
        'correct_250' => 'Sharp',
        'correct_500' => 'Bright Mind',
        'correct_1000' => 'Know It',
        'correct_2500' => 'Expert',
        'correct_4000' => 'Scholar',
        'correct_6000' => 'Master Mind',
        'correct_8000' => 'Genius',
        'exams_1' => 'First Exam',
        'exams_3' => 'Three Done',
        'exams_5' => 'High Five',
        'exams_10' => 'Top Ten',
        'exams_20' => 'Twenty Strong',
        'exams_30' => 'Exam Runner',
        'exams_40' => 'Exam Pro',
        'exams_50' => 'Fifty Exams',
        'exams_75' => 'Exam Champion',
        'score_50' => 'Halfway There',
        'score_60' => 'Moving Up',
        'score_70' => 'Good Work',
        'score_80' => 'Great Score',
        'score_85' => 'Excellent',
        'score_90' => 'Ninety Club',
        'score_95' => 'Almost Perfect',
        'score_100' => 'Perfect',
        'perfect_3' => 'Perfect Three',
        'timed_1' => 'Real Test',
        'timed_5' => 'Exam Ready',
        'timed_10' => 'Tested',
        'timed_20' => 'Nothing to Fear',
        'pass_1' => 'First Pass',
        'pass_5' => 'Five Passes',
        'pass_10' => 'Ten Passes',
        'top_3' => 'Top Marks',
        'top_10' => 'Top of the Class',
        'subjects_2' => 'Two Subjects',
        'subjects_4' => 'Four Subjects',
        'subjects_8' => 'All-Rounder',
        'good_subjects_2' => 'Good at Two',
        'good_subjects_4' => 'Good at Four',
        'good_subjects_6' => 'Good at Six',
        'one_subject_100' => 'Favourite Subject',
        'one_subject_500' => 'Subject Expert',
        'one_subject_1000' => 'Subject Master',
        'topics_1' => 'Topic Starter',
        'topics_10' => 'Topic Explorer',
        'topics_50' => 'Topic Hero',
        'strong_topics_1' => 'Strong Topic',
        'strong_topics_5' => 'Five Strong Topics',
        'mistakes_1' => 'Try Again',
        'mistakes_10' => 'Mistake Fixer',
        'mistakes_25' => 'Learning Fast',
        'mistakes_50' => 'No Fear of Mistakes',
        'early' => 'Early Bird',
        'evening' => 'Evening Study',
        'friday' => 'Friday Study',
        'day_50' => 'Big Day',
        'day_100' => 'Huge Day',
        'full_week' => 'Seven for Seven',
        'better_10' => 'Better Than Before',
        'better_25' => 'Big Jump',
        'welcome_back' => 'Welcome Back',
        'premium_start' => 'Premium Student',
        'premium_3' => 'Premium Season',
        'premium_6' => 'Premium Half Year',
        'premium_12' => 'Premium Year',
        'premium_again' => 'Still Here',
        'premium_quizzes_10' => 'Premium Start',
        'premium_quizzes_50' => 'Premium Power',
        'premium_days_20' => 'Premium Habit',
        'premium_questions_500' => 'Premium Brain',
        'premium_exams_5' => 'Premium Star',
    ];

    /** "Best score" badges need an exam with at least this many questions. */
    public const SCORE_MIN_QUESTIONS = 20;

    /** A topic is strong from this percent, once this many of its questions were answered in topic practice. */
    public const STRONG_PERCENT = 80;

    public const STRONG_MIN_ANSWERED = 20;

    /** "Welcome Back": this many days without a quiz. */
    public const AWAY_DAYS = 14;

    public function __construct(private ProgressService $progress) {}

    /** @return array<string,array{string,int}> every badge by its key */
    public static function all(): array
    {
        return array_merge(...array_values(self::GROUPS));
    }

    /**
     * Gives the student every badge that is earned and not there yet.
     *
     * @return array<string,int> what was counted
     */
    public function award(User $user, ?QuizAttempt $attempt = null): array
    {
        $counts = $this->counts($user);
        $reached = array_keys(array_filter(self::all(), fn ($b) => $counts[$b[0]] >= $b[1]));
        $missing = fn () => array_values(array_diff($reached, DB::table('user_badges')->where('user_id', $user->id)->pluck('badge')->all()));
        if ($missing()) {
            DB::transaction(function () use ($user, $attempt, $missing) {
                // Two requests at once: the second waits here and then finds nothing missing.
                User::whereKey($user->id)->lockForUpdate()->first(['id']);
                if ($new = $missing()) {
                    DB::table('user_badges')->insert(array_map(fn ($key) => [
                        'user_id' => $user->id, 'badge' => $key, 'quiz_attempt_id' => $attempt?->id, 'earned_at' => now(),
                    ], $new));
                    $this->notify($user, $new);
                }
            });
        }
        if ($user->badges_counted_at === null) {
            // Not save(): the student may have been changed by another request in the meantime.
            User::whereKey($user->id)->toBase()->update(['badges_counted_at' => now()]);
            $user->setRawAttributes(['badges_counted_at' => now()->toDateTimeString()] + $user->getAttributes());
        }

        return $counts;
    }

    /**
     * For the list behind the bell in the app, not to the phone. One for all badges earned at the same
     * time: a first exam can earn many, and so can the quizzes from before the badges.
     *
     * @param  non-empty-list<string>  $keys
     */
    private function notify(User $user, array $keys): void
    {
        $names = array_map(fn ($k) => self::NAMES[$k], $keys);
        $more = count($names) - 3;
        $has = DB::table('user_badges')->where('user_id', $user->id)->count();
        SentNotification::create([
            'user_id' => $user->id,
            'type' => 'badge',
            'title' => count($names) === 1 ? "New badge: {$names[0]}" : 'You earned '.count($names).' new badges',
            'body' => count($names) === 1 ? "You have {$has} of ".count(self::all()).' badges now.'
                : ($more > 0 ? implode(', ', array_slice($names, 0, 3))." and {$more} more" : Arr::join($names, ', ', ' and ')).'.',
            'data' => ['type' => 'badge'],
        ]);
    }

    /** Before a quiz is saved: badges for older quizzes are given first, so they do not all show as new after this one. */
    public function catchUp(User $user): void
    {
        if ($user->badges_counted_at === null) {
            $this->award($user);
        }
    }

    /** @return list<string> the badges this quiz earned, in the order of the list */
    public function earnedBy(QuizAttempt $attempt): array
    {
        $keys = DB::table('user_badges')->where('user_id', $attempt->user_id)->where('quiz_attempt_id', $attempt->id)->pluck('badge')->all();

        return array_values(array_intersect(array_keys(self::all()), $keys));
    }

    /** For the Profile page: how many, and the newest ones. */
    public function summary(User $user): array
    {
        $this->award($user);
        $order = array_flip(array_keys(self::all()));
        $earned = $this->earned($user);

        return [
            'earned' => $earned->count(),
            'total' => count($order),
            'latest' => $earned->sort(fn ($a, $b) => [$b->earned_at, $order[$b->badge]] <=> [$a->earned_at, $order[$a->badge]])
                ->take(4)->pluck('badge')->values()->all(),
        ];
    }

    /** Every badge with how far the student is. */
    public function list(User $user): array
    {
        $counts = $this->award($user);
        $earned = $this->earned($user);
        $badges = [];
        foreach (self::GROUPS as $group => $list) {
            foreach ($list as $key => [$what, $needed]) {
                $at = $earned->get($key)?->earned_at;
                $badges[] = [
                    'key' => $key,
                    'group' => $group,
                    'counts' => $what,
                    'target' => $needed,
                    'progress' => $at ? $needed : min($needed, $counts[$what]),
                    'earned_at' => $at ? CarbonImmutable::parse($at)->format('Y-m-d\TH:i:s\Z') : null,
                ];
            }
        }

        return ['earned' => $earned->count(), 'total' => count($badges), 'badges' => $badges];
    }

    private function earned(User $user): Collection
    {
        return DB::table('user_badges')->where('user_id', $user->id)->whereIn('badge', array_keys(self::all()))
            ->get(['badge', 'earned_at'])->keyBy('badge');
    }

    // --------------------------------------------------------------- counting

    /** @return array<string,int> */
    public function counts(User $user): array
    {
        $attempts = QuizAttempt::where('user_id', $user->id)->orderBy('completed_at')->orderBy('id')->toBase()
            ->get(['quiz_id', 'subject_id', 'quiz_title', 'mode', 'correct', 'total', 'answered', 'completed_at'])
            // Opened and finished without one answer: that is not studying.
            ->filter(fn ($a) => $a->total > 0 && $a->answered !== 0);
        // By name: Mathematics of Grade 11 and of Grade 12 are one subject.
        $subjects = Subject::whereIn('id', $attempts->pluck('subject_id')->filter()->unique())->pluck('name', 'id')
            ->map(fn (string $n) => mb_strtolower(trim($n)));
        $periods = $this->premiumPeriods($user);

        $n = array_fill_keys(['questions', 'correct', 'best_score', 'early', 'evening', 'friday', 'better_by', 'came_back',
            'topic_sets', 'mistake_sets', 'premium_quizzes', 'premium_questions'], 0);
        $sets = array_fill_keys(['days', 'exams', 'perfect', 'timed', 'timed50', 'timed80', 'subjects', 'subjects70', 'premiumDays', 'premiumExams80'], []);
        $perDay = $perSubject = $perWeek = $first = [];
        $last = null;

        foreach ($attempts as $a) {
            $at = CarbonImmutable::parse($a->completed_at, 'UTC')->setTimezone(ProgressService::tz());
            $day = $at->toDateString();
            $answered = (int) ($a->answered ?? $a->total);
            $percent = $a->correct * 100 / $a->total;
            $subject = $subjects[$a->subject_id] ?? null;

            $n['questions'] += $answered;
            $n['correct'] += $a->correct;
            $sets['days'][$day] = true;
            $perDay[$day] = ($perDay[$day] ?? 0) + $answered;
            $perWeek[ProgressService::weekStart($at)->toDateString()][$day] = true;
            if ($subject !== null) {
                $sets['subjects'][$subject] = true;
                $perSubject[$subject] = ($perSubject[$subject] ?? 0) + $answered;
            }

            $hour = $at->hour;
            $n['early'] = $n['early'] || ($hour >= 4 && $hour < 7) ? 1 : 0;
            $n['evening'] = $n['evening'] || ($hour >= 19 && $hour < 22) ? 1 : 0;
            $n['friday'] = $n['friday'] || $at->isFriday() ? 1 : 0;
            if ($last !== null && $last->diffInDays($at->startOfDay()) >= self::AWAY_DAYS) {
                $n['came_back'] = 1;
            }
            $last = $at->startOfDay();

            $premium = $periods->contains(fn ($p) => $at->betweenIncluded($p[0], $p[1]));
            if ($premium) {
                $n['premium_quizzes']++;
                $n['premium_questions'] += $answered;
                $sets['premiumDays'][$day] = true;
            }

            if (in_array($a->mode, QuizAttempt::PRACTISED, true)) {
                $set = ['topic' => 'topic_sets', 'mistakes' => 'mistake_sets'][$a->mode] ?? null;
                if ($set !== null) {
                    $n[$set]++;
                }

                continue;
            }

            // A whole exam. The same one counts once a day, so repeating it quickly earns nothing.
            // The mixed exams of one subject are one exam here.
            $mixed = $a->mode === QuizAttempt::MIXED_EXAM;
            $exam = $mixed ? "mixed:$a->subject_id" : $a->quiz_id ?? 'title:'.$a->quiz_title;
            $sets['exams']["$exam $day"] = true;
            if ($a->total >= self::SCORE_MIN_QUESTIONS) {
                $n['best_score'] = max($n['best_score'], (int) floor($percent));
                if ($percent == 100) {
                    $sets['perfect'][$exam] = true;
                }
            }
            if ($a->mode === 'exam' || $mixed) {
                $sets['timed']["$exam $day"] = true;
                if ($percent >= 50) {
                    $sets['timed50']["$exam $day"] = true;
                }
                if ($percent >= 80) {
                    $sets['timed80']["$exam $day"] = true;
                }
            }
            if ($subject !== null && $percent >= 70) {
                $sets['subjects70'][$subject] = true;
            }
            if ($premium && $percent >= 80) {
                $sets['premiumExams80'][$exam] = true;
            }
            // Two mixed exams have different questions, so one cannot be better than the other.
            if (! $mixed) {
                $first[$exam] ??= $percent;
                $n['better_by'] = max($n['better_by'], (int) floor($percent - $first[$exam] + 0.0001));
            }
        }

        return $n + [
            'streak_weeks' => $this->progress->streak($user)['best'],
            'study_days' => count($sets['days']),
            'exams' => count($sets['exams']),
            'perfect_exams' => count($sets['perfect']),
            'exam_mode' => count($sets['timed']),
            'exam_mode_50' => count($sets['timed50']),
            'exam_mode_80' => count($sets['timed80']),
            'subjects' => count($sets['subjects']),
            'subjects_70' => count($sets['subjects70']),
            'one_subject' => max([0, ...array_values($perSubject)]),
            'strong_topics' => $this->strongTopics($user),
            'day_questions' => max([0, ...array_values($perDay)]),
            'week_days' => max([0, ...array_map('count', array_values($perWeek))]),
            'premium' => $periods->isNotEmpty() || ($user->hasPremium() && ! $this->hasFreeDays($user)) ? 1 : 0,
            'premium_months' => self::months($periods),
            'premium_payments' => Payment::where('user_id', $user->id)->where('status', Payment::APPROVED)->count(),
            'premium_days' => count($sets['premiumDays']),
            'premium_exams_80' => count($sets['premiumExams80']),
        ];
    }

    private function strongTopics(User $user): int
    {
        return DB::table('quiz_attempt_answers as a')->join('quiz_attempts as q', 'q.id', '=', 'a.quiz_attempt_id')
            ->where('q.user_id', $user->id)->where('q.mode', 'topic')
            ->groupBy('q.subject_id', 'a.topic')
            ->selectRaw('count(*) as answered, sum(case when a.is_correct then 1 else 0 end) as correct')
            ->get()
            ->filter(fn ($t) => $t->answered >= self::STRONG_MIN_ANSWERED && $t->correct * 100 >= self::STRONG_PERCENT * $t->answered)
            ->count();
    }

    /**
     * The times the student had Premium, up to now, oldest first and never overlapping:
     * a gift from the admin can lie over a month that was paid.
     *
     * @return Collection<int,array{CarbonImmutable,CarbonImmutable}>
     */
    private function premiumPeriods(User $user): Collection
    {
        $now = CarbonImmutable::now();
        $periods = [];
        Payment::where('user_id', $user->id)->whereIn('status', [Payment::APPROVED, Payment::MANUAL])
            ->whereNotNull('period_start')->where('period_start', '<=', $now)->whereNotNull('period_end')
            ->orderBy('period_start')->get(['period_start', 'period_end'])
            ->each(function (Payment $p) use (&$periods, $now) {
                $start = CarbonImmutable::parse($p->period_start);
                $end = CarbonImmutable::parse($p->period_end)->min($now);
                $i = count($periods) - 1;
                if ($i >= 0 && $start <= $periods[$i][1]) {
                    $periods[$i][1] = $periods[$i][1]->max($end);
                } else {
                    $periods[] = [$start, $end];
                }
            });

        return collect($periods);
    }

    /** Free days from an invite are not Premium that was paid: they earn no Premium badges. */
    private function hasFreeDays(User $user): bool
    {
        return Invite::where('status', Invite::REWARDED)
            ->where(fn ($q) => $q->where('inviter_id', $user->id)->orWhere('friend_id', $user->id))->exists();
    }

    /** Whole months of Premium that have passed. Three months can be 89 days (February), so two days are forgiven. */
    private static function months(Collection $periods): int
    {
        $days = $periods->sum(fn ($p) => $p[0]->diffInDays($p[1]));

        return $days < 1 ? 0 : (int) floor(($days + 2) * 12 / 365);
    }
}
