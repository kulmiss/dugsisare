<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiError;
use App\Http\Controllers\Controller;
use App\Models\QuizQuestion;
use App\Support\Access;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * Questions saved with the bookmark. Only which ones: the phone takes the questions themselves from
 * their quizzes, where Free and Premium are checked.
 */
class SavedQuestionController extends Controller
{
    public function __construct(private Access $access) {}

    public function index(Request $request): JsonResponse
    {
        $this->mustHave($request);

        return $this->list($request);
    }

    /** What changed on the phone, oldest first, and the whole list back. Sending the same again does no harm. */
    public function update(Request $request): JsonResponse
    {
        $this->mustHave($request);
        $data = $request->validate([
            'changes' => ['required', 'array', 'max:200'],
            'changes.*.question_id' => ['required', 'integer'],
            'changes.*.saved' => ['required', 'boolean'],
        ]);
        $user = $request->user()->id;
        // The last change of a question counts.
        $changes = collect($data['changes'])->reverse()->unique('question_id')->reverse();
        [$save, $remove] = $changes->partition(fn ($c) => (bool) $c['saved'])->map->pluck('question_id');

        DB::transaction(function () use ($user, $save, $remove) {
            DB::table('saved_questions')->where('user_id', $user)->whereIn('question_id', $remove)->delete();
            // A question can be gone since it was saved without internet.
            $there = QuizQuestion::whereKey($save)->pluck('id')->flip();
            DB::table('saved_questions')->insertOrIgnore($save->filter(fn ($id) => $there->has($id))
                ->map(fn ($id) => ['user_id' => $user, 'question_id' => $id, 'created_at' => now()])->values()->all());
        });

        return $this->list($request);
    }

    private function list(Request $request): JsonResponse
    {
        $saved = DB::table('saved_questions as s')
            ->join('quiz_questions as q', 'q.id', '=', 's.question_id')
            ->join('quizzes as z', 'z.id', '=', 'q.quiz_id')
            ->where('s.user_id', $request->user()->id)
            ->orderByDesc('s.id')
            ->get(['q.id', 'q.quiz_id', 'z.subject_id']);

        return response()->json(['questions' => $saved]);
    }

    private function mustHave(Request $request): void
    {
        if (! $this->access->allows($request->user(), 'saved_questions')) {
            throw new ApiError('premium_required', 'This is for Premium members.', 402);
        }
    }
}
