<?php

namespace App\Services\Premium;

use App\Models\Payment;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;
use Throwable;

/**
 * WaafiPay direct wallet purchase (API_PURCHASE, MWALLET_ACCOUNT).
 * The student approves the prompt on their phone; the call waits for that answer.
 * Keys come only from the server .env (config/services.php), never from the app or git.
 */
class WaafiPayGateway
{
    public function purchase(Payment $payment): PurchaseResult
    {
        $cfg = config('services.waafipay');
        if (empty($cfg['merchant_uid']) || empty($cfg['api_user_id']) || empty($cfg['api_key'])) {
            return new PurchaseResult(PurchaseResult::FAILED, code: 'not_configured', message: 'Payments are not set up yet.');
        }

        $body = [
            'schemaVersion' => '1.0',
            'requestId' => (string) Str::uuid(),
            'timestamp' => now()->utc()->format('Y-m-d H:i:s'),
            'channelName' => 'WEB',
            'serviceName' => 'API_PURCHASE',
            'serviceParams' => [
                'merchantUid' => $cfg['merchant_uid'],
                'apiUserId' => $cfg['api_user_id'],
                'apiKey' => $cfg['api_key'],
                'paymentMethod' => 'MWALLET_ACCOUNT',
                'payerInfo' => ['accountNo' => $payment->phone],
                'transactionInfo' => [
                    'referenceId' => $payment->reference_id,
                    'invoiceId' => (string) $payment->id,
                    'amount' => number_format((float) $payment->amount, 2, '.', ''),
                    'currency' => $payment->currency,
                    'description' => 'Dugsi Sare Premium ('.$payment->plan.')',
                ],
            ],
        ];

        try {
            $res = Http::timeout((int) ($cfg['timeout'] ?? 90))->acceptJson()->post($cfg['url'], $body);
        } catch (ConnectionException) {
            return new PurchaseResult(PurchaseResult::UNKNOWN, message: 'No answer from WaafiPay');
        } catch (Throwable $e) {
            Log::warning('waafipay.error', ['ref' => $payment->reference_id, 'error' => $e->getMessage()]);

            return new PurchaseResult(PurchaseResult::UNKNOWN, message: 'No answer from WaafiPay');
        }

        if ($res->serverError() || ! is_array($res->json())) {
            return new PurchaseResult(PurchaseResult::UNKNOWN, code: (string) $res->status(), message: 'No answer from WaafiPay (server error)');
        }

        $j = $res->json();
        // Cut to the size of the database columns: MySQL refuses longer text, and an approved
        // payment that cannot be saved would leave the student without Premium.
        $code = mb_substr((string) ($j['responseCode'] ?? ''), 0, 20);
        $txn = isset($j['params']['transactionId']) ? mb_substr((string) $j['params']['transactionId'], 0, 64) : null;
        $state = strtoupper((string) ($j['params']['state'] ?? ''));
        $msg = Str::limit((string) ($j['responseMsg'] ?? ''), 250);

        if ($code === '2001' && $state === 'APPROVED') {
            return new PurchaseResult(PurchaseResult::APPROVED, $txn, $code, $msg);
        }

        return new PurchaseResult(PurchaseResult::FAILED, $txn, $code, $msg);
    }
}
