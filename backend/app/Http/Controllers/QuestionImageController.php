<?php

namespace App\Http\Controllers;

use App\Models\QuizQuestion;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\BinaryFileResponse;

/**
 * The picture of an exam question, for the admin. It is on the private disk.
 * A class and not a function in the panel: the live server caches its routes, and that broke the function.
 */
class QuestionImageController extends Controller
{
    public function __invoke(QuizQuestion $question): BinaryFileResponse
    {
        $disk = Storage::disk('content');
        abort_unless($question->image_path && $disk->exists($question->image_path), 404);

        return response()->file($disk->path($question->image_path), ['Cache-Control' => 'private, max-age=86400']);
    }
}
