<?php

namespace Tests\Feature\Premium;

use App\Models\Payment;
use App\Models\User;
use App\Services\Premium\PremiumService;
use App\Support\Features;
use App\Support\Settings;
use Carbon\CarbonImmutable;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\Factory;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Http;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class PaymentTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        config([
            'services.waafipay.url' => 'https://sandbox.waafipay.com/asm',
            'services.waafipay.merchant_uid' => 'M-TEST',
            'services.waafipay.api_user_id' => 'U-TEST',
            'services.waafipay.api_key' => 'K-TEST',
        ]);
        Carbon::setTestNow('2026-12-14 10:00:00');
        $this->user = User::factory()->student()->create();
        Sanctum::actingAs($this->user);
    }

    private function approved(string $txn = '9001'): array
    {
        return ['schemaVersion' => '1.0', 'responseCode' => '2001', 'errorCode' => '0', 'responseMsg' => 'RCS_SUCCESS',
            'params' => ['state' => 'APPROVED', 'transactionId' => $txn, 'referenceId' => 'x', 'txAmount' => '8.0']];
    }

    public function test_yearly_payment_approved_gives_one_year_of_premium(): void
    {
        Http::fake(['sandbox.waafipay.com/*' => Http::response($this->approved())]);

        $this->postJson('/api/v1/payments', ['plan' => 'yearly', 'phone' => '615123456'])
            ->assertOk()
            ->assertJsonPath('payment.status', 'approved')
            ->assertJsonPath('payment.amount', '8.00')
            ->assertJsonPath('premium.active', true);

        $this->assertSame('2027-12-14 10:00:00', $this->user->refresh()->premium_until->toDateTimeString());

        Http::assertSent(function ($req) {
            $p = $req['serviceParams'];

            return $req['serviceName'] === 'API_PURCHASE'
                && $p['merchantUid'] === 'M-TEST' && $p['apiKey'] === 'K-TEST'
                && $p['paymentMethod'] === 'MWALLET_ACCOUNT'
                && $p['payerInfo']['accountNo'] === '252615123456'
                && $p['transactionInfo']['amount'] === '8.00'
                && $p['transactionInfo']['currency'] === 'USD'
                && strlen($p['transactionInfo']['referenceId']) >= 10;
        });
        $pay = Payment::sole();
        $this->assertSame('9001', $pay->transaction_id);
        $this->assertSame('2026-12-14 10:00:00', $pay->period_start->toDateTimeString());
        $this->assertSame('2027-12-14 10:00:00', $pay->period_end->toDateTimeString());
    }

    public function test_the_exam_season_plan_gives_three_months_and_can_be_switched_off(): void
    {
        Http::fake(['*' => Http::response($this->approved())]);
        $this->postJson('/api/v1/payments', ['plan' => 'season', 'phone' => '615123456'])
            ->assertOk()->assertJsonPath('payment.amount', '2.50');
        $this->assertSame('2027-03-14 10:00:00', $this->user->refresh()->premium_until->toDateTimeString());

        app(Features::class)->set(['season_plan' => false]);
        $this->postJson('/api/v1/payments', ['plan' => 'season', 'phone' => '615123456'])->assertStatus(403)->assertJsonPath('code', 'feature_off');
        $this->assertSame(1, Payment::count());
    }

    public function test_monthly_payment_uses_the_admin_price(): void
    {
        app(Settings::class)->set(['price_monthly' => '1.50']);
        Http::fake(['*' => Http::response($this->approved())]);

        $this->postJson('/api/v1/payments', ['plan' => 'monthly', 'phone' => '+252 61 512 3456'])
            ->assertOk()->assertJsonPath('payment.amount', '1.50');
        $this->assertSame('2027-01-14 10:00:00', $this->user->refresh()->premium_until->toDateTimeString());
    }

    public function test_paying_early_adds_time_after_the_current_end(): void
    {
        $this->user->update(['premium_until' => now()->addDays(3)]);
        Http::fake(['*' => Http::response($this->approved())]);

        $this->postJson('/api/v1/payments', ['plan' => 'monthly', 'phone' => '615123456'])->assertOk();
        $this->assertSame('2027-01-17 10:00:00', $this->user->refresh()->premium_until->toDateTimeString());
    }

    public function test_customer_cancelled_on_phone_gives_nothing(): void
    {
        Http::fake(['*' => Http::response(['responseCode' => '5306', 'errorCode' => 'E10205', 'responseMsg' => 'Payment cancelled', 'params' => null])]);

        $this->postJson('/api/v1/payments', ['plan' => 'monthly', 'phone' => '615123456'])
            ->assertStatus(402)->assertJsonPath('code', 'payment_failed')
            ->assertJsonPath('payment.status', 'failed');
        $this->assertNull($this->user->refresh()->premium_until);
        $this->assertSame('5306', Payment::sole()->response_code);
    }

    public function test_students_never_read_technical_codes(): void
    {
        foreach ([
            'RCS_USER_REJECTED' => 'You did not approve the payment on your phone.',
            'RCS_NO_ROUTE_FOUND' => 'The payment did not go through.',
            'Your balance is not enough.' => 'Your balance is not enough.',
        ] as $fromWaafi => $shown) {
            Http::swap(new Factory);
            Http::fake(['*' => Http::response(['responseCode' => '5310', 'responseMsg' => $fromWaafi, 'params' => null])]);
            $res = $this->postJson('/api/v1/payments', ['plan' => 'monthly', 'phone' => '615123456'])->assertStatus(402);
            $this->assertSame([$shown, $shown], [$res->json('message'), $res->json('payment.message')]);
            // The admin still sees the code, for WaafiPay support.
            $this->assertSame($fromWaafi, Payment::latest('id')->first()->response_msg);
        }
    }

    public function test_no_answer_from_waafipay_ends_the_payment(): void
    {
        foreach ([fn () => throw new ConnectionException('timeout'), fn () => Http::response('busy', 503)] as $noAnswer) {
            Http::swap(new Factory);
            Http::fake($noAnswer);
            $this->postJson('/api/v1/payments', ['plan' => 'monthly', 'phone' => '615123456'])
                ->assertStatus(402) // apps already installed show the message of a 402
                ->assertJsonPath('code', 'payment_no_answer')
                ->assertJsonPath('message', 'The payment was not completed.')
                ->assertJsonPath('payment.message', 'The payment was not completed.')
                ->assertJsonPath('payment.status', 'expired');
        }
        $this->assertNull($this->user->refresh()->premium_until);
        $this->assertSame(0, Payment::where('status', Payment::PENDING)->count());
        // The admin sees the real reason.
        $this->assertStringContainsString('No answer from WaafiPay', Payment::first()->response_msg);

        app(Settings::class)->set(['support_whatsapp' => '252615000000']);
        $this->assertSame('The payment was not completed. Need help? Contact us.', Payment::first()->studentMessage());
    }

    /** The app is often in the background while the student types the PIN, and phones lose connections. */
    public function test_a_payment_is_finished_when_the_phone_loses_its_connection(): void
    {
        ignore_user_abort(false);
        Http::fake(function () {
            $this->assertSame(1, ignore_user_abort());

            return Http::response($this->approved());
        });
        $this->postJson('/api/v1/payments', ['plan' => 'yearly', 'phone' => '615123456'])->assertOk();

        // LiteSpeed (the live server) kills PHP on a lost connection unless told not to.
        // https://docs.litespeedtech.com/cp/cpanel/long-run-script/
        $rules = file_get_contents(public_path('.htaccess'));
        $this->assertMatchesRegularExpression('~REQUEST_URI} \^/api/v1/payments/\?\$\s+RewriteRule \.\* - \[E=noabort:1,~', $rules);
    }

    public function test_webhook_approval_during_a_slow_answer_is_not_undone(): void
    {
        // WaafiPay's own answer is late (our call times out), but its webhook approves the payment
        // meanwhile. The student must see "approved", and the receipt keeps the webhook's message.
        Http::fake(function () {
            $p = Payment::sole();
            app(PremiumService::class)
                ->approve($p, 'TX-77', 'webhook', 'Approved (webhook)');
            throw new ConnectionException('timed out');
        });

        $this->postJson('/api/v1/payments', ['plan' => 'monthly', 'phone' => '615123456'])
            ->assertOk()
            ->assertJsonPath('payment.status', 'approved')
            ->assertJsonPath('premium.active', true);

        $pay = Payment::sole();
        $this->assertSame(Payment::APPROVED, $pay->status);
        $this->assertSame('Approved (webhook)', $pay->response_msg);
    }

    public function test_a_late_refusal_never_turns_an_approved_payment_into_failed(): void
    {
        Http::fake(function () {
            app(PremiumService::class)->approve(Payment::sole(), 'TX-78', 'webhook', 'Approved (webhook)');

            return Http::response(['responseCode' => '5310', 'responseMsg' => 'RCS_TIMEOUT', 'params' => ['state' => 'TIMEOUT']]);
        });

        $this->postJson('/api/v1/payments', ['plan' => 'monthly', 'phone' => '615123456'])
            ->assertOk()->assertJsonPath('payment.status', 'approved');
        $this->assertSame(Payment::APPROVED, Payment::sole()->status);
        $this->assertTrue($this->user->refresh()->hasPremium());
    }

    public function test_a_second_payment_while_one_is_running_is_refused(): void
    {
        $body = ['plan' => 'monthly', 'phone' => '615123456'];
        $running = Payment::factory()->create(['user_id' => $this->user->id, 'status' => Payment::PENDING]);
        Http::fake(fn () => throw new ConnectionException('timeout'));
        $this->postJson('/api/v1/payments', $body)->assertStatus(409)->assertJsonPath('code', 'payment_in_progress');
        Http::assertNothingSent();

        // Once it has ended, even with no answer, the student may pay again at once.
        $running->update(['status' => Payment::EXPIRED]);
        $this->postJson('/api/v1/payments', $body)->assertJsonPath('code', 'payment_no_answer');
        $this->postJson('/api/v1/payments', $body)->assertJsonPath('code', 'payment_no_answer');

        // A payment cut off by a server stop does not block the student for long.
        $running->update(['status' => Payment::PENDING]);
        Carbon::setTestNow(now()->addMinutes(4));
        $this->postJson('/api/v1/payments', $body)->assertJsonPath('code', 'payment_no_answer');
    }

    public function test_too_many_attempts_are_stopped(): void
    {
        Http::fake(['*' => Http::response(['responseCode' => '5306', 'errorCode' => 'E10205', 'responseMsg' => 'Payment cancelled', 'params' => null])]);
        for ($i = 0; $i < 5; $i++) {
            $this->postJson('/api/v1/payments', ['plan' => 'monthly', 'phone' => '615123456'])->assertStatus(402);
            Carbon::setTestNow(now()->addMinutes(1)); // stay under the per-minute limit
        }
        $this->postJson('/api/v1/payments', ['plan' => 'monthly', 'phone' => '615123456'])
            ->assertStatus(429)->assertJsonPath('code', 'too_many_payments');
        Http::assertSentCount(5);
    }

    public function test_bad_phone_numbers_are_rejected_before_calling_waafipay(): void
    {
        Http::fake();
        foreach (['12345', '252815123456', 'abc', '61512345678'] as $phone) {
            $this->postJson('/api/v1/payments', ['plan' => 'monthly', 'phone' => $phone])->assertUnprocessable();
        }
        $this->postJson('/api/v1/payments', ['plan' => 'weekly', 'phone' => '615123456'])->assertUnprocessable();
        Http::assertNothingSent();
    }

    public function test_api_keys_never_appear_in_responses_or_saved_payment(): void
    {
        Http::fake(['*' => Http::response($this->approved())]);
        $res = $this->postJson('/api/v1/payments', ['plan' => 'monthly', 'phone' => '615123456']);
        $this->assertStringNotContainsString('K-TEST', $res->getContent());
        $this->assertStringNotContainsString('K-TEST', json_encode(Payment::sole()->getAttributes()));
    }

    public function test_payment_history_lists_only_my_payments(): void
    {
        Http::fake(['*' => Http::response($this->approved())]);
        $this->postJson('/api/v1/payments', ['plan' => 'monthly', 'phone' => '615123456']);
        Payment::factory()->create(); // someone else

        $this->getJson('/api/v1/payments')->assertOk()
            ->assertJsonCount(1, 'payments')
            ->assertJsonPath('payments.0.plan', 'monthly')
            ->assertJsonPath('payments.0.transaction_id', '9001')
            ->assertJsonPath('payments.0.phone', '2526•••3456');
    }

    public function test_guest_cannot_pay(): void
    {
        $this->app['auth']->forgetGuards();
        $this->withHeader('Authorization', '')->postJson('/api/v1/payments', ['plan' => 'monthly', 'phone' => '615123456'], ['Authorization' => 'Bearer nope'])->assertUnauthorized();
    }

    public function test_a_very_long_waafipay_message_does_not_stop_an_approved_payment(): void
    {
        $answer = $this->approved();
        $answer['responseMsg'] = str_repeat('x', 400);
        Http::fake(['sandbox.waafipay.com/*' => Http::response($answer)]);

        $this->postJson('/api/v1/payments', ['plan' => 'monthly', 'phone' => '615123456'])->assertOk();
        // The column holds 255; MySQL refuses more (SQLite, used here, does not).
        $this->assertLessThanOrEqual(255, mb_strlen(Payment::sole()->response_msg));
        $this->assertTrue($this->user->refresh()->hasPremium());
    }

    public function test_no_money_is_taken_when_premium_already_runs_to_the_last_date(): void
    {
        Http::fake(['sandbox.waafipay.com/*' => Http::response($this->approved())]);
        app(PremiumService::class)->grant($this->user, CarbonImmutable::parse('2037-12-31'));
        $this->user->refresh();

        $this->postJson('/api/v1/payments', ['plan' => 'yearly', 'phone' => '615123456'])
            ->assertStatus(422)->assertJsonPath('code', 'premium_full');

        Http::assertNothingSent();
        $this->assertSame(0, Payment::where('plan', 'yearly')->count());
    }

    public function test_a_payment_already_made_is_saved_even_when_premium_reaches_the_last_date(): void
    {
        $payment = Payment::create(['user_id' => $this->user->id, 'reference_id' => 'DS-LAST', 'plan' => 'yearly', 'amount' => '8.00', 'status' => Payment::PENDING]);
        app(PremiumService::class)->grant($this->user, CarbonImmutable::parse('2037-12-31'));

        app(PremiumService::class)->approve($payment);

        // MySQL cannot save a date after January 2038.
        $this->assertSame(Payment::APPROVED, $payment->refresh()->status);
        $this->assertSame('2037-12-31 20:59:59', $this->user->refresh()->premium_until->toDateTimeString());
    }

    public function test_a_price_changed_meanwhile_is_not_charged(): void
    {
        Http::fake(['sandbox.waafipay.com/*' => Http::response($this->approved())]);
        app(Settings::class)->set(['price_yearly' => '10.00']);

        $this->postJson('/api/v1/payments', ['plan' => 'yearly', 'phone' => '615123456', 'shown_price' => '8.00'])
            ->assertStatus(409)->assertJsonPath('code', 'price_changed');
        Http::assertNothingSent();
        $this->assertSame(0, Payment::count());

        $this->postJson('/api/v1/payments', ['plan' => 'yearly', 'phone' => '615123456', 'shown_price' => '10.0'])
            ->assertOk()->assertJsonPath('payment.amount', '10.00');
    }
}
