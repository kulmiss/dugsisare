<?php

namespace Tests\Feature\Premium;

use App\Models\Payment;
use App\Models\User;
use App\Services\Premium\PremiumService;
use Illuminate\Console\Scheduling\Schedule;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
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

    public function test_a_payment_with_no_answer_can_still_be_finished_by_the_webhook(): void
    {
        $paid = $this->pending();
        $declined = $this->pending();
        Payment::query()->update(['status' => Payment::EXPIRED]);
        $this->send($this->event($paid), eventId: 'evt_1')->assertOk();
        $this->send($this->event($declined, 'DECLINED'), eventId: 'evt_2')->assertOk();
        $this->assertSame(Payment::APPROVED, $paid->refresh()->status);
        $this->assertTrue($paid->user->hasPremium());
        $this->assertSame(Payment::FAILED, $declined->refresh()->status);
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

    public function test_a_failed_attempt_is_processed_when_waafipay_retries(): void
    {
        $p = $this->pending();
        $this->mock(PremiumService::class, function ($m) {
            $m->shouldReceive('approve')->once()->andThrow(new \RuntimeException('database busy'));
        });
        $this->withoutExceptionHandling();
        try {
            $this->send($this->event($p));
            $this->fail('expected the error to reach WaafiPay as a 500');
        } catch (\RuntimeException) {
        }
        $this->assertDatabaseMissing('webhook_events', ['event_id' => 'evt_1']);

        $this->forgetMock(PremiumService::class);
        $this->app->forgetInstance(PremiumService::class);
        $this->send($this->event($p))->assertOk();
        $this->assertSame(Payment::APPROVED, $p->fresh()->status);
    }

    public function test_old_webhook_ids_are_pruned_daily(): void
    {
        DB::table('webhook_events')->insert([
            ['event_id' => 'old', 'created_at' => now()->subDays(31)],
            ['event_id' => 'new', 'created_at' => now()->subDays(2)],
        ]);
        $event = collect(app(Schedule::class)->events())
            ->first(fn ($e) => $e->description === 'prune-webhook-events');
        $event->run($this->app);
        $this->assertDatabaseMissing('webhook_events', ['event_id' => 'old']);
        $this->assertDatabaseHas('webhook_events', ['event_id' => 'new']);
    }

    public function test_a_database_error_is_not_answered_as_a_duplicate(): void
    {
        // "200 duplicate" tells WaafiPay to stop: the student would have paid and never get Premium.
        $p = $this->pending();
        Schema::rename('webhook_events', 'webhook_events_away');
        $this->send($this->event($p))->assertStatus(500);
        Schema::rename('webhook_events_away', 'webhook_events');
        $this->send($this->event($p))->assertOk();
        $this->assertSame(Payment::APPROVED, $p->fresh()->status);
    }

    public function test_a_late_declined_message_never_undoes_an_approval_made_at_the_same_moment(): void
    {
        $p = $this->pending();
        $done = false;
        Payment::retrieved(function (Payment $loaded) use ($p, &$done) {
            // Another request approves the payment right after this one has read it.
            if (! $done && $loaded->id === $p->id) {
                $done = true;
                app(PremiumService::class)->approve($p, 'TX-1');
            }
        });
        $this->send($this->event($p, 'DECLINED'))->assertOk();
        $this->assertSame(Payment::APPROVED, $p->fresh()->status);
    }

    public function test_a_very_long_transaction_id_is_cut_to_fit(): void
    {
        $p = $this->pending();
        $body = $this->event($p);
        $body['payment']['transaction_id'] = str_repeat('9', 90);
        $this->send($body)->assertOk();
        $this->assertSame(64, strlen($p->fresh()->transaction_id));
    }
}
