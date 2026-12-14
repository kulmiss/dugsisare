<?php

namespace App\Console\Commands;

use App\Models\Payment;
use Illuminate\Console\Command;

/**
 * Runs from cron. Payments that got no answer stay "pending" while WaafiPay retries its webhook
 * (up to about 5 hours). After 24 hours with no answer they are closed as "expired".
 * The admin can still confirm any of them by hand.
 */
class CheckPayments extends Command
{
    protected $signature = 'dugsi:payments-check';

    protected $description = 'Close payments that never got an answer from WaafiPay.';

    public function handle(): int
    {
        $n = Payment::where('status', Payment::PENDING)
            ->where('created_at', '<', now()->subDay())
            ->update(['status' => Payment::EXPIRED, 'response_msg' => 'No answer from WaafiPay within 24 hours']);
        $this->info("$n payment(s) closed.");

        return self::SUCCESS;
    }
}
