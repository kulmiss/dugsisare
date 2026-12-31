<?php

namespace App\Console\Commands;

use App\Models\Payment;
use Illuminate\Console\Command;

/**
 * Runs from cron. A payment is only "pending" while the server waits for WaafiPay. If the server
 * stopped in the middle, nothing else would end it, so it is closed here as "no answer".
 * The admin can still confirm any of them by hand.
 */
class CheckPayments extends Command
{
    protected $signature = 'dugsi:payments-check';

    protected $description = 'Close payments that never got an answer from WaafiPay.';

    public function handle(): int
    {
        $n = Payment::where('status', Payment::PENDING)
            ->where('created_at', '<', Payment::runningSince())
            ->update(['status' => Payment::EXPIRED, 'response_msg' => 'No answer from WaafiPay (the server stopped)']);
        $this->info("$n payment(s) closed.");

        return self::SUCCESS;
    }
}
