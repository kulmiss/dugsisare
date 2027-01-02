<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/** The invite link of one student. The code says nothing about who it is. */
#[Fillable(['user_id', 'code'])]
class InviteLink extends Model
{
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
