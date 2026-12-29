<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Device;
use App\Models\SentNotification;
use App\Models\User;
use App\Services\Progress\ProgressService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Laravel\Sanctum\PersonalAccessToken;

/** Which notifications a student wants, and this phone's push token. */
class NotificationController extends Controller
{
    public function show(Request $request): JsonResponse
    {
        return response()->json(self::settings($request->user()));
    }

    public function update(Request $request): JsonResponse
    {
        $data = $request->validate([
            'new_content' => ['sometimes', 'boolean'],
            'new_quizzes' => ['sometimes', 'boolean'],
            'daily_reminder' => ['sometimes', 'boolean'],
            'streak' => ['sometimes', 'boolean'],
            'reminder_time' => ['sometimes', 'regex:/^([01]\d|2[0-3]):[0-5]\d$/'],
        ]);
        $user = $request->user();
        $map = [
            'new_content' => 'notify_new_content',
            'new_quizzes' => 'notify_new_quizzes',
            'daily_reminder' => 'notify_daily_reminder',
            'streak' => 'notify_streak',
            'reminder_time' => 'reminder_time',
        ];
        $changes = [];
        foreach ($map as $in => $column) {
            if (array_key_exists($in, $data)) {
                $changes[$column] = $data[$in];
            }
        }
        $time = $changes['reminder_time'] ?? $user->reminder_time;
        $turnedOn = ($changes['notify_daily_reminder'] ?? false) && ! $user->notify_daily_reminder;
        if ($time !== $user->reminder_time || $turnedOn) {
            // A new time later today may still fire today. A time that has already passed today
            // waits for tomorrow: otherwise moving tonight's reminder to the morning, or turning
            // reminders on in the evening, sends one right now.
            $changes['reminded_on'] = ProgressService::remindedOnFor($time);
        }
        $user->forceFill($changes)->save();

        return response()->json(self::settings($user));
    }

    /** The newest notifications this student was sent, for the list behind the bell. */
    public function history(Request $request): JsonResponse
    {
        return response()->json([
            'notifications' => $request->user()->sentNotifications()->latest('id')->limit(50)->get()
                ->map(fn (SentNotification $n) => [
                    'id' => $n->id,
                    'title' => $n->title,
                    'body' => $n->body,
                    'data' => (object) $n->data,
                    'sent_at' => $n->created_at->toIso8601String(),
                ]),
        ]);
    }

    /** Saves (or clears, with null) the push token of the phone making this call. */
    public function pushToken(Request $request): Response
    {
        $data = $request->validate(['token' => ['present', 'nullable', 'string', 'max:4096']]);
        $token = $request->user()->currentAccessToken();
        if ($token instanceof PersonalAccessToken) {
            if ($data['token'] !== null) {
                // A token belongs to one phone: take it off any other account that had it.
                Device::where('push_token', $data['token'])->where('token_id', '!=', $token->id)->update(['push_token' => null]);
            }
            Device::where('token_id', $token->id)->update(['push_token' => $data['token']]);
        }

        return response()->noContent();
    }

    public static function settings(User $u): array
    {
        return [
            'new_content' => (bool) $u->notify_new_content,
            'new_quizzes' => (bool) $u->notify_new_quizzes,
            'daily_reminder' => (bool) $u->notify_daily_reminder,
            'streak' => (bool) $u->notify_streak,
            'reminder_time' => $u->reminder_time ?? '19:00',
        ];
    }
}
