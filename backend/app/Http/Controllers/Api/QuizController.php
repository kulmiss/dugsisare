<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiError;
use App\Http\Controllers\Concerns\AnswersWithEtag;
use App\Http\Controllers\Controller;
use App\Models\QuestionReport;
use App\Models\Quiz;
use App\Models\QuizQuestion;
use App\Models\Subject;
use App\Models\User;
use App\Support\Access;
use App\Support\Features;
use App\Support\Settings;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;
use Symfony\Component\HttpFoundation\Response;

class QuizController extends Controller
{
    use AnswersWithEtag;

    public function __construct(private Access $access) {}

    /** All questions of an exam with answers and steps, so it works offline. */
    public function show(Request $request, int $id): Response
    {
        $quiz = Quiz::visible()->with('questions')->findOrFail($id);
        $this->mustOpen($request->user(), $quiz);

        return $this->etagged($request, $this->quiz($quiz, $quiz->questions));
    }

    /** The first questions of a Premium exam, to try before buying. The others are not sent: only their number is. */
    public function trial(Request $request, int $id): Response
    {
        $quiz = Quiz::visible()->with('questions')->findOrFail($id);
        $free = app(Settings::class)->freeQuestions();
        if ($free === 0) {
            $this->mustOpen($request->user(), $quiz);
        }

        return $this->etagged($request, $this->quiz($quiz, $quiz->questions->take($free)) + ['total' => $quiz->questions->count()]);
    }

    /** The picture of a question: for who can open the quiz, and for the free questions. */
    public function image(Request $request, int $id, int $question): Response
    {
        $quiz = Quiz::visible()->findOrFail($id);
        $q = $quiz->questions()->whereNotNull('image_path')->findOrFail($question);
        if (! $this->canOpen($request->user(), $quiz)
            && ! $quiz->questions()->limit(app(Settings::class)->freeQuestions())->pluck('id')->contains($q->id)) {
            throw $this->premiumRequired();
        }
        $disk = Storage::disk('content');
        abort_unless($disk->exists($q->image_path), 404);

        return response()->file($disk->path($q->image_path), ['Cache-Control' => 'private, max-age=31536000', 'X-Content-SHA256' => $q->image_sha256]);
    }

    /** What to fetch to practise a whole subject without internet: every quiz this student can open. */
    public function offline(Request $request, Subject $subject): JsonResponse
    {
        $this->mustHave($request->user(), 'offline_quizzes');
        $quizzes = $subject->quizzes()->visible()->get()->filter(fn (Quiz $q) => $this->canOpen($request->user(), $q));

        return response()->json(['quiz_ids' => $quizzes->pluck('id')->values()]);
    }

    /** Questions of a subject whose last answer was wrong, newest first. Only those the student can still open. */
    public function mistakes(Request $request, Subject $subject): JsonResponse
    {
        $user = $request->user();
        $this->mustHave($user, 'mistakes');
        $wrong = [];
        DB::table('quiz_attempt_answers as a')->join('quiz_attempts as t', 't.id', '=', 'a.quiz_attempt_id')
            ->where('t.user_id', $user->id)->where('t.subject_id', $subject->id)->whereNotNull('a.question_id')
            ->orderBy('t.completed_at')->orderBy('a.id')->select(['a.question_id', 'a.is_correct'])
            ->get()->each(function ($a) use (&$wrong) {
                unset($wrong[$a->question_id]); // so a new mistake goes to the end
                if (! $a->is_correct) {
                    $wrong[$a->question_id] = true;
                }
            });
        $open = $subject->quizzes()->visible()->get()->filter(fn (Quiz $q) => $this->canOpen($user, $q))->pluck('id');
        $there = QuizQuestion::whereIn('quiz_id', $open)->pluck('id')->flip();

        return response()->json(['question_ids' => collect(array_reverse(array_keys($wrong)))->filter(fn ($id) => $there->has($id))->values()]);
    }

    /** "Report a mistake" under a question. Goes to the Reports page in the admin. */
    public function report(Request $request, int $question): Response
    {
        $data = $request->validate(['reason' => ['required', Rule::in(array_keys(QuestionReport::REASONS))]]);
        QuestionReport::add(QuizQuestion::findOrFail($question), $data['reason'], $request->user());

        return response()->noContent();
    }

    private function canOpen(User $user, Quiz $quiz): bool
    {
        return $this->access->allows($user, 'quizzes', $quiz->is_premium);
    }

    private function mustOpen(User $user, Quiz $quiz): void
    {
        if (! $this->canOpen($user, $quiz)) {
            throw $this->premiumRequired();
        }
    }

    private function mustHave(User $user, string $section): void
    {
        if (! app(Features::class)->on($section)) {
            throw new ApiError('feature_off', 'This is turned off for now.', 403);
        }
        if (! $this->access->allows($user, $section)) {
            throw new ApiError('premium_required', 'This is for Premium members.', 402);
        }
    }

    private function premiumRequired(): ApiError
    {
        return new ApiError('premium_required', 'This quiz is for Premium members.', 402);
    }

    private function quiz(Quiz $quiz, Collection $questions): array
    {
        return [
            'id' => $quiz->id,
            'exam_id' => $quiz->exam_id,
            'subject_id' => $quiz->subject_id,
            'title' => $quiz->title,
            'year' => $quiz->exam->year,
            'is_premium' => $this->access->isPremium('quizzes', $quiz->is_premium),
            'time_limit_minutes' => $quiz->time_limit_minutes,
            'questions' => $questions->map(fn (QuizQuestion $q) => [
                'id' => $q->id,
                'number' => $q->number,
                'topic' => $q->topic,
                'prompt' => $q->prompt,
                'options' => array_values($q->options),
                'correct_index' => $q->correct_index,
                'explanation' => $q->explanation,
                'steps' => $q->steps ?? [],
                'image' => $q->image_path ? [
                    'path' => "/quizzes/{$quiz->id}/questions/{$q->id}/image",
                    'sha256' => $q->image_sha256,
                    'size' => $q->image_size,
                    'width' => $q->image_width,
                    'height' => $q->image_height,
                ] : null,
            ])->values(),
        ];
    }
}
