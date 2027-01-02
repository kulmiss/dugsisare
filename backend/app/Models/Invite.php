<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/** One student who came with the link of another. Only the admin sees the names. */
#[Fillable(['inviter_id', 'friend_id', 'friend_hash', 'source', 'status', 'answered', 'inviter_days', 'friend_days', 'rewarded_at'])]
class Invite extends Model
{
    /** The friend still has questions to answer. Only when the admin asks for some. */
    public const WAITING = 'waiting';

    public const REWARDED = 'rewarded';

    public const SAME_PHONE = 'same_phone';

    public const OLD_STUDENT = 'old_student';

    /** Invites that brought a new student. */
    public const JOINED = [self::WAITING, self::REWARDED];

    public const SOURCES = ['play' => 'Google Play', 'apk' => 'APK', 'iphone' => 'iPhone'];

    protected function casts(): array
    {
        return ['answered' => 'integer', 'inviter_days' => 'integer', 'friend_days' => 'integer', 'rewarded_at' => 'datetime'];
    }

    public function inviter(): BelongsTo
    {
        return $this->belongsTo(User::class, 'inviter_id');
    }

    public function friend(): BelongsTo
    {
        return $this->belongsTo(User::class, 'friend_id');
    }
}
