<?php

namespace App\Services\Push;

use App\Models\Device;
use App\Models\SentNotification;
use App\Models\User;
use Illuminate\Support\Str;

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

    /** Also asks Firebase, so only for scheduled work. See {@see FcmClient::ready()}. */
    public function ready(): bool
    {
        return $this->fcm->ready();
    }

    /** $gradeId: the grade the topic belongs to. Null: every student. */
    public function toTopic(string $topic, string $title, string $body, array $data = [], ?int $gradeId = null): bool
    {
        $data += ['type' => $topic];
        $saved = $this->save($title, $body, $data, Str::before($topic, '_grade_'), gradeId: $gradeId);
        $sent = $this->fcm->send(['topic' => $topic], $title, $body, $data) === 'sent';
        if (! $sent) {
            $saved->delete();
        }

        return $sent;
    }

    /**
     * Returns how many phones got it. Tokens Firebase no longer knows are removed.
     * $keep: also in the app's list when no phone got it.
     */
    public function toUser(User $user, string $title, string $body, array $data = [], bool $keep = false): int
    {
        $saved = $this->save($title, $body, $data, $data['type'] ?? '', userId: $user->id);
        $sent = 0;
        foreach ($user->devices()->whereNotNull('push_token')->get(['id', 'push_token']) as $device) {
            $result = $this->fcm->send(['token' => $device->push_token], $title, $body, $data);
            if ($result === 'sent') {
                $sent++;
            } elseif ($result === 'unregistered') {
                // Only this token: the phone may have reported a new one meanwhile.
                Device::whereKey($device->id)->where('push_token', $device->push_token)->update(['push_token' => null]);
            }
        }

        if ($sent === 0 && ! $keep) {
            $saved->delete();
        }

        return $sent;
    }

    /** Saved before sending: an open app loads its list the moment the notification arrives. */
    private function save(string $title, string $body, array $data, string $type, ?int $userId = null, ?int $gradeId = null): SentNotification
    {
        return SentNotification::create(['user_id' => $userId, 'grade_id' => $gradeId, 'type' => $type, 'title' => $title, 'body' => $body, 'data' => $data]);
    }
}
