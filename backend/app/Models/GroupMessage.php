<?php

namespace App\Models;

use App\Support\Regions;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;

/**
 * A notification to some students: by grade, region and Premium. An empty choice means any.
 * Cron sends it, because one web request is too short to reach thousands of phones.
 */
#[Fillable(['title', 'body', 'grade_ids', 'regions', 'premium', 'audience', 'total', 'reached', 'last_user_id', 'finished_at'])]
class GroupMessage extends Model
{
    protected function casts(): array
    {
        return [
            'grade_ids' => 'array',
            'regions' => 'array',
            'premium' => 'boolean',
            'total' => 'integer',
            'reached' => 'integer',
            'last_user_id' => 'integer',
            'finished_at' => 'datetime',
        ];
    }

    /** From the admin form. Null when nothing is chosen, which means every student. */
    public static function forGroup(array $data): ?self
    {
        $premium = $data['premium'] ?? null;
        $message = new self([
            'grade_ids' => array_map(intval(...), $data['grade_ids'] ?? []) ?: null,
            'regions' => ($data['regions'] ?? []) ?: null,
            'premium' => blank($premium) ? null : (bool) $premium,
        ]);
        if ($message->grade_ids === null && $message->regions === null && $message->premium === null) {
            return null;
        }
        $message->audience = $message->describe();

        return $message;
    }

    /** Students in the group with a phone that can get notifications. */
    public function recipients(): Builder
    {
        return User::query()->where('is_admin', false)->whereNull('banned_at')
            ->whereHas('devices', fn (Builder $q) => $q->whereNotNull('push_token'))
            ->when($this->grade_ids, fn (Builder $q, array $ids) => $q->whereIn('grade_id', $ids))
            ->when($this->regions, fn (Builder $q, array $keys) => $q->whereIn('region', $keys))
            ->when($this->premium === true, fn (Builder $q) => $q->where('premium_until', '>', now()))
            ->when($this->premium === false, fn (Builder $q) => $q->where(
                fn (Builder $w) => $w->whereNull('premium_until')->orWhere('premium_until', '<=', now())));
    }

    /** "Form 4, Banaadir or Bay, Premium" */
    private function describe(): string
    {
        return collect([
            $this->grade_ids ? Grade::whereKey($this->grade_ids)->orderBy('sort_order')->pluck('name')->implode(' or ') : null,
            $this->regions ? implode(' or ', array_map(Regions::name(...), $this->regions)) : null,
            match ($this->premium) {
                true => 'Premium',
                false => 'Free',
                null => null,
            },
        ])->filter()->implode(', ');
    }
}
