<?php

namespace App\Console\Commands;

use App\Models\Exam;
use App\Models\Grade;
use App\Models\Quiz;
use App\Models\Textbook;
use App\Services\Push\Push;
use App\Support\Features;
use App\Support\Settings;
use Carbon\CarbonImmutable;
use Illuminate\Console\Command;
use Illuminate\Support\Collection;

/**
 * One notification per grade for everything added since the last run, so a bulk upload of 40 papers
 * sends one message, not 40. Runs every 15 minutes.
 */
class PushNewContent extends Command
{
    protected $signature = 'dugsi:push-new-content';

    protected $description = 'Tell students about new exams, solutions, textbooks and quizzes.';

    public function handle(Settings $settings, Push $push, Features $features): int
    {
        $now = now();
        $since = $settings->get('push_content_since');
        if (! $push->enabled() || ! $since) {
            // First run (or push is off): start counting from now, never announce old content.
            $settings->set(['push_content_since' => $now->toIso8601String()]);
            $this->info($push->enabled() ? 'Started.' : 'Push is not set up.');

            return self::SUCCESS;
        }

        $since = CarbonImmutable::parse($since);
        $on = $features->all();
        $exams = ! ($on['notify_new_content'] && $on['exams']) ? collect() : Exam::withPaper()->with('subject.grade')->where('is_demo', false)->where('created_at', '>', $since)->where('created_at', '<=', $now)->get();
        // Solutions that came together with their paper are part of that news, not news of their own.
        $solutions = ! ($on['notify_new_content'] && $on['solutions']) ? collect() : Exam::withSolution()->with('subject.grade')->where('is_demo', false)
            ->where('solution_added_at', '>', $since)->where('solution_added_at', '<=', $now)->whereKeyNot($exams->modelKeys())->get();
        $books = ! ($on['notify_new_content'] && $on['textbooks']) ? collect() : Textbook::with('subject.grade')->where('is_demo', false)->where('created_at', '>', $since)->where('created_at', '<=', $now)->get();
        $quizzes = ! ($on['notify_new_quizzes'] && $on['quizzes']) ? collect() : Quiz::visible()->where('is_demo', false)->with('subject.grade')->where('approved_at', '>', $since)->where('approved_at', '<=', $now)->get();

        // Each grade hears only about its own papers. A hidden grade hears nothing.
        $grades = $exams->concat($solutions)->concat($books)->concat($quizzes)->pluck('subject.grade')->filter(fn ($g) => $g?->is_active)->unique('id');
        $sent = [];
        foreach ($grades as $grade) {
            $own = fn ($item) => $item->subject?->grade_id === $grade->id;
            $sent = array_merge($sent, $this->announce($push, $grade, $exams->filter($own), $solutions->filter($own), $books->filter($own), $quizzes->filter($own)));
        }

        // Firebase could not be reached at all: try again next time, for up to a day.
        if ($sent && ! in_array(true, $sent, true) && $since->gt($now->copy()->subDay())) {
            $this->warn('Firebase did not take the messages. Trying again next time.');

            return self::SUCCESS;
        }

        $settings->set(['push_content_since' => $now->toIso8601String()]);
        $files = $exams->count() + $solutions->count() + $books->count();
        $this->info("Files: {$files}. Quizzes: {$quizzes->count()}.");

        return self::SUCCESS;
    }

    /** @return list<bool> for each message, whether Firebase took it */
    private function announce(Push $push, Grade $grade, Collection $exams, Collection $solutions, Collection $books, Collection $quizzes): array
    {
        $sent = [];
        $topic = Push::newContentTopic($grade->id);
        $files = $exams->count() + $solutions->count() + $books->count();
        if ($files === 1) {
            [$heading, $name] = match (true) {
                $exams->isNotEmpty() => ['New exam paper', $exams->first()->title()],
                $solutions->isNotEmpty() => ['New solved exam', $solutions->first()->title()],
                default => ['New textbook', $books->first()->title],
            };
            $sent[] = $push->toTopic($topic, $heading, $name,
                ['subject_id' => $exams->concat($solutions)->concat($books)->first()->subject_id], $grade->id);
        } elseif ($files > 1) {
            $subjects = $exams->concat($solutions)->concat($books)->pluck('subject.name')->filter()->unique()->take(3)->implode(', ');
            $sent[] = $push->toTopic($topic, match (true) {
                $solutions->isEmpty() => "{$files} new papers and books",
                $solutions->count() === $files => "{$files} new solved exams",
                default => "{$files} new papers, solutions and books",
            }, $subjects, gradeId: $grade->id);
        }

        $topic = Push::newQuizzesTopic($grade->id);
        if ($quizzes->count() === 1) {
            $q = $quizzes->first();
            // No quiz_id: app versions from before exam quizzes would open it with the formulas as raw text.
            // They open the subject, where the exam paper is.
            $sent[] = $push->toTopic($topic, 'New exam quiz', $q->title,
                ['exam_id' => $q->exam_id, 'subject_id' => $q->subject_id], $grade->id);
        } elseif ($quizzes->count() > 1) {
            $sent[] = $push->toTopic($topic, "{$quizzes->count()} new exam quizzes",
                $quizzes->pluck('subject.name')->filter()->unique()->take(3)->implode(', '), gradeId: $grade->id);
        }

        return $sent;
    }
}
