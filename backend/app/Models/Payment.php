<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['user_id', 'reference_id', 'plan', 'amount', 'currency', 'phone', 'status', 'transaction_id',
    'response_code', 'response_msg', 'period_start', 'period_end', 'paid_at', 'note'])]
class Payment extends Model
{
    use HasFactory;

    public const PENDING = 'pending';

    public const APPROVED = 'approved';

    public const FAILED = 'failed';

    public const EXPIRED = 'expired';

    public const MANUAL = 'manual';

    protected function casts(): array
    {
        return [
            'amount' => 'decimal:2',
            'is_demo' => 'boolean',
            'period_start' => 'datetime',
            'period_end' => 'datetime',
            'paid_at' => 'datetime',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    /** "2526•••3456" */
    public function maskedPhone(): ?string
    {
        if (! $this->phone) {
            return null;
        }

        return substr($this->phone, 0, 4).'•••'.substr($this->phone, -4);
    }

    public function toApi(): array
    {
        $iso = fn ($d) => $d?->utc()->format('Y-m-d\TH:i:s\Z');

        return [
            'id' => $this->id,
            'reference_id' => $this->reference_id,
            'plan' => $this->plan,
            'amount' => (string) $this->amount,
            'currency' => $this->currency,
            'phone' => $this->maskedPhone(),
            'status' => $this->status,
            'transaction_id' => $this->transaction_id,
            'message' => $this->response_msg,
            'period_start' => $iso($this->period_start),
            'period_end' => $iso($this->period_end),
            'paid_at' => $iso($this->paid_at),
            'created_at' => $iso($this->created_at),
        ];
    }
}
