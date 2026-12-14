<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiError;
use App\Http\Controllers\Controller;
use App\Models\Payment;
use App\Services\Premium\PhoneNumber;
use App\Services\Premium\PremiumService;
use App\Services\Premium\PurchaseResult;
use App\Services\Premium\WaafiPayGateway;
use App\Support\Settings;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class PaymentController extends Controller
{
    /** Pay with a WaafiPay wallet. The price always comes from the server, never from the app. */
    public function store(Request $request, Settings $settings, WaafiPayGateway $gateway, PremiumService $premium): JsonResponse
    {
        $data = $request->validate([
            'plan' => ['required', 'in:monthly,yearly'],
            'phone' => ['required', 'string', 'max:20'],
        ]);
        $phone = PhoneNumber::normalize($data['phone']);
        if (! $phone) {
            throw ValidationException::withMessages(['phone' => 'Enter a 9-digit wallet number, like 61 234 5678.']);
        }

        $payment = Payment::create([
            'user_id' => $request->user()->id,
            'reference_id' => 'DS-'.Str::upper(Str::random(20)),
            'plan' => $data['plan'],
            'amount' => $data['plan'] === 'yearly' ? $settings->priceYearly() : $settings->priceMonthly(),
            'currency' => 'USD',
            'phone' => $phone,
            'status' => Payment::PENDING,
        ]);

        @set_time_limit(150); // the student has time to approve on the phone
        $result = $gateway->purchase($payment);

        if ($result->outcome === PurchaseResult::APPROVED) {
            $payment = $premium->approve($payment, $result->transactionId, $result->code, $result->message);

            $status = ['active' => true];
            try {
                $status += $premium->signedStatus($request->user()->refresh());
            } catch (ApiError) {
                // The app fetches /premium again; the payment itself is done.
            }

            return response()->json(['payment' => $payment->toApi(), 'premium' => $status]);
        }

        if ($result->outcome === PurchaseResult::FAILED) {
            $payment->update(['status' => Payment::FAILED, 'transaction_id' => $result->transactionId, 'response_code' => $result->code, 'response_msg' => $result->message]);

            return response()->json(['code' => 'payment_failed', 'message' => $result->message ?: 'The payment did not go through.', 'payment' => $payment->toApi()], 402);
        }

        // No answer yet. The WaafiPay webhook (or the admin) will finish it.
        $payment->update(['response_msg' => $result->message]);

        return response()->json(['code' => 'payment_pending', 'payment' => $payment->toApi()], 202);
    }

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
