<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Laravel\Sanctum\PersonalAccessToken;

/** One signed-in phone. Deleting it signs that phone out. */
#[Fillable(['user_id', 'device_uuid', 'model', 'token_id', 'last_seen_at', 'push_token'])]
class Device extends Model
{
    protected $hidden = ['push_token'];

    protected function casts(): array
    {
        return ['last_seen_at' => 'datetime'];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function signOut(): void
    {
        if ($this->token_id) {
            PersonalAccessToken::whereKey($this->token_id)->delete();
        }
        $this->delete();
    }
}
