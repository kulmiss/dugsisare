<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiError;
use App\Http\Controllers\Controller;
use App\Models\Payment;
use App\Services\Premium\PhoneNumber;
use App\Services\Premium\PremiumService;
use App\Services\Premium\PurchaseResult;
use App\Services\Premium\WaafiPayGateway;
use App\Support\Features;
use App\Support\Settings;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class PaymentController extends Controller
{
    /** Pay with a WaafiPay wallet. The price always comes from the server, never from the app. */
    public function store(Request $request, Settings $settings, WaafiPayGateway $gateway, PremiumService $premium): JsonResponse
    {
        $data = $request->validate([
            'plan' => ['required', 'in:monthly,season,yearly'],
            'phone' => ['required', 'string', 'max:20'],
            'shown_price' => ['nullable', 'numeric'], // what the app's button said; older apps do not send it
        ]);
        if ($data['plan'] === 'season' && ! app(Features::class)->on('season_plan')) {
            throw new ApiError('feature_off', 'This plan is turned off for now.', 403);
        }
        $phone = PhoneNumber::normalize($data['phone']);
        if (! $phone) {
            throw ValidationException::withMessages(['phone' => 'Enter a 9-digit wallet number, like 61 234 5678.']);
        }

        if ($premium->isFull($request->user(), $data['plan'])) {
            throw new ApiError('premium_full', 'You already have Premium for many years. You do not need to pay again.', 422);
        }

        $amount = match ($data['plan']) {
            'yearly' => $settings->priceYearly(),
            'season' => $settings->priceSeason(),
            default => $settings->priceMonthly(),
        };
        if (isset($data['shown_price']) && (int) round($data['shown_price'] * 100) !== (int) round((float) $amount * 100)) {
            throw new ApiError('price_changed', 'The price has changed. Nothing was paid. Check the new price, then pay again.', 409);
        }

        // Check and create under a short lock, so two taps at the same moment cannot both pass.
        $lock = Cache::lock('payment-start:'.$request->user()->id, 10);
        if (! $lock->get()) {
            throw new ApiError('payment_in_progress', self::TOO_SOON, 409);
        }
        try {
            $this->guardAgainstRepeats($request->user()->id);
            $payment = Payment::create([
                'user_id' => $request->user()->id,
                'reference_id' => 'DS-'.Str::upper(Str::random(20)),
                'plan' => $data['plan'],
                'amount' => $amount,
                'currency' => 'USD',
                'phone' => $phone,
                'status' => Payment::PENDING,
            ]);
        } finally {
            $lock->release();
        }

        ignore_user_abort(true); // the phone may lose its connection meanwhile (LiteSpeed: also public/.htaccess)
        @set_time_limit(150); // the student has time to approve on the phone
        $result = $gateway->purchase($payment);

        if ($result->outcome === PurchaseResult::APPROVED) {
            $payment = $premium->approve($payment, $result->transactionId, $result->code, $result->message);

            return $this->approvedResponse($request, $payment, $premium);
        }

        // The call can take up to 90 seconds. WaafiPay's webhook (or the admin) may have approved
        // the payment meanwhile: never mark it failed, never overwrite its message, and tell the app.
        $closed = Payment::whereKey($payment->id)->where('status', Payment::PENDING)->update(
            [
                'status' => $result->outcome === PurchaseResult::FAILED ? Payment::FAILED : Payment::EXPIRED,
                'transaction_id' => $result->transactionId, 'response_code' => $result->code, 'response_msg' => $result->message, 'updated_at' => now(),
            ]
        );
        $payment->refresh();
        if (! $closed && in_array($payment->status, [Payment::APPROVED, Payment::MANUAL], true)) {
            return $this->approvedResponse($request, $payment, $premium);
        }

        // Refused, or no answer. Both end here: the student never waits for a later result.
        return response()->json([
            'code' => $payment->status === Payment::FAILED ? 'payment_failed' : 'payment_no_answer',
            'message' => $payment->studentMessage() ?: 'The payment did not go through.',
            'payment' => $payment->toApi(),
        ], 402);
    }

    private function approvedResponse(Request $request, Payment $payment, PremiumService $premium): JsonResponse
    {
        $status = ['active' => true];
        try {
            $status += $premium->signedStatus($request->user()->refresh());
        } catch (ApiError) {
            // The app fetches /premium again; the payment itself is done.
        }

        return response()->json(['payment' => $payment->toApi(), 'premium' => $status]);
    }

    /**
     * Each attempt sends a payment request to a wallet. Stop a double tap from charging twice,
     * and stop one account from flooding wallet numbers with requests.
     */
    private function guardAgainstRepeats(int $userId): void
    {
        $recent = Payment::where('user_id', $userId);
        if ((clone $recent)->where('status', Payment::PENDING)->where('created_at', '>=', Payment::runningSince())->exists()) {
            throw new ApiError('payment_in_progress', self::TOO_SOON, 409);
        }
        if ((clone $recent)->where('created_at', '>=', now()->subMinutes(30))->count() >= self::MAX_ATTEMPTS_PER_30_MIN) {
            throw new ApiError('too_many_payments', 'Too many payment attempts. Please try again in 30 minutes.', 429);
        }
    }

    public const MAX_ATTEMPTS_PER_30_MIN = 5;

    private const TOO_SOON = 'Please wait a few minutes before you pay again.';

    public function index(Request $request): JsonResponse
    {
        $payments = $request->user()->hasMany(Payment::class)->getQuery()
            ->latest('id')->limit(50)->get()->map->toApi();

        return response()->json(['payments' => $payments]);
    }

    public function show(Request $request, int $id): JsonResponse
    {
        $p = Payment::where('user_id', $request->user()->id)->findOrFail($id);

        return response()->json(['payment' => $p->toApi()]);
    }
}
