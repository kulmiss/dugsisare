<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * A notification that was sent: to one student, to a grade, or to every student. One about a badge (type "badge") is only in the app's list. One to a whole grade is
 * one row, not one for each student. See User::sentNotifications().
 */
#[Fillable(['user_id', 'grade_id', 'type', 'title', 'body', 'data'])]
class SentNotification extends Model
{
    public const UPDATED_AT = null;

    /** Reminders add a row for each student each day, so old ones are deleted. */
    public const KEEP_DAYS = 90;

    protected function casts(): array
    {
        return ['data' => 'array'];
    }

    public function grade(): BelongsTo
    {
        return $this->belongsTo(Grade::class);
    }
}
