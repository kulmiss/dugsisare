<?php

namespace App\Services\Push;

use App\Models\Device;
use App\Models\User;

/**
 * Sends notifications. Topics reach every phone that subscribed (the app subscribes
 * or unsubscribes when the student turns a type on or off). Personal ones go to the student's phones.
 */
class Push
{
    public const TOPIC_ANNOUNCEMENTS = 'announcements';

    public function __construct(private FcmClient $fcm) {}

    /** Students of one grade who want new exams and textbooks. The app builds the same name. */
    public static function newContentTopic(int $gradeId): string
    {
        return "new_content_grade_{$gradeId}";
    }

    public static function newQuizzesTopic(int $gradeId): string
    {
        return "new_quizzes_grade_{$gradeId}";
    }

    public function enabled(): bool
    {
        return $this->fcm->isConfigured();
    }

    public function toTopic(string $topic, string $title, string $body, array $data = []): bool
    {
        return $this->fcm->send(['topic' => $topic], $title, $body, $data + ['type' => $topic]) === 'sent';
    }

    /** Returns how many phones got it. Tokens Firebase no longer knows are removed. */
    public function toUser(User $user, string $title, string $body, array $data = []): int
    {
        $sent = 0;
        foreach ($user->devices()->whereNotNull('push_token')->get(['id', 'push_token']) as $device) {
            $result = $this->fcm->send(['token' => $device->push_token], $title, $body, $data);
            if ($result === 'sent') {
                $sent++;
            } elseif ($result === 'unregistered') {
                Device::whereKey($device->id)->update(['push_token' => null]);
            }
        }

        return $sent;
    }
}
