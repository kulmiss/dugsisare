<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiError;
use App\Http\Controllers\Controller;
use App\Models\Quiz;
use App\Models\QuizQuestion;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class QuizController extends Controller
{
    /** Full quiz with answers, so Practice mode works offline. Only approved quizzes. */
    public function show(Request $request, int $id): JsonResponse
    {
        $quiz = Quiz::visible()->with('questions')->findOrFail($id);
        if ($quiz->is_premium && ! $request->user()->hasPremium()) {
            throw new ApiError('premium_required', 'This quiz is for Premium members.', 402);
        }

        return response()->json([
            'id' => $quiz->id,
            'subject_id' => $quiz->subject_id,
            'title' => $quiz->title,
            'is_premium' => $quiz->is_premium,
            'time_limit_minutes' => $quiz->time_limit_minutes,
            'questions' => $quiz->questions->map(fn (QuizQuestion $q) => [
                'id' => $q->id,
                'prompt' => $q->prompt,
                'options' => array_values($q->options),
                'correct_index' => $q->correct_index,
                'explanation' => $q->explanation,
            ])->values(),
        ]);
    }
}
