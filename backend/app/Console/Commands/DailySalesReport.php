<?php

namespace App\Console\Commands;

use App\Mail\DailySales;
use App\Models\Payment;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Mail;

class DailySalesReport extends Command
{
    protected $signature = 'dugsi:daily-sales';

    protected $description = 'Email the last 24 hours of sales, only if there were any.';

    public function handle(): int
    {
        $to = config('dugsi.sales_email');
        $sales = Payment::where('is_demo', false)->where('status', Payment::APPROVED)->where('paid_at', '>=', now()->subDay())->get();
        if (! $to || $sales->isEmpty()) {
            $this->info('No email sent.');

            return self::SUCCESS;
        }
        Mail::to($to)->send(new DailySales(
            number_format((float) $sales->sum('amount'), 2, '.', ''),
            $sales->count(),
            $sales->where('plan', 'monthly')->count(),
            $sales->where('plan', 'season')->count(),
            $sales->where('plan', 'yearly')->count(),
        ));
        $this->info('Sales email sent.');

        return self::SUCCESS;
    }
}
