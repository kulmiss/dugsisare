<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Payment;
use App\Services\Premium\PremiumService;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;

/**
 * WaafiPay tells us the result of a payment here (also for payments that got no answer in time).
 * Signed with HMAC-SHA256 over "{timestamp}.{event_id}.{raw body}".
 */
class WaafiWebhookController extends Controller
{
    public function __invoke(Request $request, PremiumService $premium): Response
    {
        $raw = $request->getContent();
        $body = json_decode($raw, true) ?: [];
        if (($body['event'] ?? null) === 'webhook.test') {
            return response('ok', 200); // registration ping, unsigned
        }

        $secret = config('services.waafipay.webhook_secret');
        if (! $secret) {
            return response('not configured', 503);
        }
        $ts = (string) $request->header('X-Webhook-Timestamp');
        $eventId = (string) $request->header('X-Webhook-Event-Id');
        $sig = strtolower((string) $request->header('X-Webhook-Signature'));
        $expected = hash_hmac('sha256', "$ts.$eventId.$raw", $secret);
        if ($eventId === '' || ! ctype_digit($ts) || abs(time() - (int) $ts) > 300 || ! hash_equals($expected, $sig)) {
            return response('bad signature', 401);
        }

        try {
            DB::table('webhook_events')->insert(['event_id' => $eventId, 'created_at' => now()]);
        } catch (UniqueConstraintViolationException) {
            // Only a repeated id. Any other database error must reach WaafiPay as a 500, so it tries again.
            return response('duplicate', 200);
        }

        try {
            return $this->handle($body, $premium);
        } catch (\Throwable $e) {
            // Forget this event so WaafiPay's retry is processed, not skipped as a duplicate.
            DB::table('webhook_events')->where('event_id', $eventId)->delete();
            throw $e;
        }
    }

    private function handle(array $body, PremiumService $premium): Response
    {
        $pay = $body['payment'] ?? [];
        $payment = Payment::where('reference_id', $pay['reference_id'] ?? '')->first();
        if (! $payment || ($body['event'] ?? '') !== 'authorization') {
            return response('ignored', 200);
        }

        $status = strtoupper((string) ($pay['status'] ?? ''));
        if ($status === 'APPROVED') {
            $amountOk = (int) round(((float) ($pay['amount'] ?? 0)) * 100) === (int) round(((float) $payment->amount) * 100)
                && strtoupper((string) ($pay['currency'] ?? 'USD')) === $payment->currency;
            if (! $amountOk) {
                Log::warning('waafipay.webhook.amount_mismatch', ['ref' => $payment->reference_id, 'amount' => $pay['amount'] ?? null]);

                return response('amount mismatch', 200);
            }
            $premium->approve($payment, mb_substr((string) ($pay['transaction_id'] ?? ''), 0, 64), 'webhook', 'Approved (webhook)');
        } elseif (in_array($status, ['DECLINED', 'FAILED', 'CANCELLED'], true)) {
            // Checked in the update itself: the payment may have been approved since it was read above.
            Payment::whereKey($payment->id)->whereIn('status', [Payment::PENDING, Payment::EXPIRED])->update(['status' => Payment::FAILED, 'response_msg' => ucfirst(strtolower($status)).' (webhook)']);
        }

        return response('ok', 200);
    }
}
