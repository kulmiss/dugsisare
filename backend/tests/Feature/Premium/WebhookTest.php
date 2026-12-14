<?php

namespace Tests\Feature\Premium;

use App\Models\Payment;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

class WebhookTest extends TestCase
{
    use RefreshDatabase;

    private const SECRET = 'whsec_test';

    protected function setUp(): void
    {
        parent::setUp();
        config(['services.waafipay.webhook_secret' => self::SECRET]);
        Carbon::setTestNow('2026-12-14 10:00:00');
    }

    private function send(array $body, ?string $secret = null, ?int $ts = null, string $eventId = 'evt_1')
    {
        $raw = json_encode($body);
        $ts ??= time();
        $sig = hash_hmac('sha256', "$ts.$eventId.$raw", $secret ?? self::SECRET);

        return $this->call('POST', '/api/v1/webhooks/waafipay', [], [], [], [
            'CONTENT_TYPE' => 'application/json',
            'HTTP_X_WEBHOOK_SIGNATURE' => $sig,
            'HTTP_X_WEBHOOK_TIMESTAMP' => (string) $ts,
            'HTTP_X_WEBHOOK_EVENT_ID' => $eventId,
        ], $raw);
    }

    private function pending(): Payment
    {
        return Payment::factory()->create(['status' => Payment::PENDING, 'plan' => 'monthly', 'amount' => '1.00', 'user_id' => User::factory()->student()]);
    }

    private function event(Payment $p, string $status = 'APPROVED', string $amount = '1.00'): array
    {
        return ['event' => 'authorization', 'payment' => [
            'transaction_id' => '777', 'reference_id' => $p->reference_id, 'status' => $status,
            'amount' => $amount, 'currency' => 'USD', 'date' => '2026-12-14 10:00:00',
        ]];
    }

    public function test_approved_webhook_completes_a_stuck_payment(): void
    {
        $p = $this->pending();
        $this->send($this->event($p))->assertOk();
        $p->refresh();
        $this->assertSame(Payment::APPROVED, $p->status);
        $this->assertSame('777', $p->transaction_id);
        $this->assertSame('2027-01-14 10:00:00', $p->user->premium_until->toDateTimeString());
    }

    public function test_same_event_twice_gives_premium_once(): void
    {
        $p = $this->pending();
        $this->send($this->event($p), eventId: 'evt_9')->assertOk();
        $this->send($this->event($p), eventId: 'evt_9')->assertOk();
        $this->send($this->event($p), eventId: 'evt_10')->assertOk();
        $this->assertSame('2027-01-14 10:00:00', $p->user->refresh()->premium_until->toDateTimeString());
    }

    public function test_bad_signature_is_rejected(): void
    {
        $p = $this->pending();
        $this->send($this->event($p), secret: 'wrong')->assertUnauthorized();
        $this->assertSame(Payment::PENDING, $p->refresh()->status);
    }

    public function test_old_timestamp_is_rejected(): void
    {
        $p = $this->pending();
        $this->send($this->event($p), ts: time() - 600)->assertUnauthorized();
    }

    public function test_amount_mismatch_does_not_give_premium(): void
    {
        $p = $this->pending();
        $this->send($this->event($p, amount: '0.01'))->assertOk();
        $this->assertSame(Payment::PENDING, $p->refresh()->status);
        $this->assertNull($p->user->premium_until);
    }

    public function test_declined_webhook_fails_the_payment(): void
    {
        $p = $this->pending();
        $this->send($this->event($p, 'DECLINED'))->assertOk();
        $this->assertSame(Payment::FAILED, $p->refresh()->status);
    }

    public function test_test_ping_is_accepted(): void
    {
        $this->postJson('/api/v1/webhooks/waafipay', ['event' => 'webhook.test'])->assertOk();
    }

    public function test_webhook_without_secret_configured_is_refused(): void
    {
        config(['services.waafipay.webhook_secret' => null]);
        $p = $this->pending();
        $this->send($this->event($p))->assertStatus(503);
    }
}
