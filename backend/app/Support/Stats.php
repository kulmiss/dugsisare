<?php

namespace App\Support;

use App\Models\Exam;
use App\Models\Quiz;
use App\Models\Textbook;
use App\Models\User;

class Stats
{
    public function summary(): array
    {
        return [
            'students' => User::where('is_admin', false)->count(),
            'active_7d' => User::where('is_admin', false)->where('last_seen_at', '>=', now()->subDays(7))->count(),
            'exams' => Exam::count(),
            'textbooks' => Textbook::count(),
            'quizzes' => Quiz::visible()->count(),
        ];
    }

    /** @return list<array{title:string,type:string,downloads:int}> */
    public function topDownloads(int $limit = 10): array
    {
        $exams = Exam::with('subject')->where('download_count', '>', 0)->orderByDesc('download_count')->limit($limit)->get()
            ->map(fn (Exam $e) => ['title' => $e->title(), 'type' => 'Exam', 'downloads' => $e->download_count]);
        $books = Textbook::where('download_count', '>', 0)->orderByDesc('download_count')->limit($limit)->get()
            ->map(fn (Textbook $b) => ['title' => $b->title, 'type' => 'Textbook', 'downloads' => $b->download_count]);

        return $exams->concat($books)->sortByDesc('downloads')->take($limit)->values()->all();
    }
}
