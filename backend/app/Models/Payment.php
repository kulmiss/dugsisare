<?php

namespace App\Models;

use App\Support\Settings;
use Carbon\CarbonImmutable;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['user_id', 'reference_id', 'plan', 'amount', 'currency', 'phone', 'status', 'transaction_id',
    'response_code', 'response_msg', 'period_start', 'period_end', 'paid_at', 'note'])]
class Payment extends Model
{
    use HasFactory;

    /** Only while the call to WaafiPay is running. It always ends as one of the others. */
    public const PENDING = 'pending';

    public const APPROVED = 'approved';

    public const FAILED = 'failed';

    /** WaafiPay gave no answer, so the money may still have been taken. The admin checks and can confirm it by hand. */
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

    /** Payments started before this time can no longer be running: WAAFI_TIMEOUT has passed. */
    public static function runningSince(): CarbonImmutable
    {
        return CarbonImmutable::now()->subSeconds(max(180, (int) config('services.waafipay.timeout') + 60));
    }

    /** WaafiPay often answers with a code such as RCS_USER_REJECTED. Students get words instead. */
    public function studentMessage(): ?string
    {
        if ($this->status === self::EXPIRED) {
            // Never says that no money was taken: without an answer nobody knows. The admin sees that, not the student.
            $s = app(Settings::class);

            return 'The payment was not completed.'
                .($s->get('support_whatsapp') || $s->get('support_email') ? ' Need help? Contact us.' : '');
        }
        if (! preg_match('/^[A-Z0-9_]+$/', (string) $this->response_msg) || $this->status !== self::FAILED) {
            return $this->response_msg;
        }

        return preg_match('/REJECT|CANCEL|DECLINE/', $this->response_msg)
            ? 'You did not approve the payment on your phone.'
            : 'The payment did not go through.';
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
            'message' => $this->studentMessage(),
            'period_start' => $iso($this->period_start),
            'period_end' => $iso($this->period_end),
            'paid_at' => $iso($this->paid_at),
            'created_at' => $iso($this->created_at),
        ];
    }
}
