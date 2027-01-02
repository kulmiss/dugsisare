<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiError;
use App\Http\Controllers\Controller;
use App\Models\Grade;
use App\Models\Quiz;
use App\Models\QuizAttempt;
use App\Models\QuizAttemptAnswer;
use App\Models\QuizQuestion;
use App\Services\Progress\Badges;
use App\Services\Progress\ProgressService;
use App\Support\Access;
use App\Support\Features;
use Carbon\CarbonImmutable;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;

class ProgressController extends Controller
{
    /** How old an attempt saved offline may be when it reaches the server. */
    public const MAX_OFFLINE_DAYS = 14;

    public function __construct(private ProgressService $progress, private Access $access, private Badges $badges, private Features $features) {}

    /**
     * Saves a finished quiz. The phone sends the chosen options; the server marks them.
     * Sending the same client_id again returns the first result (safe to retry).
     */
    public function storeAttempt(Request $request): JsonResponse
    {
        $data = $request->validate([
            'client_id' => ['required', 'uuid'],
            // By topic, from My mistakes, from Saved questions or a mixed exam: the questions come from many exams of one subject.
            'mode' => ['required', Rule::in(['practice', 'exam', ...QuizAttempt::MIXED])],
            'quiz_id' => ['required_if:mode,practice,exam', 'nullable', 'integer'],
            'subject_id' => ['required_if:mode,'.implode(',', QuizAttempt::MIXED), 'nullable', 'integer'],
            'duration_seconds' => ['nullable', 'integer', 'min:0'],
            'completed_at' => ['nullable', 'date'],
            'answers' => ['present', 'array', 'max:500'],
            'answers.*.question_id' => ['required', 'integer'],
            'answers.*.chosen' => ['nullable', 'integer', 'min:0', 'max:9'],
        ]);
        $user = $request->user();

        $existing = $user->quizAttempts()->where('client_id', $data['client_id'])->first();
        if ($existing) {
            return $this->attemptResponse($existing, 200);
        }

        // The phone's clock decides the day, within limits: never in the future, never too old.
        $now = CarbonImmutable::now();
        $at = isset($data['completed_at']) ? CarbonImmutable::parse($data['completed_at'])->utc() : $now;
        if ($at->greaterThan($now) || $at->lessThan($now->subDays(self::MAX_OFFLINE_DAYS))) {
            $at = $now;
        }
        // Premium work finished offline while Premium was on still counts when it arrives later.
        $hadPremium = $user->premium_until !== null && $user->premium_until->greaterThanOrEqualTo($at);

        $mixed = in_array($data['mode'], QuizAttempt::MIXED, true);
        [$quiz, $questions] = $mixed ? [null, $this->mixedQuestions($data, $hadPremium)] : $this->quizQuestions((int) $data['quiz_id'], $hadPremium);

        // Mark only the questions the phone showed. Its saved copy can be older than the quiz:
        // a question added since was never seen, so it must not count as a wrong answer.
        $chosen = collect($data['answers'])->mapWithKeys(fn ($a) => [(int) $a['question_id'] => $a['chosen'] ?? null]);
        $shown = $questions->filter(fn ($q) => $chosen->has($q->id))->values();
        if ($shown->isEmpty()) {
            throw new ApiError('quiz_changed', 'This quiz has changed since it was saved on the phone.', 422);
        }
        $marked = $shown->map(fn ($q) => [
            'question_id' => $q->id,
            // The quiz is already loaded: without this, each question without a topic asks for it again.
            'topic' => mb_substr(($quiz ? $q->setRelation('quiz', $quiz) : $q)->topicName(), 0, 120),
            'is_correct' => $chosen->has($q->id) && $chosen[$q->id] !== null && (int) $chosen[$q->id] === $q->correct_index,
        ]);

        $badgesOn = $this->features->on('streaks');
        if ($badgesOn) {
            $this->quietly(fn () => $this->badges->catchUp($user));
        }

        try {
            $attempt = DB::transaction(function () use ($user, $quiz, $data, $marked, $chosen, $at) {
                $attempt = QuizAttempt::create([
                    'user_id' => $user->id,
                    'quiz_id' => $quiz?->id,
                    'subject_id' => $quiz->subject_id ?? $data['subject_id'],
                    'client_id' => $data['client_id'],
                    'quiz_title' => match ($data['mode']) {
                        'topic' => $marked[0]['topic'],
                        'mistakes' => 'My mistakes',
                        'saved' => 'Saved questions',
                        QuizAttempt::MIXED_EXAM => 'Mixed exam',
                        default => $quiz->title,
                    },
                    'mode' => $data['mode'],
                    'correct' => $marked->where('is_correct', true)->count(),
                    'total' => $marked->count(),
                    'answered' => $marked->filter(fn ($m) => $chosen[$m['question_id']] !== null)->count(),
                    'duration_seconds' => min((int) ($data['duration_seconds'] ?? 0), 86400), // left open for days: one day at most
                    'completed_at' => $at,
                ]);
                // One insert for all answers, not one per question.
                QuizAttemptAnswer::insert($marked->map(fn ($m) => $m + ['quiz_attempt_id' => $attempt->id])->all());

                return $attempt->setRelation('user', $user);
            });
        } catch (UniqueConstraintViolationException $e) {
            // The phone sent it again while the first copy was still being saved.
            $existing = $user->quizAttempts()->where('client_id', $data['client_id'])->first();
            if (! $existing) {
                throw $e;
            }

            return $this->attemptResponse($existing, 200);
        }

        if ($badgesOn) {
            $this->quietly(fn () => $this->badges->award($user, $attempt));
        }

        return $this->attemptResponse($attempt, 201);
    }

    /** The quiz is saved or the scores are loaded, whatever happens to the badges: the next time counts them again. */
    private function quietly(callable $badges): mixed
    {
        return rescue($badges);
    }

    /** @return array{Quiz, Collection} */
    private function quizQuestions(int $id, bool $hadPremium): array
    {
        // A quiz that was live once still counts: the admin may have hidden it for a moment (to fix a
        // question) after the student started it. The app deletes a refused quiz, so it would be lost.
        $quiz = Quiz::with('questions')->where(fn ($q) => $q->visible()->orWhereNotNull('approved_at'))->find($id);
        if (! $quiz) {
            throw new ApiError('quiz_not_found', 'This quiz is no longer available.', 404);
        }
        if ($quiz->questions->isEmpty()) {
            throw new ApiError('quiz_empty', 'This quiz has no questions.', 422);
        }
        if (! $hadPremium && $this->access->isPremium('quizzes', $quiz->is_premium)) {
            throw new ApiError('premium_required', 'This quiz is for Premium members.', 402);
        }

        return [$quiz, $quiz->questions];
    }

    /**
     * Questions of one subject, from every exam the student could open. Counted also while the admin has the
     * section switched off: the student has already answered them, and a refusal would hold up the phone's queue.
     */
    private function mixedQuestions(array $data, bool $hadPremium): Collection
    {
        $section = ['topic' => 'topics', 'mistakes' => 'mistakes', 'saved' => 'saved_questions', QuizAttempt::MIXED_EXAM => 'mixed_exam'][$data['mode']];
        if (! $hadPremium && $this->access->isPremium($section)) {
            throw new ApiError('premium_required', 'This is for Premium members.', 402);
        }
        $quizzes = Quiz::where('subject_id', $data['subject_id'])->whereNotNull('exam_id')->whereNotNull('approved_at')->get()
            ->filter(fn (Quiz $q) => $hadPremium || ! $this->access->isPremium('quizzes', $q->is_premium));

        return QuizQuestion::with('quiz')->whereIn('quiz_id', $quizzes->modelKeys())
            ->whereKey(array_column($data['answers'], 'question_id'))->get();
    }

    private function attemptResponse(QuizAttempt $a, int $status): JsonResponse
    {
        return response()->json([
            'attempt' => [
                'id' => $a->id,
                'client_id' => $a->client_id,
                'correct' => $a->correct,
                'total' => $a->total,
                'percent' => $a->percent(),
            ],
            'streak' => $this->progress->streak($a->user),
            'new_badges' => $this->features->on('streaks') ? $this->quietly(fn () => $this->badges->earnedBy($a)) ?? [] : [],
        ], $status);
    }

    public function show(Request $request): JsonResponse
    {
        $user = $request->user();
        $summary = $this->progress->summary($user, $this->grade($request));
        if (! $this->access->allows($user, 'progress')) {
            // The streak on Home stays. Not a refusal: app versions from before would show an error.
            $summary = ['quizzes_done' => 0, 'average_percent' => null, 'history' => [], 'subjects' => [], 'locked' => true] + $summary;
        }

        // Null when switched off: the app then shows none.
        $badges = $this->features->on('streaks') ? $this->quietly(fn () => $this->badges->summary($user)) : null;

        return response()->json($summary + ['badges' => $badges]);
    }

    /** All 100 badges, free for everyone, with how far the student is. */
    public function badges(Request $request): JsonResponse
    {
        return response()->json($this->badges->list($request->user()));
    }

    /** Study plan is Premium, unless the admin made it free. The exam countdown alone is free (in /config and /progress). */
    public function plan(Request $request): JsonResponse
    {
        $user = $request->user();
        if (! $this->access->allows($user, 'study_plan')) {
            throw new ApiError('premium_required', 'The study plan is for Premium members.', 402);
        }

        return response()->json($this->progress->plan($user, $this->grade($request)));
    }

    public function updatePlan(Request $request): JsonResponse
    {
        $user = $request->user();
        if (! $this->access->allows($user, 'study_plan')) {
            throw new ApiError('premium_required', 'The study plan is for Premium members.', 402);
        }
        $data = $request->validate([
            'daily_goal' => ['nullable', 'integer', Rule::in(ProgressService::GOALS)],
        ]);
        $user->forceFill(['daily_goal' => $data['daily_goal'] ?? null])->save();

        return response()->json($this->progress->plan($user, $this->grade($request)));
    }

    /** ?grade_id= is the grade on the phone's screen. Without it: the grade of the account. */
    private function grade(Request $request): ?Grade
    {
        return $this->progress->gradeFor($request->user(), $request->integer('grade_id') ?: null);
    }
}
