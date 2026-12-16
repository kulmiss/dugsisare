<?php

namespace App\Console\Commands;

use App\Models\Exam;
use App\Models\Quiz;
use App\Models\Textbook;
use App\Services\Push\Push;
use App\Support\Features;
use App\Support\Settings;
use Carbon\CarbonImmutable;
use Illuminate\Console\Command;

/**
 * One notification for everything added since the last run, so a bulk upload of 40 papers
 * sends one message, not 40. Runs every 15 minutes.
 */
class PushNewContent extends Command
{
    protected $signature = 'dugsi:push-new-content';

    protected $description = 'Tell students about new exams, textbooks and quizzes.';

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
        $exams = ! ($on['notify_new_content'] && $on['exams']) ? collect() : Exam::with('subject:id,name')->where('created_at', '>', $since)->where('created_at', '<=', $now)->get();
        $books = ! ($on['notify_new_content'] && $on['textbooks']) ? collect() : Textbook::with('subject:id,name')->where('created_at', '>', $since)->where('created_at', '<=', $now)->get();
        $quizzes = ! ($on['notify_new_quizzes'] && $on['quizzes']) ? collect() : Quiz::visible()->with('subject:id,name')->where('approved_at', '>', $since)->where('approved_at', '<=', $now)->get();

        $files = $exams->count() + $books->count();
        if ($files === 1) {
            $item = $exams->first() ?? $books->first();
            $name = $item instanceof Exam ? $item->title() : $item->title;
            $push->toTopic(Push::TOPIC_NEW_CONTENT, $item instanceof Exam ? 'New exam paper' : 'New textbook', $name,
                ['subject_id' => $item->subject_id]);
        } elseif ($files > 1) {
            $subjects = $exams->concat($books)->pluck('subject.name')->filter()->unique()->take(3)->implode(', ');
            $push->toTopic(Push::TOPIC_NEW_CONTENT, "{$files} new papers and books", $subjects);
        }

        if ($quizzes->count() === 1) {
            $q = $quizzes->first();
            $push->toTopic(Push::TOPIC_NEW_QUIZZES, 'New quiz', trim($q->title.' · '.$q->subject?->name, ' ·'),
                ['quiz_id' => $q->id, 'subject_id' => $q->subject_id]);
        } elseif ($quizzes->count() > 1) {
            $push->toTopic(Push::TOPIC_NEW_QUIZZES, "{$quizzes->count()} new quizzes",
                $quizzes->pluck('subject.name')->filter()->unique()->take(3)->implode(', '));
        }

        $settings->set(['push_content_since' => $now->toIso8601String()]);
        $this->info("Files: {$files}. Quizzes: {$quizzes->count()}.");

        return self::SUCCESS;
    }
}
