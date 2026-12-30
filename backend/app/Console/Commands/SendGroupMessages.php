<?php

namespace App\Console\Commands;

use App\Models\GroupMessage;
use App\Services\Push\Push;
use Illuminate\Console\Command;

/** Sends the admin's messages to groups of students. Runs every minute and goes on where the last run stopped. */
class SendGroupMessages extends Command
{
    protected $signature = 'dugsi:send-group-messages {--seconds=40 : Stop after this long, so other scheduled work is not kept waiting}';

    protected $description = 'Send waiting notifications to groups of students.';

    public function handle(Push $push): int
    {
        $waiting = GroupMessage::whereNull('finished_at')->orderBy('id')->get();
        if ($waiting->isEmpty() || ! $push->ready()) {
            return self::SUCCESS;
        }
        $stop = microtime(true) + (int) $this->option('seconds');

        foreach ($waiting as $message) {
            foreach ($message->recipients()->where('id', '>', $message->last_user_id)->lazyById(200) as $student) {
                if (microtime(true) >= $stop) {
                    return self::SUCCESS;
                }
                // Saved before sending: a run the server kills half way never sends to a student twice.
                $message->update(['last_user_id' => $student->id]);
                if ($push->toUser($student, $message->title, $message->body, ['type' => Push::TOPIC_ANNOUNCEMENTS]) > 0) {
                    $message->increment('reached');
                }
            }
            $message->update(['finished_at' => now()]);
        }

        return self::SUCCESS;
    }
}
