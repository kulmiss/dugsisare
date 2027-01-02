<?php

namespace App\Services\Premium;

use App\Exceptions\ApiError;
use App\Models\Payment;
use App\Models\User;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;

/** The only place that gives Premium time. Safe to call twice for the same payment. */
class PremiumService
{
    /** MySQL TIMESTAMP columns end in January 2038: a later date cannot be saved. */
    public const LAST_DATE = '2037-12-31';

    public function approve(Payment $payment, ?string $transactionId = null, ?string $code = null, ?string $message = null): Payment
    {
        return DB::transaction(function () use ($payment, $transactionId, $code, $message) {
            $p = Payment::whereKey($payment->id)->lockForUpdate()->first();
            if ($p->status === Payment::APPROVED || $p->status === Payment::MANUAL) {
                return $p;
            }
            $user = $p->user_id ? User::whereKey($p->user_id)->lockForUpdate()->first() : null;
            $now = CarbonImmutable::now();
            if (! $user) {
                // The student deleted the account while WaafiPay was still deciding.
                $p->fill([
                    'status' => Payment::APPROVED,
                    'transaction_id' => $transactionId ?: $p->transaction_id,
                    'response_code' => $code ?? $p->response_code,
                    'response_msg' => $message ?? $p->response_msg,
                    'paid_at' => $now,
                    'note' => 'Paid after the account was deleted. No Premium given.',
                ])->save();

                return $p;
            }
            [$start, $end] = self::nextPeriod($user, $p->plan);

            $p->fill([
                'status' => Payment::APPROVED,
                'transaction_id' => $transactionId ?: $p->transaction_id,
                'response_code' => $code ?? $p->response_code,
                'response_msg' => $message ?? $p->response_msg,
                'period_start' => $start,
                'period_end' => $end,
                'paid_at' => $now,
            ])->save();
            $user->forceFill(['premium_until' => $end])->save();

            return $p;
        });
    }

    /** True when there is no room left for this plan, so no money may be taken. */
    public function isFull(User $user, string $plan): bool
    {
        [$start, $end] = self::nextPeriod($user, $plan);

        return $end < self::extend($start, $plan);
    }

    /** @return array{CarbonImmutable, CarbonImmutable} start and end of the time a payment adds */
    private static function nextPeriod(User $user, string $plan): array
    {
        $start = $user->premium_until && $user->premium_until->isFuture() ? CarbonImmutable::parse($user->premium_until) : CarbonImmutable::now();

        // A payment that is already made must be saved, so it stops at the last date instead of failing.
        return [$start, self::extend($start, $plan)->min(self::last())->max($start)];
    }

    private static function extend(CarbonImmutable $start, string $plan): CarbonImmutable
    {
        return match ($plan) {
            'yearly' => $start->addYearNoOverflow(),
            'season' => $start->addMonthsNoOverflow(3),
            default => $start->addMonthNoOverflow(),
        };
    }

    /**
     * Admin gift: Premium until the end of the chosen day.
     * Never shortens Premium the student already has (for example a paid year).
     */
    public function grant(User $user, CarbonImmutable $until, ?string $note = null): Payment
    {
        return DB::transaction(function () use ($user, $until, $note) {
            $user = User::whereKey($user->id)->lockForUpdate()->firstOrFail();
            // The day ends at midnight in Somalia, not in UTC (three hours later: "until 20 Dec" showed as 21 Dec).
            $end = CarbonImmutable::parse($until->toDateString(), config('dugsi.timezone'))->endOfDay()->utc();
            if ($user->premium_until && $user->premium_until->greaterThan($end)) {
                $end = CarbonImmutable::parse($user->premium_until);
            }
            $user->forceFill(['premium_until' => $end])->save();

            return Payment::create([
                'user_id' => $user->id,
                'reference_id' => 'MAN-'.strtoupper(bin2hex(random_bytes(8))),
                'plan' => 'manual',
                'amount' => '0.00',
                'status' => Payment::MANUAL,
                'period_start' => now(),
                'period_end' => $end,
                'paid_at' => now(),
                'note' => $note ?? 'Given by admin',
            ]);
        });
    }

    /**
     * Free days for an invite, after the Premium the student already has. Not a payment: it is
     * kept with the invite. The caller holds the lock on this student.
     */
    public function addDays(User $user, int $days): void
    {
        $start = $user->hasPremium() ? CarbonImmutable::parse($user->premium_until) : CarbonImmutable::now();
        $user->forceFill(['premium_until' => $start->addDays($days)->min(self::last())->max($start)])->save();
    }

    private static function last(): CarbonImmutable
    {
        return CarbonImmutable::parse(self::LAST_DATE, config('dugsi.timezone'))->endOfDay()->utc();
    }

    /** Signed status. The app checks the signature, so a phone cannot fake Premium. */
    public function signedStatus(User $user): array
    {
        $key = base64_decode((string) config('services.premium.signing_key'), true);
        if (! $key || strlen($key) !== SODIUM_CRYPTO_SIGN_SECRETKEYBYTES) {
            throw new ApiError('premium_unavailable', 'Premium status is not available right now.', 503);
        }
        $iso = fn ($d) => $d?->utc()->format('Y-m-d\TH:i:s\Z');
        $payload = json_encode([
            'user_id' => $user->id,
            'active' => $user->hasPremium(),
            'until' => $iso($user->premium_until),
            'issued_at' => $iso(now()),
        ], JSON_UNESCAPED_SLASHES);

        return ['payload' => $payload, 'signature' => base64_encode(sodium_crypto_sign_detached($payload, $key))];
    }
}
